View.Set ("graphics:1000;740,title:Wave function collapse,nobuttonbar,cursor,offscreenonly")
include "wave.ti"
include "shore.ti"
include "streets.ti"
include "houses.ti"
include "rooms.ti"

const bar := dye (31, 65, 75)
const text := dye (226, 236, 216)
const keyColour := dye (242, 201, 132)
const labelFont := Font.New ("Segoe UI:11")
const keyFont := Font.New ("Segoe UI:11:bold")
const seedFont := Font.New ("Segoe UI:19:bold")
const seedLimit := 999999
var editing := false
var digits := ""
var terrain, selection, hover := 0
const tick := 65
var active := false
var dirty := true

procedure town (s : int)
    if terrain not= 0 and s = seed then
        replayTown
    else
        beginTown (s)
        if terrain not= 0 then
            Pic.Free (terrain)
        end if
        ocean
        terrain := Pic.New (0, 0, maxx, maxy)
    end if
    selection := 0
    active := true
    dirty := true
end town

procedure finish
    loop
        exit when settled = plots
        collapse (0)
    end loop
    active := false
    dirty := true
end finish

function building (i : int) : boolean
    result tile (i) >= 16 and tile (i) < garden
end building

function hit (x, y : int) : int
    if x < 50 or x >= 950 or y < 90 or y >= 724 then
        result 0
    end if
    const i := cell ((x + 10) div 60, (y - 30) div 60)
    const below := i - stride
    if building (below) and roofHit (x - px (below) * 2, y - py (below) * 2, style (below)) then
        result below
    end if
    if land (i) then
        result i
    end if
    result 0
end hit

procedure brackets (x, y, c : int)
    for side : 0 .. 1
        const u := x - 14 + 27 * side
        box (u, y - 13, 1, 5, c)
        box (u, y + 8, 1, 5, c)
        box (u - side * 4, y - 14, 5, 1, c)
        box (u - side * 4, y + 13, 5, 1, c)
    end for
end brackets

% Thin arms are possible streets, thick arms are required. Gold marks doors.
procedure possibilities (i, x, y : int)
    var c := moss
    if changed (i) and last > 0 then
        c := linen
    end if
    for d : 1 .. 4
        var n := 0
        for t : 1 .. 15
            if allowed (i, t) and link (t, d) then
                n += 1
            end if
        end for
        var u, v := 0
        if d = east or d = west then
            u := delta (d)
        else
            v := delta (d) div stride
        end if
        if n = options (i) then
            box (x - 2 + min (u * 13, 0), y - 2 + min (v * 13, 0),
                4 + abs (u * 13), 4 + abs (v * 13), paving)
        elsif n > 0 then
            box (x - 1 + min (u * 9, 0), y - 1 + min (v * 9, 0),
                2 + abs (u * 9), 2 + abs (v * 9), c)
        end if
        if allowed (i, 15 + d) then
            box (x + u * 6 - 2, y + v * 6 - 2, 4, 4, kerb)
            box (x + u * 6 - 1, y + v * 6 - 1, 2, 2, butter)
        end if
    end for
    if roads (i) = 0 then
        soft (x - 3, y - 3, 6, 6, c)
    end if
    if allowed (i, garden) then
        box (x - 1, y - 1, 2, 2, grassLight)
    end if
end possibilities

procedure map
    Pic.Draw (terrain, 0, 0, picCopy)
    for i : 0 .. cells - 1
        if building (i) then
            doorstep (px (i), py (i), tile (i) - 15)
        end if
    end for
    for decreasing i : cells - 1 .. 0
        if land (i) and i not= selection then
            const x := px (i)
            const y := py (i)
            const t := tile (i)
            if t = 0 then
                possibilities (i, x, y)
            elsif t = garden then
                orchard (x, y, style (i))
            elsif t <= 15 then
                street (i, x, y, t, style (i))
            else
                house (x, y, t - 15, style (i))
            end if
            if selection = 0 and settled < plots and last > 0 and changed (i) then
                if i = last then
                    brackets (x, y, butter)
                else
                    brackets (x, y, sail)
                end if
            end if
        end if
    end for
    if selection not= 0 then
        const x := px (selection) * 2
        const y := py (selection) * 2
        const section := Pic.New (x - 50, y - 35, x + 49, y + 34)
        const enlarged := Pic.Scale (section, 1000, 700)
        Pic.Draw (enlarged, 0, 40, picCopy)
        Pic.Free (section)
        Pic.Free (enlarged)
        room (selection)
    elsif building (hover) or options (hover) > 1 then
        brackets (px (hover), py (hover), linen)
    end if
