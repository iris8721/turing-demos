include "flow.ti"
const bottom := 64
View.Set ("graphics:" + intstr (width) + ";" + intstr (height + bottom) +
    ",title:Fluid,nobuttonbar,cursor,offscreenonly")
Mouse.ButtonChoose ("multibutton")
include "ink.ti"

const bar := RGB.AddColour (0.075, 0.086, 0.105)
const muted := RGB.AddColour (0.65, 0.68, 0.72)
const active := RGB.AddColour (0.98, 0.98, 0.98)
const face := Font.New ("Arial:13")
const hoverTone := RGB.AddColour (0.125, 0.14, 0.165)
const pressTone := RGB.AddColour (0.21, 0.235, 0.27)
var hover, pressed := -1
var tool, pen := 0
var paused := false
var movingInk := false
var opening := true
var elapsed := 0.0
var repaint := true
const cycleButton := 7 + pigments
var refreshBar := true
var edge : array 0 .. pigments, 0 .. 16 of int
for j : 0 .. pigments
    var redPart, greenPart, bluePart : real
    var tone := active
    if j < pigments then
        const h := swatchHue (j)
        tone := RGB.AddColour (0.2 + 0.8 * channel (h), 0.2 + 0.8 * channel (h - 1 / 3),
            0.2 + 0.8 * channel (h + 1 / 3))
    end if
    RGB.GetColour (tone, redPart, greenPart, bluePart)
    for i : 0 .. 16
        const t := i / 16
        edge (j, i) := RGB.AddColour (0.075 + t * (redPart - 0.075),
            0.086 + t * (greenPart - 0.086), 0.105 + t * (bluePart - 0.105))
    end for
end for

function centre (id : int) : int
    if id = cycleButton then
        result 652
    elsif id >= 7 then
        result 39 + (id - 7) * 44
    elsif id >= 4 then
        result maxx - 74 - (6 - id) * 116
    end if
    result 256 + id * 96
end centre

function halfWidth (id : int) : int
    if id = cycleButton then
        result 58
    elsif id >= 7 then
        result 22
    elsif id >= 4 then
        result 58
    end if
    result 48
end halfWidth

function actionAt (x, y : int) : int
    if y >= 0 and y < bottom then
        for id : 0 .. cycleButton
            const dx := x - centre (id)
            const half := halfWidth (id)
            if dx >= -half and dx < half then
                result id
            end if
        end for
    end if
    result -1
end actionAt

procedure toolbar
    Draw.FillBox (0, 0, maxx, bottom - 1, bar)
    for j : 0 .. pigments - 1
        const x := centre (7 + j)
        var size := 10.5
        if hover = 7 + j then
            size := 12.5
        end if
        for dy : -17 .. 17
            for dx : -17 .. 17
                const r := sqrt (dx * dx + dy * dy)
                if r <= size then
                    Draw.Dot (x + dx, 32 + dy, edge (j, min (16, round (16 * (size - r)))))
                elsif tool = 0 and not cycling and pen = j and abs (r - 15.5) <= 1.3 then
                    Draw.Dot (x + dx, 32 + dy, edge (pigments, min (16, round (16 * (1.3 - abs (r - 15.5))))))
                end if
            end for
        end for
    end for
    for i : 0 .. 7
        var j := i
        var text : string
        case i of
            label 0 : text := "Ink"
            label 1 : text := "Swirl"
            label 2 : text := "Wall"
            label 3 : text := "Erase"
            label 4 : text := "Clear"
            label 5 : text := "Reset"
            label 6 :
                text := "Pause"
                if paused then
                    text := "Resume"
                end if
            label 7 :
                j := cycleButton
                text := "Cycle"
        end case
        const x := centre (j)
        var tone := muted
        if hover = j then
            const width := halfWidth (j) - 5
            var fill := hoverTone
            if pressed = j then
                fill := pressTone
            end if
            Draw.FillBox (x - width, 9, x + width, bottom - 10, fill)
            tone := active
        end if
        if tool = j or (j = 6 and paused) or (j = cycleButton and cycling) then
            tone := active
            Draw.FillBox (x - 13, 9, x + 13, 10, active)
        end if
        Font.Draw (text, x - Font.Width (text, face) div 2, 26, face, tone)
    end for
end toolbar

procedure render
    if repaint then
        drawInk (bottom)
        repaint := false
    end if
    if refreshBar then
        toolbar
        refreshBar := false
    end if
    View.Update
end render

procedure reset (full : boolean)
    emptyTank
    movingInk := full
    opening := full
    elapsed := 0
    repaint := true
    if full then
        seed
    end if
    tool := 0
end reset

procedure choose (action : int)
    if action = cycleButton then
        cycling := not cycling
        tool := 0
    elsif action >= 7 then
        cycling := false
        pen := action - 7
        tool := 0
    elsif action <= 3 then
        tool := action
    elsif action = 4 or action = 5 then
        reset (action = 5)
    else
        paused := not paused
    end if
