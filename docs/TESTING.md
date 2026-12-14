# Trying 0.2 with a camera

A short checklist for a K-1, KP or K-3 Mark III. Live View and Camera Info were checked in 0.1; the new tools in 0.2 are Hot Pixel Check and AF Fine-Tune Helper. Nothing here changes a camera setting except the ones you change yourself. The log is in `~/Library/Logs/PentaxUtility/` (Camera > Show Log Files).

Before you start: `swift run RunTests` should end with "All 62 tests passed".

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

## Hot Pixel Check

1. Put the cap on, turn off Long Exposure NR and High-ISO NR, set RAW+JPEG, and choose 30 s at ISO 1600 in the tool. Press Take Dark Frame.
2. Check the result shows the RAW file's name, the exposure, ISO and camera temperature, and a map. Note the count.
3. Check that the dark frame is not in the save folder or the viewer.
4. Take a second dark frame. Most pixels should show as "still there" and few as new.
5. Try Low, Medium and High sensitivity on a dropped dark frame and note the counts.
6. Drop an ordinary photo. It should warn that it's too bright and not add it to the history.
7. Optional: run Pixel Mapping in the camera's setup menu, then check again and note how many are gone.

## AF Fine-Tune Helper

1. Tripod, a flat target with fine detail at 2 to 5 m, lens wide open, AF-S, centre point.
2. Start a series with −8 −4 0 +4 +8 and 3 shots each. Set the camera to −8 and press Shoot.
3. Watch that live view turns off, the focus moves away and back, and three shots arrive. Note any problem banner about focus steps; if focus steps fail, turn off "Turn focus away first" and note the body.
4. Go through the values. Check the chart fills in and the shots stay out of the save folder.
5. Click a different detail on the latest shot. Every dot should move as the shots are measured again.
6. At the end, note the value it names, then press Refine Around and run the second series.
7. Compare the result with what you know of the lens, or with a live view check at 100%.

What to send back: which body, which step, what you saw, and the matching part of the log.