end map

procedure hint (x : int, key, caption : string)
    Font.Draw (key, x, 15, keyFont, keyColour)
    Font.Draw (caption, x + Font.Width (key, keyFont) + 7, 15, labelFont, text)
end hint

procedure seedDialog
    Draw.FillBox (200, 278, 807, 457, deep)
    Draw.FillBox (192, 286, 807, 465, bar)
    Draw.Box (197, 291, 802, 460, roofLight)
    Font.Draw ("Town seed", 218, 414, seedFont, text)
    Font.Draw ("1 to 999999", 220, 383, labelFont, keyColour)
    Draw.FillBox (389, 380, 529, 439, deep)
    Font.Draw (digits, 403, 399, seedFont, linen)
    if length (digits) < 6 then
        const caret := 405 + Font.Width (digits, seedFont)
        Draw.FillBox (caret, 395, caret + 1, 422, keyColour)
    end if
    for d : 0 .. 9
        const x := 218 + d * 46
        Draw.FillBox (x, 313, x + 39, 355, roofMid)
        Font.Draw (intstr (d), x + 15, 328, keyFont, linen)
    end for
    Draw.FillBox (678, 313, 781, 355, roofMid)
    Font.Draw ("Backspace", 690, 328, keyFont, linen)
    if digits = "" then
        Draw.FillBox (547, 380, 652, 439, roofMid)
        Font.Draw ("Enter", 577, 405, keyFont, copper)
    else
        Draw.FillBox (547, 380, 652, 439, keyColour)
        Font.Draw ("Enter", 577, 405, keyFont, bar)
    end if
    Font.Draw ("Esc", 669, 405, keyFont, keyColour)
    Font.Draw ("cancel", 702, 405, labelFont, text)
end seedDialog

function seedKey (x, y : int) : int
    if y >= 313 and y <= 355 then
        if x >= 678 and x <= 781 then
            result 8
        elsif x >= 218 and x < 678 and (x - 218) mod 46 < 40 then
            result ord ("0") + (x - 218) div 46
        end if
    elsif y >= 380 and y <= 439 then
        if x >= 547 and x <= 652 then
            result 13
        elsif x >= 663 and x <= 781 then
            result 27
        end if
    end if
    result 0
end seedKey

procedure controls
    Draw.FillBox (0, 0, maxx, 41, bar)
    if editing then
        seedDialog
        Font.Draw ("Current town    " + intstr (seed), 29, 15, labelFont, text)
        return
    end if
    hint (326, "S", "Seed " + intstr (seed))
    if selection > 0 then
        Font.Draw (roomName (selection), 29, 15, keyFont, text)
        hint (578, "Left / Right", "browse")
        hint (770, "Click", "return")
    else
        if options (hover) > 1 then
            var doors := options (hover) - roads (hover)
            if allowed (hover, garden) then
                doors -= 1
            end if
            hint (29, intstr (roads (hover)), "streets")
            hint (132, intstr (doors), "doorways")
            if allowed (hover, garden) then
                hint (248, "1", "garden")
            end if
        else
            var caption := "Click a building to enter"
            if building (hover) then
                caption := roomName (hover) + "    Click to enter"
            elsif settled < plots then
                caption := intstr (settled) + " / " + intstr (plots) + " plots    Click a plot to collapse"
            end if
            Font.Draw (caption, 29, 15, labelFont, text)
        end if
        if settled = plots then
            hint (464, "Space", "rebuild")
        elsif active then
            hint (464, "Space", "pause")
        else
            hint (464, "Space", "resume")
        end if
        hint (594, "N", "step")
        if settled < plots then
            hint (674, "F", "finish")
        end if
        hint (757, "R", "new town")
    end if
    hint (910, "Esc", "exit")
