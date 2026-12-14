include "physics.ti"

function areaRatio (b : int) : real
    var area := 0.0
    for i : first (b) .. last (b)
        const j := nextPt (i)
        area += px (i) * py (j) - px (j) * py (i)
    end for
    result area / volume (b)
end areaRatio

procedure frames (n, x, y : int)
    for f : 1 .. n
        advance (16, x, y)
        for i : 1 .. count
            assert px (i) >= 0 and px (i) < arenaWidth
            assert py (i) >= floorY and py (i) < arenaHeight
        end for
    end for
end frames

function clockwise (a, b, c : int) : boolean
    result (px (b) - px (a)) * (py (c) - py (a)) < (py (b) - py (a)) * (px (c) - px (a))
end clockwise

function clearance (i, a, b : int) : real
    const dx := px (b) - px (a)
    const dy := py (b) - py (a)
    const u := px (i) - px (a)
    const v := py (i) - py (a)
    const t := min (1.0, max (0.0, (u * dx + v * dy) / (dx * dx + dy * dy)))
    result sqrt ((u - t * dx) ** 2 + (v - t * dy) ** 2)
end clearance

procedure checkTiming
    var x, y : array 1 .. capacity of real
    resetScene
    grab (688, 210)
    frames (10, 300, 560)
    for i : 1 .. count
        x (i) := px (i)
        y (i) := py (i)
    end for
    assert py (first (3)) > 300
    for mode : 1 .. 2
        resetScene
        grab (688, 210)
        if mode = 1 then
            for f : 1 .. 5
                advance (5, 300, 560)
                advance (0, 300, 560)
                advance (27, 300, 560)
            end for
        else
            advance (5, 300, 560)
            advance (1000, 300, 560)
            advance (11, 300, 560)
            frames (6, 300, 560)
        end if
        for i : 1 .. count
            assert abs (px (i) - x (i)) < 0.001 and abs (py (i) - y (i)) < 0.001
        end for
    end for
    advance (7, 300, 560)
    resetScene
    const height := py (first (3))
    advance (1, 300, 560)
    assert py (first (3)) = height
end checkTiming

checkTiming
resetScene
var cx, cy : real
centre (2, cx, cy)
const before := cx
grab (175, 170)
frames (40, 638, 150)
centre (2, cx, cy)
assert cx > before + radius (2)

resetScene
frames (75, 0, 0)
centre (3, cx, cy)
grab (round (cx), round (cy))
frames (28, 730, 464)
centre (3, cx, cy)
assert cy > 420
grip := 0
frames (50, 0, 0)
centre (3, cx, cy)
assert cy < 250
for b : 1 .. balls
    assert abs (areaRatio (b) - 1) < 0.02
end for

resetScene
const hem := sheet - 1
const startX := px (hem)
grab (round (startX), round (py (hem)))
frames (22, 805, 230)
assert px (hem) > startX + 140

resetScene
cut (288, 676, 290, 290)
frames (45, 0, 0)
assert px (sheet - 7) - px (sheet - 9) > 180
cut (530, 200, 875, 200)
frames (80, 0, 0)
for i : first (3) .. last (3)
    assert py (i) < floorY + 30
end for
assert abs (areaRatio (1) - 1) < 0.02

resetScene
gravity := -gravity
frames (75, 0, 0)
centre (3, cx, cy)
assert cy > arenaHeight / 2 and abs (areaRatio (3) - 1) < 0.04

resetScene
grab (300, 370)
for f : 1 .. 22
    frames (1, 315, 715)
    for row : 0 .. rows - 1
        for col : 1 .. cols
            const a := row * stride + col
            assert clockwise (a, a + 1, a + stride + 1)
            assert clockwise (a, a + stride + 1, a + stride)
        end for
    end for
end for
assert py (sheet - 8) > 430

resetScene
cut (510, 200, 890, 200)
grab (685, 345)
var closest := 1000.0
for f : 1 .. 30
    frames (1, 120, 720)
    for a : 1 .. rows
        const b := a * stride
        closest := min (closest, clearance (held, b, b + stride))
    end for
    for a : first (3) .. last (3)
        if intact (rim (a)) then
            for i : first (3) .. last (3)
                if degree (i) > 0 and i not= a and i not= nextPt (a) then
                    assert clearance (i, a, nextPt (a)) > 7
                end if
            end for
        end if
    end for
end for
assert closest > 6 and closest < 12

resetScene
grab (688, 210)
closest := 1000
for f : 1 .. 40
    frames (1, 513, 610)
    for i : first (3) .. last (3)
        closest := min (closest, clearance (stride, i, nextPt (i)))
    end for
    assert abs (areaRatio (3) - 1) < 0.06
end for
assert closest > 2 and closest < 8
grip := 0
frames (25, 0, 0)
assert abs (areaRatio (3) - 1) < 0.02
put "Soft body checks passed."
