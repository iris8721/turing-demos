include "wave.ti"

function streetAt (i : int) : boolean
    result tile (i) >= 1 and tile (i) <= 15
end streetAt

procedure checkTown
    var reached : array 0 .. cells - 1 of boolean
    var queue : array 1 .. cells of int
    var streets, houses, area := 0
    assert streetAt (centre) and streetAt (cell (2, 5)) and streetAt (cell (14, 6))
    assert streetAt (cell (8, 2)) and streetAt (cell (8, 9))
    for i : 0 .. cells - 1
        reached (i) := false
        if land (i) then
            area += 1
            assert options (i) = 1 and tile (i) >= 1 and tile (i) <= garden
            if streetAt (i) then
                streets += 1
                assert not (streetAt (i + 1) and streetAt (i + stride) and streetAt (i + stride + 1))
                for d : 1 .. 4
                    const opening := tile (i) div (2 ** (d - 1)) mod 2 = 1
                    assert opening = streetAt (i + delta (d))
                end for
            elsif tile (i) < garden then
                houses += 1
                assert streetAt (i + delta (tile (i) - 15))
            end if
        else
            assert tile (i) = 0 and options (i) = 0
        end if
    end for
    assert area = plots and settled = plots and houses > 0
    var head, tail := 1
    reached (centre) := true
    queue (1) := centre
    loop
        exit when head > tail
        const i := queue (head)
        head += 1
        for d : 1 .. 4
            const j := i + delta (d)
            if streetAt (j) and not reached (j) then
                tail += 1
                queue (tail) := j
                reached (j) := true
            end if
        end for
    end loop
    assert tail = streets
end checkTown

procedure exercise (s : int, replay : boolean)
    beginTown (s)
    loop
        exit when settled = plots
        const before := settled
        collapse (0)
        assert settled > before
    end loop
    checkTown
    if not replay then
        return
    end if
    var expected, decor, observed : array 0 .. cells - 1 of int
    for i : 0 .. cells - 1
        expected (i) := tile (i)
        observed (i) := 0
        if land (i) then
            decor (i) := style (i)
        end if
    end for
    beginTown (s)
    for turn : 0 .. cells - 1
        const i := (s + 79 * turn) mod cells
        assert land (i) = (expected (i) > 0)
        if land (i) then
            assert style (i) = decor (i)
        end if
        if options (i) > 1 then
            const before := settled
            collapse (i)
            assert settled > before and tile (i) = expected (i)
            if turn mod 3 = 0 and settled < plots then
                collapse (0)
            end if
            for j : 0 .. cells - 1
                if observed (j) not= 0 then
                    assert tile (j) = observed (j)
                end if
                observed (j) := tile (j)
            end for
        end if
    end for
    checkTown
    for i : 0 .. cells - 1
        assert tile (i) = expected (i)
    end for
end exercise

procedure checkCorners
    beginTown (411)
    for d : 1 .. 4
        resetWave
        const turn := d mod 4 + 1
        const a := centre + delta (d)
        const b := centre + delta (turn)
        const diagonal := a + delta (turn)
        const corner := 2 ** (d - 1) + 2 ** (turn - 1)
        assert allowed (centre, corner)
        forceRoad (diagonal)
        propagate
        assert not allowed (centre, corner) and not allowed (centre, 15)
        assert roads (a) > 0 and roads (b) > 0
        forceRoad (a)
        propagate
        assert roads (b) = 0 and allowed (b, garden)
        assert roads (centre) > 0 and roads (diagonal) > 0
    end for
end checkCorners

checkCorners
exercise (411, true)
exercise (999999, true)
for k : 0 .. 127
    exercise (1 + (k * 7919) mod 999999, k mod 4 = 0)
end for
put "City: 130 seeds, 34 mixed-order replays and four corner conflicts passed."
