View.Set ("graphics:1000;740,nobuttonbar,offscreenonly")
include "pen.ti"
include "editor.ti"

function strokes : int
    var count := 0
    for i : 1 .. total
        if lift (i) then
            count += 1
        end if
    end for
    result count
end strokes

procedure checkSheet
    assert total > 0 and lift (1)
    for i : 1 .. total
        const radius := widthAt (i)
        assert radius > 0
        assert px (i) - radius >= 0 and px (i) + radius <= maxx
        assert py (i) - radius >= 210 and py (i) + radius <= 649
    end for
end checkSheet

loadPen
edit (1)
edit (211)
edit (8)
edit (211)
edit (127)
compose
savePage
assert text = "" and caret = 0 and total = 0 and saved = ""
edit (32)
compose
assert total = 0
edit (8)
edit (ord ("e"))
edit (ord ("e"))
edit (199)
edit (8)
assert text = "ee" and caret = 0

cursive := false
compose
assert strokes = 2
var second := 2
loop
    exit when lift (second)
    second += 1
end loop
const firstWidth := px (second - 1) - px (1)
const secondWidth := px (total) - px (second)
assert abs (firstWidth - secondWidth) > 0.1

cursive := true
compose
assert strokes = 1
var light, heavy := widthAt (1)
for i : 2 .. total
    light := min (light, widthAt (i))
    heavy := max (heavy, widthAt (i))
    assert (px (i) - px (i - 1)) ** 2 + (py (i) - py (i - 1)) ** 2 < 24 ** 2
end for
assert heavy > 1.5 * light

edit (205)
edit (32)
assert text = "e e" and caret = 2
compose
assert strokes = 2
Draw.FillBox (0, 210, maxx, 649, paper)
trace (total)
for y : 210 .. 649
    assert whatdotcolour (500, y) = paper
end for
edit (211)
edit (8)
edit (ord ("h"))
assert text = "eh"
compose
assert strokes = 1
% A looped entry must leave the chord between the e and the h stem.
const stem := total - points - steps + 1
const dx := px (stem) - px (points)
const dy := py (stem) - py (points)
var bend := 0.0
for i : points + 1 .. stem - 1
    bend := max (bend, abs ((px (i) - px (points)) * dy - (py (i) - py (points)) * dx))
end for
assert bend > 12 * sqrt (dx * dx + dy * dy)
Draw.FillBox (0, 210, maxx, 649, paper)
trace (total)
for i : points + 1 .. stem - 1
    assert whatdotcolour (round (px (i)), round (py (i))) not= paper
end for

text := "it it"
compose
assert strokes = 6
for direction : -1 .. 1 by 2
    angle := 25 * direction
    style := direction
    thickness := 8
    text := "high flying high flying"
    compose
    checkSheet
    assert py (1) > 432 and py (total) < 432
    text := ""
    for code : 33 .. 126
        text += chr (code)
        if length (text) = 47 then
            compose
            checkSheet
            text := ""
        end if
    end for
end for

edit (1)
for i : 1 .. 48
    edit (ord ("h"))
end for
edit (ord ("!"))
assert caret = 48 and length (text) = 48 and text (48) = "h"
compose
checkSheet
assert strokes = 1
Draw.FillBox (0, 210, maxx, 649, paper)
trace (total div 2)
savePage
assert drawn = total and File.Exists (saved)
const page := Pic.FileNew (saved)
assert Pic.Width (page) = 1000 and Pic.Height (page) = 440
Draw.FillBox (0, 210, maxx, 649, paper)
Pic.Draw (page, 0, 210, picCopy)
Pic.Free (page)
File.Delete (saved)
const background := whatdotcolour (0, 210)
assert whatdotcolour (round (px (1)), round (py (1))) not= background
assert whatdotcolour (round (px (total)), round (py (total))) not= background
put "Handwriting strokes, spacing, editing and 48-character PNG passed"
Window.Hide (defWinId)