end choose

function screenX (x : int) : real
    result (x + 0.5) / width
end screenX

function screenY (y : int) : real
    result (maxy - y + 0.5) / height
end screenY

procedure problem (title, hint : string)
    const heading := Font.New ("Arial:19:bold")
    const x := (maxx - max (Font.Width (title, heading), Font.Width (hint, face))) div 2
    const y := maxy div 2
    Draw.FillBox (0, 0, maxx, maxy, bar)
    Font.Draw (title, x, y + 34, heading, active)
    Font.Draw (hint, x, y - 4, face, muted)
    Font.Draw ("Esc   Close", x, y - 62, face, active)
    View.Update
    Font.Free (heading)
    loop
        if hasch then
            exit when ord (getchar) = 27
        end if
        delay (25)
    end loop
end problem

var opened := false
var ready := false
procedure start
    handler (reason)
        const unavailable := Error.Last = eNotSupported
        if reason not= excpSystemError then
            quit >
        end if
        if unavailable then
            problem ("GPU support is unavailable", "Use desktop turing-rs with a DirectX 12, Vulkan or Metal graphics driver.")
        elsif not opened then
            problem ("Could not load fluid.wgsl", "Restore the shader from the same release as Fluid.")
        else
            GPU.Close
            problem ("Could not start the simulation", "Check fluid.wgsl and your graphics driver, then restart Fluid.")
        end if
    end handler
    if not File.Exists ("fluid.wgsl") then
        problem ("Missing fluid.wgsl", "Extract the entire Fluid folder so the shader is beside the program.")
        return
    end if
    GPU.Open ("fluid.wgsl")
    opened := true
    allocateTank
    allocateLight
    reset (true)
    render
    ready := true
end start

start
if not ready then
    Font.Free (face)
    Window.Hide (defWinId)
    quit : 0
end if
var lastX, lastY, mx, my, button : int
var held := false
var brushMode := -1
var deadline : real := Time.Elapsed
loop
    const started := Time.Elapsed
    var stepOnce := false
    Mouse.Where (mx, my, button)
    const action := actionAt (mx, my)
    if action not= hover then
        hover := action
        refreshBar := true
    end if
    if hasch then
        var key := ord (getchar)
        if key >= 65 and key <= 90 then
            key += 32
        end if
        exit when key = 27
        if key >= 49 and key <= 52 then
            choose (7 + key - 49)
        elsif key = ord ("a") then
            choose (cycleButton)
        elsif key = ord ("i") then
            choose (0)
        elsif key = ord ("s") then
            choose (1)
        elsif key = ord ("w") then
            choose (2)
        elsif key = ord ("e") then
            choose (3)
        elsif key = ord ("c") then
            choose (4)
        elsif key = ord ("r") then
            choose (5)
        elsif key = 32 then
            choose (6)
        elsif key = ord (".") or key = 205 then
            stepOnce := true
        end if
        refreshBar := true
    end if
    const inTank := my >= bottom and my <= maxy and mx >= 0 and mx <= maxx
    if button not= 0 and not held then
        if inTank then
            opening := false
            lastX := mx
            lastY := my
            brushMode := tool
            if button not= 1 then
                brushMode := 1
            end if
        elsif button = 1 and hover >= 0 then
            pressed := hover
            choose (pressed)
            refreshBar := true
        end if
    end if
    if brushMode >= 0 and (button not= 0 or inTank) then
        mx := min (maxx, max (0, mx))
        my := min (maxy, max (bottom, my))
        if not held or mx not= lastX or my not= lastY or (button not= 0 and not paused and brushMode = 1) then
            stroke (brushMode, pen, screenX (lastX), screenY (lastY), screenX (mx), screenY (my), not held)
            elapsed := 0
            if brushMode = 0 then
                movingInk := true
            end if
            repaint := true
            lastX := mx
            lastY := my
        end if
    end if
    if button = 0 then
        brushMode := -1
        if pressed >= 0 then
            pressed := -1
            refreshBar := true
        end if
    end if
    held := button not= 0
    if movingInk and (not paused or stepOnce) then
        elapsed += dt
        if opening and elapsed >= 1.1 then
            const x := 0.17 + Rand.Real * 0.66
            const y := 0.2 + Rand.Real * 0.6
            const direction := 360 * Rand.Real
            const colourHue := Rand.Real
            burst (x, y, direction, 345, 110, colourHue)
            burst (1 - x, 1 - y, direction + 180, 320, -110, colourHue + 0.38)
            elapsed := 0
        end if
        advanceFlow (dt)
        repaint := true
        if elapsed > 16 then
            movingInk := false
        end if
    end if
    if repaint or refreshBar then
        render
    end if
    deadline := max (started, deadline + dt * 1000)
    const waitTime := round (deadline) - Time.Elapsed
    if waitTime > 0 then
        delay (waitTime)
    end if
end loop
GPU.Close
Font.Free (face)
Window.Hide (defWinId)
