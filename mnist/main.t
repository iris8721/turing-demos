View.Set ("graphics:1000;740,title:MNIST,nobuttonbar,cursor,offscreenonly")
include "digit.ti"
include "cnn.ti"
include "model.ti"
include "data.ti"
include "legacy.ti"
include "samples.ti"
include "writing.ti"
loadSamples

const paper := RGB.AddColour (0.059, 0.067, 0.086)
const panel := RGB.AddColour (0.086, 0.098, 0.125)
const grid := RGB.AddColour (0.126, 0.145, 0.180)
const rule := RGB.AddColour (0.235, 0.266, 0.314)
const muted := RGB.AddColour (0.631, 0.675, 0.746)
const ink := RGB.AddColour (0.941, 0.953, 0.976)
const good := RGB.AddColour (0.325, 0.859, 0.667)
const bad := RGB.AddColour (1.0, 0.420, 0.396)
var palette : array 0 .. 9 of int
palette (0) := RGB.AddColour (0.270, 0.745, 1.0)
palette (1) := RGB.AddColour (0.996, 0.824, 0.318)
palette (2) := RGB.AddColour (0.686, 0.537, 1.0)
palette (3) := RGB.AddColour (1.0, 0.514, 0.765)
palette (4) := RGB.AddColour (0.286, 0.910, 0.863)
palette (5) := RGB.AddColour (1.0, 0.541, 0.267)
palette (6) := good
palette (7) := RGB.AddColour (0.502, 0.592, 1.0)
palette (8) := RGB.AddColour (0.788, 0.902, 0.404)
palette (9) := bad
var shade : array 0 .. 255 of int
for i : 0 .. 255
    const level := i / 255
    shade (i) := RGB.AddColour (level, level, level)
end for
const titleFont := Font.New ("Arial:15:bold")
const bodyFont := Font.New ("Arial:12")
const smallFont := Font.New ("Consolas:10")
const numberFont := Font.New ("Consolas:13:bold")
const cx := 350
const cy := 394
const scale := 68
const radius := 306
const hitRadius := 5
var extent := radius / scale
for i : 1 .. imageCount
    extent := max (extent, max (abs (coordX (i)), abs (coordY (i))))
end for
const zoom := radius / extent
var pointX, pointY : array 1 .. capacity of int

procedure paint (image : Digit, x, y, size : int)
    Draw.FillBox (x, y, x + side * size - 1, y + side * size - 1, black)
    for row : 0 .. side - 1
        const v := y + (side - 1 - row) * size
        for col : 0 .. side - 1
            const p := image (row * side + col + 1)
            if p > 0 then
                const u := x + col * size
                Draw.FillBox (u, v, u + size - 1, v + size - 1, shade (p))
            end if
        end for
    end for
end paint

procedure circle (x, y, size, colourNo, background : int, ring : boolean)
    var r, g, b, br, bg, bb : real
    RGB.GetColour (colourNo, r, g, b)
    RGB.GetColour (background, br, bg, bb)
    for dy : -size - 1 .. size + 1
        for dx : -size - 1 .. size + 1
            const distance := sqrt (dx * dx + dy * dy) - size
            var coverage := 0.75 - distance
            if ring then
                coverage := 1.15 - abs (distance)
            end if
            if coverage >= 1 then
                Draw.Dot (x + dx, y + dy, colourNo)
            elsif coverage > 0 then
                const edge := RGB.AddColour (br + coverage * (r - br),
                    bg + coverage * (g - bg), bb + coverage * (b - bb))
                Draw.Dot (x + dx, y + dy, edge)
            end if
        end for
    end for
end circle

procedure drawMap
    Draw.FillBox (0, 0, maxx, maxy, paper)
    Draw.FillBox (686, 0, maxx, maxy, panel)
    Draw.Line (686, 0, 686, maxy, rule)
    for k : -floor (extent) .. floor (extent)
        const x := cx + round (k * zoom)
        const y := cy + round (k * zoom)
        var colourNo := grid
        if k = 0 then
            colourNo := rule
        end if
        Draw.Line (x, cy - radius, x, cy + radius, colourNo)
        Draw.Line (cx - radius, y, cx + radius, y, colourNo)
        Font.Draw (intstr (k), x - 5, cy - radius - 21, smallFont, muted)
        Font.Draw (intstr (k, 2), 16, y - 4, smallFont, muted)
    end for
    Draw.Box (cx - radius, cy - radius, cx + radius, cy + radius, rule)
    for i : 1 .. imageCount
        const x := cx + round (coordX (i) * zoom)
        const y := cy + round (coordY (i) * zoom)
        pointX (i) := x
        pointY (i) := y
        circle (x, y, 3, palette (guesses (i)), paper, false)
        if guesses (i) not= labels (i) then
            circle (x, y, hitRadius, ink, paper, true)
        end if
    end for
    for d : 0 .. 9
        circle (49 + 45 * d, 32, 4, palette (d), paper, false)
        Font.Draw (intstr (d), 60 + 45 * d, 26, numberFont, palette (d))
    end for
    circle (524, 32, hitRadius, ink, paper, true)
    Font.Draw ("Wrong guess", 539, 28, smallFont, muted)
    Draw.Line (710, 296, 973, 296, rule)
    Draw.Line (710, 104, 973, 104, rule)
    Font.Draw ("Click dot to inspect  Tab: map", 714, 77, smallFont, muted)
    Font.Draw ("< >   Browse      0-9   Morph", 714, 52, smallFont, muted)
    Font.Draw ("Empty: pin / release  Esc: quit", 714, 27, smallFont, muted)
end drawMap

