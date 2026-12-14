import argparse
import hashlib
import os
from pathlib import Path

from storage import atomic_write

for variable in ("OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS", "OMP_NUM_THREADS"):
    os.environ[variable] = "1"

MNIST = "731c5ac602752760c8e48fbffcf8c3b850d9dc2a2aedcf2cc48468fc17b673d1"


def train(data, out, resume):
    import torch

    import cnn
    import vae

    torch.set_num_threads(1)
    torch.set_num_interop_threads(1)
    images, labels = data["x_train"], data["y_train"]
    test, expected = data["x_test"], data["y_test"]
    model = cnn.fit(images, labels, out / "cnn.pt", resume)
    predicted = cnn.export(model, test, out / "mnist.cnn")
    print(f"Correct: {(predicted == expected).sum()} / {len(expected)}", flush=True)
    weights = vae.fit(images, labels, out / "vae.npz", resume)
    vae.export(weights, test, expected, predicted, out / "mnist.bin")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("task", choices=("digits", "pen", "csv"))
    parser.add_argument("input", type=Path, help="Keras mnist.npz or UJI ujipenchars2.txt")
    parser.add_argument("--out", type=Path, default=Path("models-out"))
    parser.add_argument("--resume", action="store_true", help="continue digit training at the last saved epoch")
    args = parser.parse_args()
    if args.resume and args.task != "digits":
        parser.error("--resume applies only to digits")
    args.out.mkdir(parents=True, exist_ok=True)
    if args.task == "pen":
        import pen

        pen.export(args.input, args.out / "hand.bin")
        return

    import numpy as np

    with args.input.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != MNIST:
            parser.error("Expected the original Keras mnist.npz archive (SHA-256 mismatch)")
    with np.load(args.input) as data:
        if args.task == "csv":
            images, labels = data["x_train"], data["y_train"]
            with atomic_write(args.out / "mnist_train.csv") as stream:
                for i in range(0, len(labels), 1024):
                    chunk = images[i:i + 1024].reshape(-1, 784)
                    np.savetxt(stream, np.column_stack((labels[i:i + 1024], chunk)), fmt="%d", delimiter=",")
        else:
            train(data, args.out, args.resume)


if __name__ == "__main__":
    main()