end controls

Rand.Randomize
town (Rand.Int (1, seedLimit))
finish
var mx, my, buttons : int
var held := false
var nextTick := 0
loop
    if dirty then
        map
        controls
        View.Update
        dirty := false
    end if
    const started := Time.Elapsed
    Mouse.Where (mx, my, buttons)
    const under := hit (mx, my)
    if hover not= under then
        hover := under
        if selection = 0 and not editing then
            dirty := true
        end if
    end if
    var key := 0
    if hasch then
        key := ord (getchar)
        if key >= 65 and key <= 90 then
            key += 32
        end if
    end if
    const click := buttons = 1 and not held and mx >= 0 and mx <= maxx and my >= 0 and my <= maxy
    held := buttons = 1
    if click and editing then
        key := seedKey (mx, my)
    elsif click and my <= 41 then
        if mx >= 900 and mx < 978 then
            key := 27
        elsif mx >= 315 and mx < 450 then
            key := ord ("s")
        elsif selection > 0 then
            if mx >= 566 and mx < 618 then
                key := 203
            elsif mx >= 618 and mx < 728 then
                key := 205
            elsif mx >= 758 and mx < 875 then
                key := 32
            end if
        elsif mx >= 748 and mx < 871 then
            key := ord ("r")
        elsif mx >= 662 and mx < 748 and settled < plots then
            key := ord ("f")
        elsif mx >= 585 and mx < 662 then
            key := ord ("n")
        elsif mx >= 452 and mx < 585 then
            key := 32
        end if
    end if
    const digit := key >= ord ("0") and key <= ord ("9")
    if editing then
        if key = 27 then
            editing := false
            nextTick := started + tick
        elsif (key = 13 or key = 10) and digits not= "" then
            editing := false
            town (strint (digits))
            finish
        elsif key = 8 and length (digits) > 0 then
            digits := digits (1 .. * - 1)
        elsif digit and length (digits) < 6 and (digits not= "" or key > ord ("0")) then
            digits += chr (key)
        end if
        if key not= 0 then
            dirty := true
        end if
    elsif key = 27 then
        exit
    elsif key = ord ("s") or digit then
        editing := true
        digits := ""
        if digit and key > ord ("0") then
            digits := chr (key)
        end if
        dirty := true
    elsif key = ord ("r") then
        town (Rand.Int (1, seedLimit))
        nextTick := started + tick
    elsif selection > 0 then
        if key = 203 or key = 205 then
            var shift := 1
            if key = 203 then
                shift := -1
            end if
            loop
                selection := (selection + shift + cells) mod cells
                exit when building (selection)
            end loop
            dirty := true
        elsif (click and my > 41) or key = 32 then
            selection := 0
            dirty := true
        end if
    elsif key = 32 then
        if settled = plots then
            town (seed)
        else
            active := not active
        end if
        nextTick := started + tick
        dirty := true
    elsif key = ord ("n") then
        if settled = plots then
            town (seed)
        end if
        active := false
        collapse (0)
        dirty := true
    elsif key = ord ("f") then
        finish
    elsif click and building (hover) then
        active := false
        selection := hover
        dirty := true
    elsif click and options (hover) > 1 then
        collapse (hover)
        nextTick := started + tick
        dirty := true
    elsif active and started >= nextTick then
        collapse (0)
        nextTick := started + tick
        dirty := true
    end if
    if settled = plots then
        active := false
    end if
    if not dirty then
        delay (10)
    end if
end loop
Pic.Free (terrain)
Font.Free (seedFont)
Font.Free (keyFont)
Font.Free (labelFont)
Window.Hide (defWinId)
