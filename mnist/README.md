# MNIST

Run `turing run main.t --jit` with [Turing](https://github.com/iris8721/turing). The models and samples are included. Press W for handwriting.

![Moving from 7 to 1](preview.gif)

A variational autoencoder maps digits to points and decodes any position. Dot colours show CNN predictions. White rings mark errors. The classifier got 9,962 of 10,000 test digits right.

## Training

Place `mnist_train.csv` here (label, then 784 pixels). The viewer shows 1,000 rows. Both trainers use the full CSV with 10% held out.

```
turing run train_cnn.t --jit
turing run train.t --jit
```

Esc checkpoints. Append `-- resume` to continue, `-- restart` to reset from bundled weights, or `-- scratch` for random weights. Use scratch for a holdout unseen during pretraining.

## Rebuilding the bundled models

Use Python 3.12, [mnist.npz](https://storage.googleapis.com/tensorflow/tf-keras-datasets/mnist.npz) and [ujipenchars2.txt](https://archive.ics.uci.edu/static/public/177/uji+pen+characters+version+2.zip).

```
python -m pip install -r models/requirements.txt
python models/build.py digits mnist.npz
python models/build.py pen ujipenchars2.txt
python models/build.py csv mnist.npz
```

Outputs go to `models-out/`. Add `--resume` to `digits` to continue training.

## Data

- `mnist.bin` includes the autoencoder, a cached index and the first 1,000 test images and labels from [MNIST](https://keras.io/api/datasets/mnist/) by Yann LeCun, Corinna Cortes and Christopher Burges. The sample data is repacked from the original and remains under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/), copyright Yann LeCun and Corinna Cortes.
- `hand.bin` uses [UJI Pen Characters (Version 2)](https://doi.org/10.24432/C5FG8S) by F. Prat, M. Castro, D. Llorens, A. Marzal and J. Vilar ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)). Strokes were resampled, aligned and reduced to a mean and four variation axes per character. Additional punctuation was drawn separately.
