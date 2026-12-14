include "physics.ti"
View.Set ("graphics:" + intstr (arenaWidth) + ";" + intstr (arenaHeight) +
    ",title:Soft bodies,nobuttonbar,cursor,offscreenonly")
Mouse.ButtonChoose ("multibutton")
include "coast.ti"
include "skins.ti"

const hint := Font.New ("Arial:11")
const keyFont := Font.New ("Arial:11:bold")
procedure legend (key, action : string, left : int)
    Font.Draw (key, left, 18, keyFont, ink)
    Font.Draw (action, left + Font.Width (key, keyFont) + 6, 18, hint, ink)
end legend
coast
legend ("Drag", "to pull", 204)
legend ("Right-drag", "to cut", 318)
legend ("G", "Flip gravity", 479)
legend ("R", "Reset", 619)
legend ("Esc", "Exit", 724)
const backdrop := Pic.New (0, 0, maxx, maxy)
Font.Free (hint)
Font.Free (keyFont)

procedure paint
    Pic.Draw (backdrop, 0, 0, picCopy)
    for i : 1 .. count
        x (i) := round (px (i))
        y (i) := round (py (i))
    end for
    for b : 1 .. balls
        if sealed (b) then
            shadow (b)
        end if
    end for
    blanket
    for b : 1 .. balls
        if sealed (b) then
            inflatable (b)
        else
            scraps (b)
        end if
    end for
    View.Update
end paint

resetScene
panels
paint
var mx, my, buttons : int
var lastX, lastY, lastButton := 0
var previous := Time.Elapsed
loop
    const started := Time.Elapsed
    Mouse.Where (mx, my, buttons)
    if hasch then
        const key := ord (getchar)
        exit when key = 27
        if key = ord ("r") or key = ord ("R") then
            resetScene
            previous := started
            lastButton := 0
        elsif key = ord ("g") or key = ord ("G") then
            gravity := -gravity
        end if
    end if
    if buttons not= 1 then
        held := 0
        grip := 0
    elsif lastButton not= 1 then
        grab (mx, my)
    end if
    if lastButton >= 100 and buttons not= 1 then
        cut (lastX, lastY, mx, my)
    elsif buttons >= 100 then
        cut (mx, my, mx, my)
    end if
    lastX := mx
    lastY := my
    lastButton := buttons
    advance (started - previous, mx, my)
    previous := started
    paint
    const remaining := 16 - (Time.Elapsed - started)
    if remaining > 0 then
        delay (remaining)
    end if
end loop
Pic.Free (backdrop)
Window.Hide (defWinId)