function nearest (x, y, limit : int) : int
    var best := 0
    var distance := limit
    for i : 1 .. imageCount
        const dx := x - pointX (i)
        const dy := y - pointY (i)
        const square := dx * dx + dy * dy
        if square <= distance then
            best := i
            distance := square
        end if
    end for
    result best
end nearest

function pick (x, y, selected : int) : int
    const hit := nearest (x, y, hitRadius * hitRadius)
    if hit not= 0 and selected not= 0 and pointX (selected) = pointX (hit) and pointY (selected) = pointY (hit) then
        for decreasing i : selected - 1 .. 1
            if pointX (i) = pointX (hit) and pointY (i) = pointY (hit) then
                result i
            end if
        end for
    end if
    result hit
end pick

var current := 1
var browsing, pinned := false
var cursorX := cx + round (centreX (7) * zoom)
var cursorY := cy + round (centreY (7) * zoom)
var lastSample := 0
var wasBrowsing := false
var original, generated : Digit
var decodedGuess : int

procedure showSample
    if lastSample = current and wasBrowsing = browsing then
        return
    end if
    wasBrowsing := browsing
    if lastSample not= current then
        getSample (current, original)
        lastSample := current
    end if
    Draw.FillBox (704, 108, 986, 292, panel)
    var caption := "Nearest sample"
    if browsing then
        caption := "Reconstruction"
        paint (generated, 716, 137, 4)
    else
        paint (original, 716, 137, 4)
    end if
    Font.Draw (caption, 716, 264, bodyFont, ink)
    Font.Draw ("#" + intstr (current) + " / " + intstr (imageCount), 846, 222, smallFont, muted)
    Font.Draw ("Label   " + intstr (labels (current)), 846, 192, numberFont, ink)
    var colourNo := good
    if guesses (current) not= labels (current) then
        colourNo := bad
    end if
    Font.Draw ("Guess   " + intstr (guesses (current)), 846, 162, numberFont, colourNo)
end showSample

procedure refresh
    var x := (cursorX - cx) / zoom
    var y := (cursorY - cy) / zoom
    if browsing then
        cursorX := pointX (current)
        cursorY := pointY (current)
        x := coordX (current)
        y := coordY (current)
    else
        current := nearest (cursorX, cursorY, maxint)
    end if

    decode (x, y)
    for i : 1 .. pixels
        generated (i) := round (255 * value (raster + i - 1))
    end for
    showSample
    Draw.FillBox (704, 302, 987, maxy, panel)
    var heading := "Generated"
    if browsing then
        heading := "Original"
        paint (original, 716, 424, 9)
        decodedGuess := guesses (current)
    else
        paint (generated, 716, 424, 9)
        decodedGuess := guess (generated)
    end if
    Font.Draw (heading, 715, 704, titleFont, ink)
    Font.Draw ("Write  [W]", 888, 705, smallFont, muted)
    Font.Draw ("Prediction", 716, 356, bodyFont, ink)
    circle (937, 362, 5, palette (decodedGuess), panel, false)
    Font.Draw (intstr (decodedGuess), 951, 355, titleFont, palette (decodedGuess))
    View.Update
end refresh

procedure writeWords (mouseDown : boolean)
    Handwriting.show (false, mouseDown)
    lastSample := 0
    drawMap
    refresh
end writeWords

drawMap
refresh
var mx, my, buttons : int
var held := false
var dirty := false
var frames := 0
var fromX, fromY, toX, toY : int
loop
    const started := Time.Elapsed
    Mouse.Where (mx, my, buttons)
    const edge := max (abs (mx - cx), abs (my - cy))
    if buttons = 1 and not held and mx >= 872 and mx <= 986 and my >= 688 and my <= 732 then
        frames := 0
        writeWords (true)
    elsif buttons = 1 and not held and edge <= radius + hitRadius then
        var selected := 0
        if browsing then
            selected := current
        end if
        const hit := pick (mx, my, selected)
        if hit not= 0 or edge <= radius then
            frames := 0
            dirty := true
            if hit not= 0 then
                current := hit
                browsing := true
                pinned := false
            else
                cursorX := mx
                cursorY := my
                pinned := not browsing and not pinned
                browsing := false
            end if
        end if
    end if
    if not browsing and not pinned and edge <= radius and (mx not= cursorX or my not= cursorY) then
        cursorX := mx
        cursorY := my
        dirty := true
    end if
    held := buttons = 1
    if frames > 0 then
        frames -= 1
        cursorX := toX + round ((fromX - toX) * frames / 24)
        cursorY := toY + round ((fromY - toY) * frames / 24)
        dirty := true
    end if
    if dirty then
        refresh
        dirty := false
    end if
    if hasch then
        const key := ord (getchar)
        exit when key = 27 or key = ord ("q")
        if key = ord ("w") or key = ord ("W") then
            frames := 0
            writeWords (buttons = 1)
            held := true
        elsif key = 9 or key = 32 then
            browsing := not browsing
            pinned := false
            frames := 0
            dirty := true
        elsif key = 203 or key = 205 then
            if key = 203 then
                current := max (1, current - 1)
            else
                current := min (imageCount, current + 1)
            end if
            browsing := true
            frames := 0
            dirty := true
        elsif key >= 48 and key <= 57 then
            browsing := false
            pinned := true
            fromX := cursorX
            fromY := cursorY
            toX := cx + round (centreX (key - 48) * zoom)
            toY := cy + round (centreY (key - 48) * zoom)
            frames := 24
        end if
    else
        const remaining := 16 - (Time.Elapsed - started)
        if remaining > 0 then
            delay (remaining)
        end if
    end if
end loop
if not custom then
    close : demo
end if
Font.Free (titleFont)
Font.Free (bodyFont)
Font.Free (smallFont)
Font.Free (numberFont)
Window.Hide (defWinId)
