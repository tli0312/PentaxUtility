# Trying 0.1 with a camera

A short checklist for the first round with a K-1, KP or K-3 Mark III. Nothing here changes a camera setting except the ones you change yourself. The log is in `~/Library/Logs/PentaxUtility/` (Camera > Show Log Files).

Before you start: `swift run RunTests` should end with "All 49 tests passed".

## Live View

1. Open Live View and press Start Live View. Note the frame rate shown in the header.
2. Switch the grid between None, Thirds and Fine.
3. Turn on Focus peaking and move the focus ring by hand. Red should gather on the edges in focus. Try the three sensitivities.
4. Point the camera at a bright window. The histogram should push to the right and "Bright clipped" should rise.
5. With the lens on AF, try ← → (small), ⌥← ⌥→ and ⇧← ⇧→. If near and far are swapped on a body, turn on Reverse and note which body.
6. Press A for autofocus without a photo.
7. Click a detail in the picture, then press F. The focus check should show that spot at 100%. Try 200%, then Esc.
8. Check that the focus check photo is not in the save folder and not in the viewer. Then press Space for a normal photo and check that it is.
9. Leave the tool and check that live view stops.
10. With the camera set to RAW+JPEG, repeat step 7. It should show the JPEG.

## Camera Info

1. Open Camera Info with the camera connected. Compare the battery level with the camera's own display, and the free space and free shots with the camera's display.
2. Try with one card and with two, and with an empty slot on the K-1 or K-3 Mark III.
3. Check the shutter count shown for the newest photo against another reader if you have one.
4. Drop a JPEG, a PEF and a DNG from each body on the window. Note any that show no shutter count.
5. Press Read Again and Run Camera Check, then send the camera check report back only if something looks wrong. Remove anything personal first.

What to send back: which body, which step, what you saw, and the matching part of the log.
