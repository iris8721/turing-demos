include "digit.ti"
include "data.ti"
include "cnn.ti"
const checkpoint := "check-training-" + intstr (Time.Sec)
include "cnn_training.ti"

const csv := checkpoint + ".csv"
const rows := 1003
var f : int
assert not File.Exists (csv) and not File.Exists (checkpoint)
assert not File.Exists (slotPath (0)) and not File.Exists (slotPath (1))
open : f, csv, put
assert f > 0
for i : 1 .. rows
    put : f, i mod 10, ",", i div 256, ",", i mod 256, repeat (",0", 96) ..
    for j : 1 .. 7
        put : f, repeat (",0", 97), ",", i mod 256 ..
    end for
    if i < rows then
        put : f, ""
    end if
end for
close : f
prepareRows (csv)
assert trainingRows = 903 and validationRows = 100
resetRun
arrange (1)
var seen : array 1 .. rows of boolean
for i : 1 .. rows
    seen (i) := false
end for
for i : 1 .. rows
    const sample := order (i)
    assert not seen (sample)
    seen (sample) := true
    readImage (sample, image)
    assert image (1) * 256 + image (2) = sample and image (pixels) = sample mod 256
    assert labels (sample) = sample mod 10
end for
for i : 1 .. trainingRows
    seen (order (i)) := false
end for
arrange (2)
for i : 1 .. rows
    assert seen (order (i)) = (i > trainingRows)
end for

arrange (1)
startOptimizer (kernels, "restart")
trainBatch (kernels)
const seed := state.rng
var first, second := 0.0
scoreRow (trainingRows + 1, false, first)
scoreRow (trainingRows + 1, false, second)
assert state.rng = seed and first = second
publish (kernels, first)
saveState (kernels)
trainBatch (kernels)
var expected := kernels
const expectedLoss := state.trainLoss
publish (kernels, first + 1)
File.Rename (checkpoint, checkpoint + ".bak")
assert Error.Last = 0
var hash : Digest
var retained : Weights
readModel (savedModel (checkpoint), retained, hash)
assert sameDigest (hash, state.saved)
saveState (kernels)

% Damage a moment without changing the file length or header.
open : f, slotPath (activeSlot), read, write, seek, mod
assert f > 0
var damaged : nat1
const offset := headerBytes + parameters * 4
seek : f, offset
read : f, damaged
damaged := (damaged + 1) mod 256
seek : f, offset
write : f, damaged
close : f
selectState
assert matchesDataset and state.completed = batch and state.stepNo = 1
arrange (state.epoch)
startOptimizer (kernels, "resume")
for i : 1 .. parameters
    assert retained (i) = kernels (i)
end for
trainBatch (kernels)
assert state.trainLoss = expectedLoss
for i : 1 .. parameters
    assert kernels (i) = expected (i)
end for
releaseRows

open : f, csv, write, seek, mod
seek : f, 2
damaged := ord ("1")
write : f, damaged
close : f
prepareRows (csv)
assert not matchesDataset
releaseRows

const initialRate := state.rate
finishEpoch (2)
finishEpoch (1)
for i : 1 .. patienceLimit
    finishEpoch (1)
end for
assert state.patience = 0 and state.rate = initialRate / 2
File.Delete (csv)
File.Delete (slotPath (0))
File.Delete (slotPath (1))
File.Delete (checkpoint + ".bak")
put "Full CSV, held-out split, checkpoint recovery and exact Adam replay passed."
