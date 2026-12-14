View.Set ("graphics:180;160,nobuttonbar,offscreenonly")
const maxWidth := 97
const maxHeight := 65
include "art.ti"
include "project.ti"

var redPixels, greenPixels, bluePixels : Plane

procedure readPixels
    var average : int
    sampleChannel (redPixels, average, 1, 0, 0)
    sampleChannel (greenPixels, average, 0, 1, 0)
    sampleChannel (bluePixels, average, 0, 0, 1)
end readPixels

function trueError : real
    readPixels
    var sum := 0.0
    for i : 0 .. samples - 1
        const dr := targetR (i) - redPixels (i)
        const dg := targetG (i) - greenPixels (i)
        const db := targetB (i) - bluePixels (i)
        sum += dr * dr + dg * dg + db * db
    end for
    result sum
end trueError

procedure comparePixels (p : int)
    assert Pic.Width (p) = width and Pic.Height (p) = height
    readPixels
    Pic.Draw (p, left, bottom, picCopy)
    for c : 1 .. 3
        for value : 0 .. 255
            var r, g, b := 0
            case c of
                label 1 : r := value
                label 2 : g := value
                label 3 : b := value
            end case
            RGB.SetColour (value, r / 255, g / 255, b / 255)
        end for
        for y : 0 .. height - 1
            for x : 0 .. width - 1
                const i := y * width + x
                const byte := View.WhatDotColour (left + x, bottom + y)
                case c of
                    label 1 : assert byte = redPixels (i)
                    label 2 : assert byte = greenPixels (i)
                    label 3 : assert byte = bluePixels (i)
                end case
            end for
        end for
    end for
end comparePixels

procedure improve (steps : int)
    var previous := trueError
    assert errorSum = previous
    for step : 1 .. steps
        const count := layers
        addLayer
        const measured := trueError
        if layers > count then
            assert measured < previous
        else
            assert measured = previous
        end if
        assert errorSum = measured and bestGain = previous - measured
        previous := measured
    end for
end improve

procedure checkVector
    var f : int
    open : f, "work.svg", get
    var s : string
    get : f, s : *
    assert index (s, "viewBox=\"0 0 97 65\"") > 0
    get : f, s : *
    assert index (s, "<rect ") = 1 and index (s, colourText (meanR, meanG, meanB)) > 0
    get : f, s : *
    assert index (s, "fill-opacity=\"0.65\"") > 0
    for i : 1 .. layers
        get : f, s : *
        const t := history (i)
        const points := intstr (t.x1) + "," + intstr (height - t.y1) + " " + intstr (t.x2) + "," +
            intstr (height - t.y2) + " " + intstr (t.x3) + "," + intstr (height - t.y3)
        assert index (s, "<polygon ") = 1 and index (s, points) > 0
        assert index (s, colourText (channel (t.r), channel (t.g), channel (t.b))) > 0
    end for
    get : f, s : *
    assert s = "</g></svg>" and eof (f)
    close : f
end checkVector

var serial := 1
loop
    exit when not Dir.Exists ("triangle-check-" + intstr (serial)) and not File.Exists ("triangle-check-" + intstr (serial))
    serial += 1
end loop
const work := "triangle-check-" + intstr (serial)
Dir.Create (work)
assert Error.Last = 0
Dir.Change (work)
assert Error.Last = 0
assert loadPhoto ("../puffin.jpg")
assert width = 97 and height = 65
const firstID := signature
Pic.Draw (photo, left, bottom, picCopy)
assert trueError = 0
restart
const initial := trueError
improve (24)
assert layers > 0 and errorSum < initial / 2
const count := layers
const state := seed
const score := errorSum
assert exportArt ("work.png") and exportArt ("work.svg")
assert not exportArt ("work.png") and not exportArt ("work.svg")
checkVector
const png := Pic.FileNew ("work.png")
comparePixels (png)
assert saveProject
const saved := projectName (1)
const interrupted := projectName (2) + ".part"
var f : int
open : f, interrupted, put
put : f, "unrelated"
close : f
improve (4)
const continued := Pic.New (left, bottom, right, top)
const continuedSeed := seed
assert saveProject
const damaged := projectName (3)
open : f, damaged, put
put : f, "Triangles-1 ", signature
put : f, "3 10 900."
put : f, "0 0 88"
close : f
open : f, interrupted, get
var line : string
get : f, line : *
assert line = "unrelated"
close : f
open : f, "bad.png", put
put : f, "not an image"
close : f
assert not loadPhoto ("bad.png") and not loadPhoto ("missing.JPEG")
assert layers > count and seed = continuedSeed
File.Delete ("bad.png")
assert loadPhoto ("work.png") and signature not= firstID
assert not stageProject (saved) and not resumeProject
assert layers = 0 and errorSum = trueError
assert saveProject and projectName (1) not= saved
File.Delete (projectName (1))
assert loadPhoto ("../puffin.jpg") and resumeProject
assert layers = count and seed = state and score = errorSum
comparePixels (png)
checkVector
improve (4)
assert seed = continuedSeed
comparePixels (continued)
assert stageProject (saved)
pendingError := "0."
assert not applyProject and seed = continuedSeed
comparePixels (continued)
Pic.Free (png)
Pic.Free (continued)
File.Delete (saved)
File.Delete (damaged)
File.Delete (interrupted)
File.Delete ("work.svg")
File.Delete ("work.png")
RGB.SetColour (0, 1, 1, 1)
RGB.SetColour (1, 0, 0, 0)
Draw.Line (0, 0, 96, 0, 0)
Draw.Dot (96, 0, 1)
Pic.ScreenSave (0, 0, 96, 0, "edge.PNG")
assert loadPhoto ("edge.PNG") and width = 97 and height = 1
assert targetR (96) = 0 and targetB (95) = 255
const edgeError := errorSum
improve (8)
assert errorSum < edgeError
File.Delete ("edge.PNG")
Pic.Free (photo)
Dir.Change ("..")
Dir.Delete (work)
assert Error.Last = 0
put "Triangles: RGB, geometry, exports and resume passed"
Window.Hide (defWinId)
