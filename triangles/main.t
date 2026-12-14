% puffin.jpg: Lisa Hupp / USFWS, public domain, cropped and resized.
% https://www.fws.gov/media/tufted-puffin-close-alaska-maritime-national-wildlife-refuge
View.Set ("graphics:1000;732,title:Triangles,nobuttonbar,cursor,offscreenonly")
const bodyFont := Font.New ("Arial:12")
const bold := Font.New ("Arial:12:bold")
const small := Font.New ("Arial:10")
const maxWidth := 954
const maxHeight := 636
include "art.ti"
include "project.ti"

var paused := false
var original := false
var dragging := false
var held := false
var snapshot := 0
var hover := 0
var message := ""
var expires := 0
var serial := 1
include "browser.ti"

var requested := "puffin.jpg"
if nargs >= 1 then
    requested := fetcharg (1)
end if
if not loadPhoto (requested) then
    if not choosePhoto ("Could not open the photograph.") then
        Window.Hide (defWinId)
        quit : 0
    end if
end if

const positions : array 1 .. 8 of int := init (294, 381, 506, 626, 709, 774, 844, 922)

procedure control (id : int, key, action : string)
    const x := positions (id)
    const offset := Font.Width (key, small) + 9
    Font.Draw (key, x, 32, small, quiet)
    Font.Draw (action, x + offset, 31, bodyFont, ink)
    if id = hover then
        Draw.Line (x + offset, 24, x + offset + Font.Width (action, bodyFont) - 1, 24, ink)
    end if
end control

procedure caption
    Draw.FillBox (0, 0, maxx, 72, paper)
    if message not= "" then
        Font.Draw (message, 23, 31, bodyFont, ink)
    elsif original then
        if path = "puffin.jpg" then
            Font.Draw ("Original", 23, 31, bold, ink)
            Font.Draw ("Lisa Hupp / USFWS", 105, 31, bodyFont, quiet)
        else
            Font.Draw (shortText (path, bold, 238), 23, 31, bold, ink)
        end if
    else
        var count := intstr (layers)
        if layers >= 1000 then
            count := count (1 .. * - 3) + "," + count (* - 2 .. *)
        end if
        if layers = 1 then
            Font.Draw ("1 triangle", 23, 31, bold, ink)
        else
            Font.Draw (count + " triangles", 23, 31, bold, ink)
        end if
        const rmse := sqrt (errorSum / (3 * samples))
        Font.Draw ("RMSE  " + frealstr (rmse, 0, 2), 172, 31, bodyFont, quiet)
    end if
    control (1, "O", "Open")
    if paused or original then
        control (2, "Space", "Resume")
    else
        control (2, "Space", "Pause")
    end if
    if original then
        control (3, "C", "Triangles")
    else
        control (3, "C", "Compare")
    end if
    control (4, "R", "Reset")
    control (5, "S", "PNG")
    control (6, "V", "SVG")
    control (7, "K", "Save")
    control (8, "L", "Load")
end caption

function actionAt (x, y : int) : int
    if y >= 14 and y <= 59 and x <= 990 then
        for decreasing i : 8 .. 1
            if x >= positions (i) - 9 then
                result i
            end if
        end for
    end if
    result 0
end actionAt

procedure saveImage (ext : string)
    var filename : string
    loop
        filename := "triangles-" + intstr (serial) + ext
        serial += 1
        exit when not File.Exists (filename)
    end loop
    if exportArt (filename) then
        message := "Saved " + filename
    else
        message := "Could not save " + filename
    end if
end saveImage

procedure showPhoto (split : int)
    if snapshot = 0 then
        snapshot := Pic.New (left, bottom, right, top)
    end if
    if split > left then
        View.ClipSet (left, bottom, min (right, split - 1), top)
        Pic.Draw (photo, left, bottom, picCopy)
        View.ClipOff
    end if
    if split <= right then
        View.ClipSet (max (left, split), bottom, right, top)
        Pic.Draw (snapshot, left, bottom, picCopy)
        View.ClipOff
        if split > left then
            Draw.Line (split, bottom, split, top, paper)
        end if
    end if
end showPhoto

procedure restore
    if snapshot not= 0 then
        Pic.Draw (snapshot, left, bottom, picCopy)
        Pic.Free (snapshot)
        snapshot := 0
    end if
end restore

var mx, my, buttons : int
var dirty := true
var previousX := -1
var misses := 0
loop
    const started := Time.Elapsed
    if not paused and not original and not dragging and errorSum > 0 then
        const batch := min (16, 1 + layers div 36)
        for attempt : 1 .. batch
            addLayer
            if bestGain > 0 then
                misses := 0
                dirty := true
            else
                misses += 1
                if misses >= 128 then
                    paused := true
                    dirty := true
                    exit
                end if
            end if
            exit when Time.Elapsed - started >= 18 or errorSum = 0
        end for
    end if
    if message not= "" and Time.Elapsed >= expires then
        message := ""
        dirty := true
    end if
    if dirty then
        caption
        View.Update
        dirty := false
    end if
    Mouse.Where (mx, my, buttons)
    const hit := actionAt (mx, my)
    if hover not= hit then
        hover := hit
        dirty := true
    end if
    var action := 0
    if buttons = 1 and not held then
        action := hover
        if mx >= left and mx <= right and my >= bottom and my <= top then
            dragging := true
            previousX := -1
        end if
    end if
    held := buttons = 1
    if hasch then
        const key := ord (getchar)
        exit when key = 27
        const shortcut := index ("o crsvkl", Str.Lower (chr (key)))
        if shortcut > 0 then
            action := shortcut
        end if
    end if
    if dragging and not held then
        dragging := false
        if original then
            showPhoto (right + 1)
        else
            restore
        end if
        dirty := true
    end if
    if action > 0 then
        dirty := true
        message := ""
        dragging := false
        restore
        case action of
            label 1 :
                const canvas := Pic.New (left, bottom, right, top)
                if choosePhoto ("") then
                    original := false
                    paused := false
                    misses := 0
                else
                    setPaper
                    Pic.Draw (canvas, left, bottom, picCopy)
                end if
                Pic.Free (canvas)
            label 2 :
                misses := 0
                if original then
                    original := false
                    paused := false
                else
                    paused := not paused
                end if
            label 3 :
                original := not original
            label 4 :
                original := false
                paused := false
                misses := 0
                restart
            label 5 :
                saveImage (".png")
            label 6 :
                saveImage (".svg")
            label 7 :
                if saveProject then
                    message := "Progress saved"
                else
                    message := "Could not save progress"
                end if
            label 8 :
                if resumeProject then
                    paused := true
                    original := false
                    misses := 0
                    message := "Progress loaded"
                else
                    message := "No valid save for this photo"
                end if
        end case
        if original then
            showPhoto (right + 1)
        end if
        expires := Time.Elapsed + 2400
    end if
    if dragging and mx not= previousX then
        showPhoto (mx)
        previousX := mx
        dirty := true
    end if
    const remaining := 16 - (Time.Elapsed - started)
    if remaining > 0 and not dirty then
        delay (remaining)
    end if
end loop
if snapshot not= 0 then
    Pic.Free (snapshot)
end if
Pic.Free (photo)
Font.Free (bodyFont)
Font.Free (bold)
Font.Free (small)
Font.Free (titleFont)
Window.Hide (defWinId)
