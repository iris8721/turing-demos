# MNIST

Run `turing run main.t --jit` from this folder with desktop **turing-rs**, not OpenTuring. The weights and samples are included. No Python installation is needed to run the demos.

![Moving from 7 to 1 in the Turing viewer](preview.gif)

Hover to generate a digit. Dots are real samples, coloured by prediction. White rings mark errors.

- Click a dot to compare the original with its reconstruction. Click again to cycle through overlapping samples.
- Click empty space to return to the map or pin and release the preview.
- Press **7**, then **1** to watch one digit turn into the other.
- Tab switches views. Left and right browse samples. Esc closes the window.

## Handwriting

Press **W** or run `turing run words.t --jit`. Type up to 48 printable ASCII characters. Switch between Print and Cursive, or adjust slant, thickness and style. Click the paper to replay the strokes. Enter writes another take. Ctrl+S saves the page as `ink-1.png`, `ink-2.png`, etc.

The character shapes come from pen samples. The program computes spacing, curved joins, pen pressure and baseline movement across each word. It wasn't trained on whole words.

## Your own data

Place `mnist_train.csv` beside `main.t` (label followed by 784 byte values, optional header). The viewer shows the first 1,000 rows. The Turing trainers use the full CSV, setting aside 10% for validation. Allow space for a temporary pixel cache (about 47 MB for MNIST).

- `turing run train_cnn.t --jit` trains the classifier and writes `trained.cnn`.
- `turing run train.t --jit` trains the map and decoder and writes `trained.vae`.

Both start from the bundled weights. The bundled models have already seen the original MNIST training split. For a validation split unseen during pretraining, start with `-- scratch` in a clean folder. Training stops after ten epochs or five without improvement. An existing model is replaced only if validation loss improves.

Esc saves progress. Use `turing run train_cnn.t --jit -- resume` (or `train.t` for the VAE) to continue with the same CSV. Keep both `.state0` and `.state1` files. Use `-- restart` to reset the optimizer and start again from the bundle, or `-- scratch` for random weights.

With a CSV, the viewer loads the best saved weights per model. An old `mnist_model.dat` still works when there is no tuned CNN. Without a CSV, it always uses the bundled models and test set.

## Rebuilding the bundled models

Use Python 3.12 and `python -m pip install -r models/requirements.txt`. Supply the original [Keras mnist.npz](https://storage.googleapis.com/tensorflow/tf-keras-datasets/mnist.npz) and `ujipenchars2.txt` from [UJI](https://archive.ics.uci.edu/static/public/177/uji+pen+characters+version+2.zip). The scripts work offline.

```
python models/build.py digits mnist.npz
python models/build.py pen ujipenchars2.txt
python models/build.py csv mnist.npz
```

`digits` trains the CNN for 38 epochs and the VAE for 55, then writes `mnist.cnn` and `mnist.bin`. Add `--resume` to continue at the last saved epoch. `pen` fits `hand.bin`. `csv` converts just the training split for the Turing trainers. All outputs go to `models-out/` by default, not over the originals. Copy both digit files together to use them in the viewer. Numerical results can vary with CPU and library versions.

## Models and data

The variational autoencoder places each image on the map and generates a new one from just x and y. A separate CNN classifies 28×28 images. The bundled weights were trained on 60,000 images using NumPy and PyTorch. The viewer and local trainers run in Turing.

The CNN classified 9,962 of 10,000 test digits correctly. `turing run check.t --jit` checks the first 1,000, their coordinates, reconstruction error and the 7-to-1 transition.

- `mnist.bin` includes the autoencoder, a cached index and the first 1,000 test images and labels from [MNIST](https://keras.io/api/datasets/mnist/) by Yann LeCun, Corinna Cortes and Christopher Burges. The sample data is repacked from the original and remains under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/), copyright Yann LeCun and Corinna Cortes.
- `hand.bin` uses [UJI Pen Characters (Version 2)](https://doi.org/10.24432/C5FG8S) by F. Prat, M. Castro, D. Llorens, A. Marzal and J. Vilar ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)). Strokes were resampled, aligned and reduced to a mean and four variation axes per character. Additional punctuation was drawn separately.
