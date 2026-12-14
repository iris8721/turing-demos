import json

import numpy as np
from scipy.special import expit

from storage import atomic_write

BATCH = 256
EPOCHS = 55
CENTRES = np.array([
    [-2.7, -2], [2.25, 2], [-2.25, 2], [0, 2], [0.9, -2],
    [-2.25, 0], [-0.9, -2], [2.25, 0], [0, 0], [2.7, -2],
], dtype=np.float32)


def initialize(rng):
    weights = []
    sizes = ((784, 128), (128, 4), (2, 64), (64, 96), (96, 64), (64, 784))
    for stage, (inputs, outputs) in enumerate(sizes):
        scale = 0.04 if stage in (1, 5) else (2 / inputs) ** 0.5
        matrix = rng.normal(size=(inputs, outputs)).astype(np.float32) * np.float32(scale)
        weights.extend((matrix, np.zeros(outputs, dtype=np.float32)))
    weights[3][2:] = -1.5
    weights[-1][:] = -2.4
    return weights


def encode(weights, images):
    hidden = np.maximum(images @ weights[0] + weights[1], 0)
    return hidden, hidden @ weights[2] + weights[3]


def gradients(weights, images, labels, beta, rng):
    hidden, code = encode(weights, images)
    mean = code[:, :2]
    std = np.exp(code[:, 2:])
    delta = std * rng.standard_normal(mean.shape, dtype=np.float32)
    activations = [mean + delta]
    for i in (4, 6, 8):
        activations.append(np.maximum(activations[-1] @ weights[i] + weights[i + 1], 0))
    error = expit(activations[-1] @ weights[10] + weights[11]) - images
    gradient = [None] * len(weights)
    for i in (10, 8, 6, 4):
        previous = activations.pop()
        gradient[i] = previous.T @ error
        gradient[i + 1] = error.sum(axis=0)
        error = error @ weights[i].T
        if i > 4:
            error *= previous > 0
    code_error = np.concatenate((
        error + beta * (mean - CENTRES[labels]) / 0.25,
        error * delta + beta * (std**2 / 0.25 - 1),
    ), axis=1)
    gradient[2] = hidden.T @ code_error
    gradient[3] = code_error.sum(axis=0)
    hidden_error = (code_error @ weights[2].T) * (hidden > 0)
    gradient[0] = images.T @ hidden_error
    gradient[1] = hidden_error.sum(axis=0)
    return gradient


def fit(images, labels, checkpoint, resume, epochs=EPOCHS):
    rng = np.random.default_rng(773)
    weights = initialize(rng)
    moment = [np.zeros_like(w) for w in weights]
    variance = [np.zeros_like(w) for w in weights]
    images = images.reshape(-1, 784).astype(np.float32) / 255
    start = step = 0
    if resume and checkpoint.exists():
        with np.load(checkpoint) as state:
            if tuple(state["shape"]) != (epochs, len(images)):
                raise ValueError("VAE checkpoint is for a different training schedule")
            start, step = map(int, state["progress"])
            rng.bit_generator.state = json.loads(str(state["random"]))
            for i, array in enumerate(weights + moment + variance):
                array[:] = state[f"arr_{i}"]
    for epoch in range(start, epochs):
        rate = 0.002 if epoch < 28 else 0.001 if epoch < 44 else 0.0004
        beta = max(1.4, 9 - 0.45 * epoch)
        order = rng.permutation(len(labels))
        for offset in range(0, len(order), BATCH):
            rows = order[offset:offset + BATCH]
            gradient = gradients(weights, images[rows], labels[rows], beta, rng)
            step += 1
            alpha = rate * np.sqrt(1 - 0.999**step) / (1 - 0.9**step)
            for w, m, v, g in zip(weights, moment, variance, gradient, strict=True):
                g /= len(rows)
                m *= 0.9
                m += 0.1 * g
                v *= 0.999
                v += 0.001 * g * g
                w -= np.float32(alpha) * m / (np.sqrt(v) + 1e-7)
        if not all(np.isfinite(w).all() for w in weights):
            raise ArithmeticError("VAE training diverged")
        with atomic_write(checkpoint) as stream:
            np.savez(stream, *weights, *moment, *variance, progress=(epoch + 1, step),
                     shape=(epochs, len(images)), random=json.dumps(rng.bit_generator.state))
        print(f"VAE {epoch + 1}/{epochs}", flush=True)
    return weights


def export(weights, images, labels, predictions, path):
    count = 1000
    if min(len(images), len(labels), len(predictions)) < count:
        raise ValueError("The viewer needs 1,000 test images, labels and predictions")
    pixels = images.reshape(-1, 784).astype(np.float32) / 255
    _, code = encode(weights, pixels)
    decoded = code[:, :2]
    for i in (4, 6, 8):
        decoded = np.maximum(decoded @ weights[i] + weights[i + 1], 0)
    error = expit(decoded @ weights[10] + weights[11]) - pixels
    print(f"Reconstruction MSE ({len(images)} test images): {np.mean(error**2):.6f}")
    with atomic_write(path) as stream:
        stream.write(b"VAE2")
        for array in weights:
            stream.write(array.astype("<f4", copy=False).tobytes())
        for array in (labels, predictions):
            stream.write(array[:count].astype("<i4", copy=False).tobytes())
        stream.write(code[:count, :2].T.astype("<f4", copy=False).tobytes())
        stream.write(images[:count].tobytes())
