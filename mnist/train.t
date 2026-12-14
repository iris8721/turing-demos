include "digit.ti"
include "model.ti"
include "data.ti"
include "training.ti"

const beta := 1.4
var gradient : array 1 .. parameters of real
var delta : array 1 .. nodes of real

procedure initialize (scratch : boolean)
    if not scratch then
        state.rate := 0.0001
        var f : int
        open : f, bundle, read
        if f <= 0 then
            fail ("Could not open " + bundle)
        end if
        loadWeights (f)
        close : f
        return
    end if
    state.rate := 0.002
    for n : 1 .. 6
        const layer := net (n)
        var scale := sqrt (6 / layer.inputs)
        if n = 2 or n = 6 then
            scale := 0.04 * sqrt (3.0)
        end if
        for i : layer.weights .. layer.bias - 1
            weight (i) := (randomUnit * 2 - 1) * scale
        end for
        for i : layer.bias .. layer.bias + layer.outputs - 1
            weight (i) := 0
            if n = 6 then
                weight (i) := -2.4
            end if
        end for
    end for
    weight (net (2).bias + 2) := -1.5
    weight (net (2).bias + 3) := -1.5
end initialize

procedure backprop (n : int)
    const layer := net (n)
    const first := layer.dst
    const last := first + layer.outputs - 1
    const offset := layer.bias - first
    for j : first .. last
        gradient (offset + j) += delta (j)
    end for
    var row := layer.weights - first
    for i : layer.src .. first - 1
        const x := value (i)
        var sum := 0.0
        if n = 1 then
            if x not= 0 then
                for j : first .. last
                    gradient (row + j) += x * delta (j)
                end for
            end if
        else
            if x not= 0 or n = 3 then
                for j : first .. last
                    const g := delta (j)
                    gradient (row + j) += x * g
                    sum += weight (row + j) * g
                end for
            end if
            delta (i) := sum
        end if
        row += layer.outputs
    end for
end backprop

procedure evaluate (image : Digit, target : int, training : boolean, var loss : real)
    encode (image)
    var dx, dy := 0.0
    if training then
        const radius := sqrt (-2 * ln (randomUnit))
        const angle := 6.283185307179586 * randomUnit
        dx := exp (value (head + 2)) * radius * cos (angle)
        dy := exp (value (head + 3)) * radius * sin (angle)
    end if
    decode (value (head) + dx, value (head + 1) + dy)
    for j : 1 .. pixels
        const p := value (raster + j - 1)
        const t := image (j) / 255
        if training then
            delta (raster + j - 1) := p - t
        end if
        loss -= t * ln (max (1.0e-12, p)) + (1 - t) * ln (max (1.0e-12, 1 - p))
    end for
    if training then
        for decreasing n : 6 .. 3
            backprop (n)
        end for
    end if

    % The class prior has variance 1/4; logSD is log sigma, not log variance.
    for k : 0 .. 1
        var centre := centreX (target)
        var noise := dx
        if k = 1 then
            centre := centreY (target)
            noise := dy
        end if
        const difference := value (head + k) - centre
        const logSD := value (head + 2 + k)
        const squaredSD := exp (2 * logSD)
        loss += beta * (2 * (squaredSD + difference ** 2) - 0.5 - ln (2.0) - logSD)
        if training then
            delta (head + k) := delta (latent + k) + beta * 4 * difference
            delta (head + 2 + k) := delta (latent + k) * noise + beta * (4 * squaredSD - 1)
        end if
    end for
    if training then
        backprop (2)
        backprop (1)
    end if
end evaluate

include "fit.ti"
fit (weight)
