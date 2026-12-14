import copy
import math

import numpy as np
import torch
from torch import nn
from torch.nn import functional as F
from torch.nn.utils.fusion import fuse_conv_bn_eval, fuse_linear_bn_eval

from storage import atomic_write

BATCH = 192
EPOCHS = 38


def network():
    layers = []
    for inputs, outputs, size, stride, dropout in (
        (1, 16, 4, 2, 0.045), (16, 32, 3, 2, 0.08), (32, 48, 3, 1, 0.12)
    ):
        layers.extend((
            nn.Conv2d(inputs, outputs, size, stride, bias=False),
            nn.BatchNorm2d(outputs), nn.ReLU(), nn.Dropout2d(dropout),
        ))
    layers.extend((
        nn.Flatten(), nn.Linear(48 * 16, 128, bias=False), nn.BatchNorm1d(128),
        nn.ReLU(), nn.Dropout(0.3), nn.Linear(128, 10),
    ))
    return nn.Sequential(*layers).to(memory_format=torch.channels_last)


def augment(images, strength):
    x = torch.arange(28, dtype=torch.float32).view(1, 1, 28) - 13.5
    y = x.transpose(1, 2)
    noise = (torch.rand(10, len(images), 1, 1) * 2 - 1) * strength
    angle, dx, dy, kx, ky, slant, a, b, c, d = noise.unbind()
    cos, sin = (angle * 0.21).cos(), (angle * 0.21).sin()
    u = cos * (1 + 0.10 * kx) * x + (-sin + 0.13 * slant) * y + 1.65 * dx
    v = sin * x + cos * (1 + 0.10 * ky) * y + 1.65 * dy
    u += 0.58 * a * torch.sin(y * 0.26 + c * math.pi)
    v += 0.58 * b * torch.sin(x * 0.26 + d * math.pi)
    return F.grid_sample(images, torch.stack([u, v], -1) / 13.5, align_corners=True)


@torch.no_grad()
def calibrate(average, images):
    model = copy.deepcopy(average)
    for layer in model.modules():
        if isinstance(layer, (nn.BatchNorm1d, nn.BatchNorm2d)):
            layer.train()
            layer.reset_running_stats()
            layer.momentum = None
    for indices in torch.randperm(len(images))[:16384].split(256):
        model(images[indices])
    return model.eval()


def fit(images, labels, checkpoint, resume, epochs=EPOCHS):
    torch.manual_seed(9182)
    model = network()
    images = torch.from_numpy(images[:, None]).float() / 255
    labels = torch.from_numpy(labels).long()
    optimizer = torch.optim.AdamW(model.parameters(), lr=0.003, weight_decay=0.012, foreach=True)
    steps = math.ceil(len(images) / BATCH)
    schedule = torch.optim.lr_scheduler.OneCycleLR(
        optimizer, max_lr=0.004, epochs=epochs, steps_per_epoch=steps,
        pct_start=0.14, div_factor=8, final_div_factor=20,
    )
    average = copy.deepcopy(model).eval().requires_grad_(False)
    start = 0
    if resume and checkpoint.exists():
        state = torch.load(checkpoint, map_location="cpu", weights_only=True)
        if state["shape"] != (epochs, len(images)):
            raise ValueError("CNN checkpoint is for a different training schedule")
        if state["epoch"] == epochs:
            model.load_state_dict(state["calibrated"])
            return model.eval()
        start = state["epoch"]
        model.load_state_dict(state["model"])
        average.load_state_dict(state["average"])
        optimizer.load_state_dict(state["optimizer"])
        schedule.load_state_dict(state["schedule"])
        torch.set_rng_state(state["random"])

    for epoch in range(start, epochs):
        strength = min(1.0, 0.48 + 0.13 * (epochs - 1 - epoch))
        total = 0.0
        for batch, rows in enumerate(torch.randperm(len(images)).split(BATCH)):
            optimizer.zero_grad(set_to_none=True)
            logits = model(augment(images[rows], strength))
            loss = F.cross_entropy(logits, labels[rows])
            loss.backward()
            optimizer.step()
            schedule.step()
            with torch.no_grad():
                weight = max(0.015, 2 / (batch + epoch * steps + 2))
                for target, source in zip(average.parameters(), model.parameters(), strict=True):
                    target.lerp_(source, weight)
            total += loss.item() * len(rows)
        if not math.isfinite(total):
            raise ArithmeticError("CNN training diverged")
        # Calibration consumes a permutation from the training RNG.
        if epoch in (0, 4, 9, 19, 29, epochs - 1):
            final = calibrate(average, images)
        state = {"shape": (epochs, len(images)), "epoch": epoch + 1}
        if epoch + 1 == epochs:
            state["calibrated"] = final.state_dict()
        else:
            state.update(model=model.state_dict(), average=average.state_dict(),
                         optimizer=optimizer.state_dict(), schedule=schedule.state_dict(),
                         random=torch.get_rng_state())
        with atomic_write(checkpoint) as stream:
            torch.save(state, stream)
        print(f"CNN {epoch + 1}/{epochs}: loss {total / len(images):.5f}", flush=True)
    return final


@torch.no_grad()
def export(model, images, path):
    layers = [fuse_conv_bn_eval(model[i], model[i + 1]) for i in (0, 4, 8)]
    layers.extend((fuse_linear_bn_eval(model[13], model[14]), model[17]))
    folded = nn.Sequential(layers[0], nn.ReLU(), layers[1], nn.ReLU(), layers[2],
                           nn.ReLU(), nn.Flatten(), layers[3], nn.ReLU(), layers[4])
    predictions = []
    for part in torch.from_numpy(images[:, None]).split(BATCH):
        x = part.float() / 255
        labels = folded(x).argmax(1)
        if not torch.equal(labels, model(x).argmax(1)):
            raise ArithmeticError("Batch normalization folding changed predictions")
        predictions.append(labels)
    with atomic_write(path) as stream:
        stream.write(b"CNN1")
        for i, layer in enumerate(layers):
            weights = layer.weight.numpy()
            if i == 3:
                weights = weights.reshape(128, 48, 4, 4)
            layout = weights.transpose(2, 3, 1, 0) if i < 4 else weights.T
            stream.write(layout.astype("<f4", copy=False).tobytes())
            stream.write(layer.bias.numpy().astype("<f4", copy=False).tobytes())
    return torch.cat(predictions).numpy()
