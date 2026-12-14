include "digit.ti"
include "data.ti"
include "cnn.ti"

const checkpoint := tunedClassifier
include "cnn_training.ti"
fit (kernels)
