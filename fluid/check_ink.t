include "flow.ti"
GPU.Open ("fluid.wgsl")
allocateTank
View.Set ("graphics:1320;880,nobuttonbar,offscreenonly")
for i : 0 .. 255
    const shade := RGB.AddColour (i / 255, 0, 0)
end for

function strength (x, y : int) : real
    var r, g, b : real
    RGB.GetColour (whatdotcolour (x, y), r, g, b)
    result r
end strength

emptyTank
segment (0.2, 0.5, 0.8, 0.5, 0.04)
pigment (1, 0, 0)
GPU.Draw ("copy", 0, 0, width, height, dye.front, 0, 0, 0, params)
for x : 265 .. 1054
    assert strength (x, 440) > 0.99
end for
assert abs (strength (660, 475) - exp (-1.0)) < 0.02
assert strength (660, 600) = 0

for i : 1 .. 60
    advanceFlow (dt)
end for
GPU.Draw ("copy", 0, 0, width, height, dye.front, 0, 0, 0, params)
assert abs (strength (660, 440) - exp (-inkDecay)) < 0.03
barrier (0.5, 0.4, 0.5, 0.6, false)
GPU.Draw ("copy", 0, 0, width, height, dye.front, 0, 0, 0, params)
assert strength (660, 440) = 0 and strength (760, 440) > 0.35
emptyTank
GPU.Draw ("copy", 0, 0, width, height, dye.front, 0, 0, 0, params)
assert strength (760, 440) = 0
GPU.Close
Window.Hide (defWinId)
