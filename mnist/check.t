include "digit.ti"
include "cnn.ti"
include "model.ti"
include "data.ti"
include "legacy.ti"
include "samples.ti"

loadDemo
var image : Digit
var correct := 0
var squaredError := 0.0
for i : 1 .. imageCount
    getSample (i, image)
    encode (image)
    assert abs (value (head) - coordX (i)) < 0.0001
    assert abs (value (head + 1) - coordY (i)) < 0.0001
    decode (value (head), value (head + 1))
    for j : 1 .. pixels
        const difference := value (raster + j - 1) - image (j) / 255
        squaredError += difference * difference
    end for
    const digitClass := classify (image)
    assert digitClass = guesses (i)
    if digitClass = labels (i) then
        correct += 1
    end if
end for
close : demo
assert correct >= imageCount * 0.99
put correct, " / ", imageCount, " test images classified correctly"
const mse := squaredError / (imageCount * pixels)
assert mse < 0.040
put "Reconstruction MSE: ", mse : 0 : 6

function topStroke (y : real) : int
    decode (centreX (7), y)
    var intensity := 0
    for i : 1 .. pixels
        image (i) := round (value (raster + i - 1) * 255)
    end for
    for row : 4 .. 10
        for col : 3 .. 11
            intensity += image (row * side + col + 1)
        end for
    end for
    result intensity
end topStroke

const seven := topStroke (centreY (7))
assert classify (image) = 7
const halfway := topStroke ((centreY (7) + centreY (1)) / 2)
const one := topStroke (centreY (1))
assert classify (image) = 1
assert seven > halfway and halfway > one
put "7 to 1: upper-left stroke intensity ", seven, " -> ", halfway, " -> ", one
