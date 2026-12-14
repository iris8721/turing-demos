include "flow.ti"
View.Set ("graphics:192;128,nobuttonbar,offscreenonly")
GPU.Open ("fluid.wgsl")
allocateTank
put GPU.Name
for i : 0 .. 255
    const grey := RGB.AddColour (i / 255, i / 255, i / 255)
end for

function residual : real
    measureDivergence
    params (1) := 0.06
    GPU.Draw ("error", 0, 0, simWidth, simHeight, divergence, 0, 0, 0, params)
    var resultSum := 0.0
    for y : 36 .. 91
        for x : 64 .. 127
            var r, g, b : real
            RGB.GetColour (whatdotcolour (x, y), r, g, b)
            resultSum += r * r
        end for
    end for
    result resultSum
end residual

emptyTank
segment (0.5, 0.5, 0.5, 0.5, 0.046)
impulse (80, -35, 0)
const before := residual
project
const after := residual
put "Squared divergence: ", before : 0 : 3, " -> ", after : 0 : 3
assert before > 1 and after < before * 0.1

emptyTank
barrier (0.5, 0, 0.5, 1, true)
segment (0.445, 0.5, 0.445, 0.5, 0.018)
pigment (1, 0, 0)
segment (0.445, 0.5, 0.445, 0.5, 0.09)
impulse (570, 0, 0)
for i : 1 .. 12
    advanceFlow (dt)
end for
GPU.Draw ("copy", 0, 0, simWidth, simHeight, dye.front, 0, 0, 0, params)
var left, right := 0.0
for y : 0 .. simHeight - 1 by 2
    for x : 0 .. simWidth - 1 by 2
        var r, g, b : real
        RGB.GetColour (whatdotcolour (x, y), r, g, b)
        if x < simWidth div 2 then
            left += r
        else
            right += r
        end if
    end for
end for
assert left > 0.1 and right = 0
GPU.Close
Window.Hide (defWinId)
