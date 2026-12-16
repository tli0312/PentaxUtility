# PentaxUtility

Native Apple silicon tools for Pentax cameras on macOS. No Java, no Rosetta and no driver: it talks to the camera over USB through macOS's own Image Capture framework (ImageCaptureCore).

Version 0.9.12 (development) · macOS 14 Sonoma or later · arm64 · unsigned by default · GPLv3

PentaxUtility grew out of PentaxTether and Tether Viewer, and puts both in one app. The main window has a sidebar of tools. The first ten tools are built: Tether, Live View, Camera Info, Hot Pixel Check, Star Focus Meter, AF Fine-Tune Helper, Film Scanning, Focus Stacking, Lens Test and Pixel Shift, and the viewer is a window of the app. Sensor Dust Check came in 0.8 and Camera Health Log in 0.9.

## Status: 0.9.12, every tool tried with a camera

0.0.1 moved the PentaxTether 0.1.2 code into the new app. 0.1 added Live View and Camera Info, which were checked with a camera. 0.2 added Hot Pixel Check and AF Fine-Tune Helper, which were checked with a camera. 0.3 added Film Scanning, which was tried with film. 0.4 added Focus Stacking and Lens Test. 0.5 added Pixel Shift, which merges the camera's four frames itself. 0.6 added Star Focus Meter, the last of the first ten tools. 0.7 added setting the camera's clock from the Mac, in Camera Info, which was checked on a KP. 0.8 adds Sensor Dust Check, 0.8.1 fixes focus not moving in Focus Stacking, Star Focus Meter's sweep and the AF Fine-Tune Helper, 0.8.2 makes Focus Stacking's range buttons move exactly as far as the series does, 0.8.3 has Focus Stacking check in live view whether each move holds through the shot, and 0.8.4 splits larger gaps into even moves the KP accepts; Focus Stacking then worked on a KP, with 12 steps between shots a good fit. 0.9 adds Camera Health Log, and 0.9.1 fixes a test shot getting stuck in AF Fine-Tune Helper when the camera starts sending the file over. 0.9.2 fixes Lens Test leaving most apertures blank when the camera is in M: the shutter speed now follows each aperture, darker shots are still measured and named as underexposed, Pixel Shift files are recognised, and each measurement is logged. Lens Test 0.9.2 then worked on a K-1. 0.9.3 tries not to wait for macOS to read a full memory card before connecting, and 0.9.4 fixes Camera Info listing cards that aren't there and an impossible count of photos left. 0.9.5 measures RAW files in linear light in Lens Test and Sensor Dust Check, so their results aren't directly comparable with earlier builds, and ships the licence texts with the app. 0.9.6 keeps a separate history for each camera body, so two bodies of the same model no longer share one. 0.9.7 measures Sensor Dust Check's spot depths in linear light too, so a depth is the share of light a spot blocks, and 0.9.8 sets new grade limits for those depths from a K-1 check. 0.9.9 fixes Lens Test finding no clean edge in the sharpest places at the sharpest apertures: a little noise or paper texture on one row of a very sharp edge used to throw out the whole edge. It also notes a shot taken above ISO 400. 0.9.10 fixes Star Focus Meter's Find Best Focus losing shots with RAW+JPEG: it moved on after the JPEG while the RAW was still coming, so readings landed on the wrong focus positions and the camera ignored every other shot. 0.9.11 gives Lens Test and Focus Stacking the same fix, so each of their shots also waits for both files with RAW+JPEG, a shot that brings no photo is taken once more, and a second miss stops the series and says so. 0.9.12 has Star Focus Meter say plainly when the smallest stars were at an end of the sweep, or next to one, and offer Sweep Again Here to centre a new range on that spot; focus no longer goes back and forth when the best is where the sweep ended. Pixel Shift merging worked with a KP file, and Sensor Dust Check and Camera Health Log worked on a K-1. 0.9.12 was then tried on a K-1 with a 35mm f/2, in RAW+JPEG: Star Focus Meter worked indoors on a pinhole light and outdoors on real stars, including Find Best Focus and the warning when the smallest stars are at an end of the sweep; Lens Test measured 8 apertures from f/2 to f/22, with a value in the centre at every one; Focus Stacking shot a 6-shot stack moving farther and an 11-shot stack moving nearer; and AF Fine-Tune Helper ran −8 to +8 with three shots each and found the sharpest at −4. Every shot came back with both files. Every tool has now been tried with a camera, and the last checks in [docs/TESTING.md](docs/TESTING.md) are done too: unplugging the camera during Live View and during a download, Sensor Dust Check's grade limits, and Pixel Shift memory with a K-1 file. Version 1.0, the first official release, is next.

| Tool | Status |
| --- | --- |
| Tether | Works, as in PentaxTether 0.1.2 |
| Viewer (Window > Open Viewer, ⇧⌘T) | Works, as Tether Viewer did, inside the app |
| Live View | Works (0.1) |
| Camera Info | Works (0.1); the camera clock from 0.7 works on a KP |
| Hot Pixel Check | Works (0.2); 0.3 adds a split by brightness |
| Sensor Dust Check | Works on a K-1 (0.8) |
| Camera Health Log | Works on a K-1 (0.9) |
| AF Fine-Tune Helper | Works (0.2); on a K-1 in RAW+JPEG (0.9.12) |
| Film Scanning | Works (0.3) |
| Focus Stacking | Works on a KP (0.8.4) and on a K-1 in RAW+JPEG (0.9.12); merging is left to Helicon Focus, Zerene Stacker or similar |
| Lens Test | Works on a K-1 (0.9.2); in RAW+JPEG, with the centre measured at every aperture (0.9.12) |
| Pixel Shift | Works with a KP file (0.9.1) |
| Star Focus Meter | Works on a K-1 (0.9.12), indoors and under the night sky |

Cameras: camera control is aimed at the K-1, K-1 Mark II, KP and K-3 Mark III, and has been tried on a K-1 and a KP. Older bodies will get the tools that work on files.

Each tool below starts with a screenshot of it connected to a K-1, so you can see what it does without running the app.

## Tether

![Tether on a K-1: Take Photo, the interval timer, the exposure settings and the photos saved this session](docs/screenshots/tether.png)

The tether window from PentaxTether. **Take Photo** (with autofocus first if you like) shoots and downloads the photo to the save folder, the interval timer takes a set number of photos a set time apart, and aperture, shutter, ISO and exposure compensation can be changed from the Mac (those the camera's mode dial sets are greyed out). Each photo saved in the session is listed with its size and download time, and **Open Viewer** shows the photos as they arrive. The save folder's path is blurred in the screenshot.

## Live View

![Live View on a K-1 with the fine grid, the histogram and the focus check box](docs/screenshots/live-view.png)

The camera's live view on the Mac, with a grid (thirds or fine), a histogram, focus peaking (red on the sharpest edges, three sensitivities) and the focus buttons. Live view stops when you leave the tool, because it keeps the mirror up.

Over USB the K-1 and KP send small 720 × 480 frames with no magnified view, so for critical focus use the **focus check shot**: click the picture to put the yellow box where you want to check, then press **Focus Check** (F). It takes a full-resolution photo without autofocus and shows the area under the box at 100% (or 200%). That photo isn't saved to your folder. It goes to a cache folder that is emptied on the next focus check and when the app quits, and it stays on the memory card.

| Key | Action |
| --- | --- |
| ← → | Focus nearer, farther (small step) |
| ⌥← ⌥→ | Medium step |
| ⇧← ⇧→ | Large step |
| A | Autofocus without a photo |
| F | Focus check shot |
| Space | Take a photo to the save folder |
| Esc | Back to live view from the focus check |

The histogram comes from the live view frame, which the camera has already processed, so it is a guide to the JPEG rather than the RAW file.

## Camera Info

![Camera Info on a K-1: model, firmware, battery, both memory cards, the camera clock and the current settings](docs/screenshots/camera-info.png)

From the camera: model, firmware, whether Pentax control mode is on, battery level and the memory cards (free space and about how many more photos). The camera's own count of photos left is shown only when it makes sense for the free space; otherwise the app estimates it from a typical RAW file for that body and says so. Extra entries some bodies list that aren't real cards (a K-1 lists four for its two slots) are left out. The serial number is never shown or logged. Run Camera Check saves the full read-only report as before.

Clock: the camera's date and time beside the Mac's, and how far apart they are. **Set to Mac Time** sets the camera to the Mac's local time, to the second, and reads it back; **Set it each time a camera connects** does that on every connection, so each body you plug in is put right. The camera's own time zone, daylight saving and World Time settings are left alone. It uses the standard PTP DateTime property; a body that doesn't offer it over USB says so.

From a photo: the shutter count and camera temperature that Pentax bodies write into each photo. It reads the newest photo in the save folder, or any Pentax JPEG, PEF or DNG you drop on the window or choose. The shutter count counts mechanical shutter releases only, not live view or video, and a service can reset it.

## Hot Pixel Check

![Hot Pixel Check with the dark frame steps and a saved check in the history](docs/screenshots/hot-pixel-check.png)

Finds the pixels that stay bright in a dark frame, a photo taken with the lens cap on. With the camera in Pentax control mode, set the shutter speed and ISO in the tool and press **Take Dark Frame** (⌘↩). The tool takes the shot without autofocus and keeps it out of your save folder. You can also drop or choose a dark frame you took yourself.

For a fair count, turn off Long Exposure NR and High-ISO NR in the camera and shoot RAW. With RAW+JPEG the RAW file is measured. RAW files are rendered with noise reduction and sharpening off, so single hot pixels aren't smoothed away; the count is what a RAW converter shows, which may differ a little from the sensor itself.

The result shows the count, a map of the frame and the brightest pixels. Each check is saved on this Mac (`~/Library/Application Support/PentaxUtility/HotPixels/`, without the serial number) and compared with the previous check of the same body, so you can see which pixels are new, still there or gone, for example after running Pixel Mapping in the camera. A photo that is too bright to be a dark frame is measured but not saved.

The result also splits the count by brightness. The very bright ones (200 and up) are the dots you'd see in a long exposure; faint ones usually stay hidden in the noise. A check is most useful as a record: compare one taken now with one after a Pixel Mapping, after a season of long exposures, or on a used body you're thinking of buying. Heat raises the count, so compare checks taken at a similar camera temperature.

## Sensor Dust Check

![Sensor Dust Check with the test shot steps and a saved check in the history](docs/screenshots/sensor-dust-check.png)

Maps the dust on the sensor from a photo of a plain bright sky or a plain wall, taken at f/16 to f/22 with the subject blurred. Dust sits a little in front of the sensor, so it casts a soft shadow that is sharpest and darkest at small apertures. With the camera in Pentax control mode, set the aperture, exposure compensation and ISO in the tool and press **Take Test Shot** (⌘↩). The shot is taken without autofocus and kept out of your save folder. You can also drop or choose a photo you took yourself.

How to take it: switch the lens to manual focus and turn it so the subject is a blur (closest distance for a sky, infinity for a nearby wall), fill the frame, hold the camera level, and add about +1 EV so the frame is bright but not white. A lens at 50 mm or longer shows dust most clearly. Shoot RAW or RAW+JPEG; with RAW+JPEG the RAW file is measured.

The tool takes out the lens's falloff and any gradient in the sky, then looks for small patches darker than the area around them. Each spot gets a depth (the share of light it blocks) and a grade: dark (25 % and more, shows in sky even at middle apertures), noticeable (15 to 25 %, shows from about f/11) or faint (under 15 %, shows only in smooth sky at small apertures). The depths are for a test shot at f/16 to f/22, where dust shows most. The result gives a rule-of-thumb verdict (looks clean, a few spots, or worth cleaning), a map with a ring round each spot over a raised-contrast copy of the photo, and the darkest spots by place in the frame. The lens turns the picture upside down, so the map can be flipped to show the sensor as seen looking into the camera, which is where you'd aim a blower.

Each check is saved on this Mac (`~/Library/Application Support/PentaxUtility/DustChecks/`, without the serial number) and compared with the previous check of the same body, so you can see which spots are new, still there or gone, for example after a day of lens changes or after cleaning. A photo that is too dark, nearly white, or not plain enough (detail, clouds or shadows) is measured and shown with a note, but not saved. Checks at different apertures show different faint spots, so compare checks taken at the same aperture.

RAW files are rendered in linear light: Apple's tone curve, local tone mapping and lens corrections are off, as well as sharpening and noise reduction. From 0.9.7 the pixels are also turned back from sRGB values into light before measuring, so a spot's depth is the share of light it blocks; before that, a spot that blocks 10 % of the light near white read only about 4 to 5 % darker. The grade limits were set in 0.9.8 from a K-1 check at f/22 whose spots, 7 to 16 %, didn't show at f/8 or in everyday photos. Grades are worked out each time a check is shown, so checks from before 0.9.7 now grade lighter than they should. A new check is only compared with earlier checks measured the same way, and older checks are marked "before 0.9.5" or "before 0.9.7" in the history.

## Camera Health Log

![Camera Health Log for a K-1: shutter count, temperature, firmware, battery, hot pixels, dust and the history](docs/screenshots/camera-health-log.png)

A running history of each camera body, built as you use the app, with nothing extra to shoot:

- **Firmware**, noted when the camera connects.
- **Battery level**, when Camera Info is read, or when you press **Read Camera Now** in the tool. It is the level the camera reports over USB (PTP BatteryLevel), shown as a percentage of the scale the camera states; the row's detail keeps the camera's own number and scale.
- **Shutter count and temperature**, from the first photo saved in each session (the Pentax maker notes), or from photos you drop or choose.
- **Hot pixels and dust**, from the checks saved in Hot Pixel Check and Sensor Dust Check, which now also keep the shutter count and temperature of their photo.

**Battery health** (wear or charge cycles) is shown and exported as "Not reported over USB": the camera doesn't send it, so it isn't guessed. The battery menu on the camera or the charger is the place to check it.

The tool shows the newest of each reading with when and where it came from, the shots since the first count in the history, the warmest temperature so far, and the hot pixel and dust counts against the check before. **Export CSV…** saves one camera's history (**Export All Cameras…** saves every camera's), oldest first, one row per reading, with the date, camera, source, shutter count, temperature, firmware, battery level, battery health, hot pixels, dust spots, dark dust spots and a short detail.

A connection or photo is noted only when a reading changed or six hours have passed, so the history doesn't fill with repeats. It is kept on this Mac (`~/Library/Application Support/PentaxUtility/HealthLog/`), one history per camera body.

### Telling bodies of one model apart

From 0.9.6, Camera Health Log, Hot Pixel Check and Sensor Dust Check keep a history for each body, so two K-1s or two KPs each get their own. The serial number is never saved. The camera's serial (over USB, or from the photo's EXIF or Pentax maker notes) goes through a keyed hash (HMAC-SHA256) with a random key made the first time on this Mac and kept in `~/Library/Application Support/PentaxUtility/BodySalt`, readable only by you. What is saved is the first 12 hex digits of the result, the body ID. It can't be turned back into the serial, and the same camera gets a different ID on another Mac. Deleting `BodySalt` gives every camera a new ID, so their histories start again under the new one.

- **Names:** Camera Health Log shows each body's ID, and **Name This Camera…** gives it a name, like Main K-1, that shows in all three tools. Until then, two bodies of one model show as PENTAX K-1 (1) and (2), in the order they were first seen.
- **Older history:** checks and readings from before 0.9.6 have no body ID. They go with the first body of that model the app sees, so with one body nothing changes. When you have two, Camera Health Log asks which body that older history belongs to, and you can change it at any time. Nothing is rewritten.
- **USB and photos:** if a camera spells its serial differently over USB and in its photos, the first photo after it connects links the two, and the log says so.
- The list of bodies and their names is in `~/Library/Application Support/PentaxUtility/Bodies.json`. A photo without a serial, or a camera that gives none over USB, is noted by model and goes with the older history.

## AF Fine-Tune Helper

![AF Fine-Tune Helper after a K-1 series of -8 to +8 with three shots each: sharpest at -4, with Refine Around -4 and the sharpness chart](docs/screenshots/af-fine-tune-helper.png)

Finds the AF Fine Adjustment value that gives the sharpest focus with a lens. The camera doesn't let a computer change that value, so you set it on the camera and the tool does the rest.

1. Put the camera on a tripod in front of a flat, detailed target at your usual distance, with the lens wide open and AF-S on the centre point.
2. Choose a series (−8 to +8 in steps of 4 to start) and the shots per value, then press **Start Series**.
3. For each value the tool asks for, set AF Fine Adjustment on the camera and press **Shoot** (⌘↩). The tool turns live view off (fine adjustment applies to the viewfinder's autofocus), turns the focus a few steps away, then autofocuses and shoots, once per shot.
4. Each shot is measured in a small square at the centre of the frame; click the latest shot to move the square. The chart shows every shot and each value's average.
5. When the series ends, the tool names the sharpest value and where between values the curve peaks. **Refine Around** runs a second series one step apart.

The test shots stay out of your save folder. Remember whether the camera applies the value to all lenses or only this one.

## Film Scanning

![Film Scanning set for colour negatives, with the film base, adjust and saving settings](docs/screenshots/film-scanning.png)

Turns film negatives shot with the camera into positives. Put the negative on an even light (a light pad, or a phone or tablet at full white in a dark room) in a holder that keeps it flat, and use a macro lens.

- **Live:** with the camera in Pentax control mode, Start Live View shows the negative as a positive, balanced frame by frame, for framing and focus. It comes from the camera's small processed JPEG, so its colour is only a guide.
- **Shoot** (⌘↩) takes the frame into your save folder as usual. With **Convert each new shot** on, the tool converts it straight away and shows the positive. With RAW+JPEG it waits a moment for the RAW file and converts that.
- **Film base:** the clear orange film between frames sets where black is. The tool finds it in each frame when some clear film edge shows and no bare light does. If the sprocket holes or bare light are in the frame, press **Pick Base…** and click the film edge once per roll.
- **Same colour for the whole roll:** each frame is balanced on its own until you turn this on with a well balanced frame showing; then every frame uses that frame's colour.
- **Adjust:** brightness, contrast, warmth and tint change the preview at once. **Convert Again** saves the shot with them.
- **Black and white** film uses one channel mix and ignores warmth and tint.
- **Convert Folder…** converts every scan in a folder with the current settings, the RAW file where there is one.
- Rotate and flip turn the picture and convert the last shot again.

Positives are saved as 16-bit TIFF files (LZW, sRGB) in a **Positives** folder beside each scan, named like `IMGP1234-positive.tif`. A K-1 frame is about 200 MB. Converting a frame again replaces its TIFF. RAW files are read with macOS's own RAW engine with the tone curve off, so the conversion works on the light that came through the film.

The conversion is a straightforward one (film base, a density curve per channel, a stretch from the darkest to the brightest part of each channel), meant to give a good starting point for editing. Negative Lab Pro, RawTherapee's film negative tool or darktable's negadoctor go further if a roll needs it.

## Focus Stacking

![Focus Stacking in live view, with the range, the steps between shots and the gap buttons](docs/screenshots/focus-stacking.png)

Shoots a focus stack: a series of shots with the focus moved a set number of steps between them, for merging in a stacking app. It needs the camera in Pentax control mode, an autofocus lens set to AF, and a tripod.

- **Find the range:** in live view, focus on the nearest part of the subject and press **Mark Start**. Move to the farthest part with the gap buttons (← and →, or ⇧ for five gaps) and press **Mark End**. Each press moves one gap between shots, sent as the same focus command the series sends, so one press shows in live view how far apart two shots will be; if it barely changes the focus, raise the steps between shots first. The fine buttons (⌥← and ⌥→) make the smallest move the KP accepts (3 steps; it refuses a single step) to set the start and aren't used while measuring. The tool counts the gaps between the marks and sets the number of shots and the direction so the series runs back from where you are to the first mark. You can also skip this and set the shots and direction yourself.
- **Shoot the series:** choose the steps between shots and how long to wait after each move, then press **Start Series** (⌘↩). The series is shot in live view, since Pentax bodies move the lens on command only in live view; it starts on its own if it's off. Before the first shot the lens moves one gap back and forward again, so the play in its focus drive is taken up and the first gap is as long as the rest. Each move is sent on its own and live view keeps running through the settle time; the tool measures live view's sharpness before each move, after it and after the shot, writes the three numbers to the log, and says at the end if the picture kept going back to how it was before the move. The camera shoots without refocusing, moving focus between shots. With RAW+JPEG each shot waits for both files before focus moves on; a shot that brings no photo is taken once more, and a second miss stops the series and says so. **Stop After This Shot** ends it early and keeps what was taken.
- **Merge:** the shots are saved in `Focus Stacks/<date and time>` in the save folder, RAW and JPEG together. **Show in Finder** opens the folder, **Return Focus** moves focus back to where the series started, and **Choose Stacking App…** picks the app that **Open RAW** or **Open JPEG** hands the files to.

The camera has no focus distance it reports, so the range is counted in its own focus steps, which change size with the lens and the distance. A focus step is the camera's own unit, not a distance: each step is a lens move of the open-aperture value × 5/6 (23 on a KP with an f/2.8-class reading), and how far that shifts focus depends on the lens and the distance. The camera takes at most 7 steps in one command, so a larger gap is split into even parts (8 as 4 and 4, 15 as 5, 5 and 5), because the KP refuses a single step. On a KP test, 4 steps between shots was a small change, 8 clearly visible, and 12 a good balance of speed and overlap, so 12 is the starting value; up to 60 can be set. On a K-1 in RAW+JPEG, a 6-shot stack moving farther and an 11-shot stack moving nearer came back complete. Try a short series first and check the shots overlap. Set the exposure in manual mode so every shot matches. (Before 0.8.1 the series stopped live view first, so the lens didn't move and every shot came out the same.)

## Lens Test

![Lens Test on a K-1 with a 35mm f/2: a series from f/2 to f/22, with the results table and the sharpness chart for the centre, middle and corners](docs/screenshots/lens-test.png)

Measures how sharp a lens is in the centre, halfway out and in the corners, at each aperture, and how much darker the middle and the corners are.

- **Save Chart PDF…** saves a printable chart of black squares turned 5 degrees. Print it at 100%, mount it flat, and fill the frame with it, square to the camera on a tripod, at ISO 100 to 400.
- **Shoot each aperture:** with the camera in Pentax control mode and the lens at its A position, pick the apertures (or **Wide Open and Full Stops**) and press **Start Series** (⌘↩). The tool sets each aperture, shoots, and puts the aperture back at the end. In Av mode the camera keeps the exposure even. In M the shutter speed follows each aperture, one stop slower for each stop down, so every shot gets the same exposure, and it goes back at the end too. Turn Pixel Shift off first: a Pixel Shift shot stops the series with a message, since each file holds four frames. With RAW+JPEG each aperture waits for both files before the next is set, and the RAW is measured; a shot that brings no photo is taken once more, and a second miss stops the series and says so. Autofocus can run on the first shot only, on every shot, or not at all. The shots are saved in `Lens Tests/<date and time>` in the save folder.
- **Drop shots:** you can also drop or choose chart shots you took yourself, PEF, DNG or JPEG. The aperture, lens and focal length come from each file.
- **Results:** sharpness is MTF50 in line pairs per picture height (lp/ph), measured with the slanted-edge method on an edge running up and down and one running across in each of nine places, then averaged per ring. The table and chart compare the shots, the picture shows where it measured (red where no clean edge was found), and **Save CSV…** saves the numbers. Every shot gets a row; the Note column says when it was underexposed, was a Pixel Shift file, or had places with no clean edge, and the log gets one line per measurement with the values and the white paper's brightness. Before 0.9.2 a series in M got darker with each stop down until no edge was found, and those rows came out blank.
- **Light falloff** is read from the chart's white paper, in stops darker than the centre, so it only means something when the chart is lit evenly.

RAW files are read in linear light, with Apple's tone curve, local tone mapping, lens corrections, sharpening and noise reduction off, so vignetting and corner softness are measured as the lens gives them. JPEG files are measured as the camera made them. Noise and the paper's own texture lower the measured sharpness, so shoot at ISO 100 to 400 rather than auto ISO; a shot above ISO 400 gets a note. Before 0.9.9 a very sharp edge with a little noise or texture on it was often thrown out, so the centre at the best apertures could come out blank on a body with no anti-aliasing filter; on a K-1 with 0.9.12 the centre was measured at every aperture from f/2 to f/22. RAW reading changed in 0.9.5: sharpness and falloff from earlier builds aren't directly comparable with later ones, so shoot a new series to compare lenses. The numbers compare your own lenses and apertures under the same setup; they aren't lab figures.

## Pixel Shift

![Pixel Shift with motion correction, exposure and saving settings](docs/screenshots/pixel-shift.png)

Merges a Pentax Pixel Shift photo into one full-colour picture. With Pixel Shift Resolution on, the camera takes four frames, moving the sensor one pixel between them, so every point is seen through red, blue and two green filters. Putting them together gives each pixel its own red, green and blue with no demosaicing, so fine detail and colour are cleaner than in a single shot. The camera saves all four frames in one PEF or DNG file.

- **From the camera:** with the camera in Pentax control mode and **Merge each new shot** on, each Pixel Shift RAW file is merged as it arrives. Shoot from the camera or with **Shoot** (⌘↩). JPEGs and ordinary shots are left alone.
- **From files:** drop PEF or DNG files on the picture, or use **Merge File…** or **Merge Folder…**. In a folder, files that aren't Pixel Shift files are passed over.
- **Motion correction:** where something moved between the frames, the two green samples of a pixel disagree by more than the noise. Those places are filled from the first frame alone, so they show no colour fringes, at single-shot detail. **Low**, **Normal** and **High** set how small a movement counts; **Off** merges everything, for a still subject. **Show movement** tints those places red.
- **Exposure** brightens or darkens the TIFF. The preview follows the slider; **Merge Again** saves with it.

Merged pictures are saved as 16-bit TIFF files (LZW, sRGB) in a **Pixel Shift** folder beside each RAW file, named like `IMGP1234-pixelshift.tif`. A K-1 picture is about 200 MB. Merging a file again replaces its TIFF. The TIFF uses the camera's white balance and LibRaw's colour matrix for the camera, with no tone curve or sharpening, so it is a flat starting point for editing and can look darker than the camera's JPEG.

The frames are read with LibRaw. The order the sensor moved in is found from the picture itself; when the picture is too plain to tell, LibRaw's order for Pentax is used.

## Star Focus Meter

![Star Focus Meter on a K-1 with test shots, the star size graphed against the focus position, and Find Best Focus](docs/screenshots/star-focus-meter.png)

Helps you focus on stars at night. It shows one number, the half-flux radius of the stars in a box you draw: the radius in pixels that holds half of each star's light, as a median over the stars. It falls as the stars get sharper, so focus is best where it is smallest. A graph shows every reading, in the order taken (**Reading**) or against the focus position (**Focus position**), so the low point is easy to see while you turn the ring or step focus.

- **The box:** drag on the picture to draw it around a few stars, away from the edges and from anything bright on the ground. **Whole Frame** measures everything. Green circles mark the stars measured; orange ones are clipped and are left out when enough others are measured.
- **Live view:** with the camera in Pentax control mode, **Start Live View** and the number updates a few times a second. Live view is 720 × 480, so only bright stars register; point at one and draw the box around it.
- **Test shots:** **Take Test Shot** (⌘↩) takes a full-resolution shot with the exposure set on the camera and measures it. It is slower but much more precise, and fainter stars count. **Repeat** keeps shooting until you press **Stop**, so you can turn the ring between shots. Test shots are kept apart from your photos, so they don't land in the save folder or the viewer, and each one replaces the last. With RAW+JPEG the JPEG is measured, because it opens much faster.
- **Focus buttons:** with an autofocus lens, the buttons (or the arrow keys, as in Live View) step focus and count the position. **Set to 0** starts the count again and clears the readings. With a manual lens, turn the ring and watch the number.
- **Find Best Focus:** with an autofocus lens, the camera steps focus through a range centred on where it is now (9 shots, 2 steps apart to start), takes a test shot at each, waiting for each shot's own files (both halves of RAW+JPEG) before moving on, fits a curve to the star sizes and moves to the bottom of it, coming back from the same side to take up play in the focus drive. If the smallest stars were at one end of the range, best focus may lie beyond it, so it says it wasn't found; if they were at the shot next to an end, it gives the result but says only one shot shows that side. Either way Sweep Again Here centres a new range on that spot. The log gives each sweep's positions, which carry on from the last sweep. A shot that brings no photo is taken once more, and if it still brings none the sweep stops and says so, rather than going on without it.

On a K-1 with 0.9.12 it worked indoors on a pinhole light and outdoors on real stars, including Find Best Focus and Sweep Again Here.

The number compares focus from one reading to the next. It depends on the lens, exposure and seeing, so it isn't an absolute measure, and wind or poor seeing make it jump; look at the trend rather than one reading.

## What changed from PentaxTether and Tether Viewer

- **One app.** The tether window is now the Tether tool in a sidebar. Tether Viewer is now the viewer window, opened with Window > Open Viewer (⇧⌘T) or the Open Viewer button.
- **The viewer follows the save folder.** It always shows the folder Tether saves to. Choosing a save folder in either window changes both.
- **The viewer's choices are on its right-click menu** (jump to each new photo, RAW or JPEG of a pair, display, keep the display awake). Its keys work as before: ← → Home End, Space or Z to zoom, F full screen, I info bar, L newest, Esc.
- **The viewer opens in a window**, not full screen. Press F to go full screen, or turn on Options > Open in Full Screen in its right-click menu.
- **Settings.** On first launch the save folder is taken from PentaxTether (or else from Tether Viewer), so photos keep going to the same place. Other settings start fresh.
- **Live view moved** from Tether's Experimental section to its own tool.
- **Logs** go to `~/Library/Logs/PentaxUtility/` (Camera > Show Log Files).

PentaxTether and Tether Viewer still work and can stay installed. Run only one camera app at a time.

## Build it on your Mac

You need the Xcode Command Line Tools (or full Xcode). If `swift --version` doesn't print a version, install them with `xcode-select --install`.

```sh
bash scripts/make-dmg.sh
```

This builds `build/PentaxUtility.app` (arm64, ad-hoc signed) and `build/PentaxUtility-<version>.dmg`, named after the version in `Resources/Info.plist`. To build only the app, run `bash scripts/build-app.sh`. The first build compiles LibRaw (in `ThirdParty/LibRaw`) as well, so it takes a few minutes longer than later ones. The build writes source file names without their folders and strips the debugger's list of object files, so the app holds no folder path from the Mac that built it (no `/Users/<name>/`); it says so at the end, or warns if any are left.

To run the tests:

```sh
swift run RunTests
```

They include a full connect, shoot and download run against a simulated camera, the focus check, dark frame and fine-tune shots, the Camera Info reads, the shutter count reader, the histogram and peaking, the hot pixel and dust finders, the health log's summary and CSV, the sharpness measure and the Pixel Shift merge, and the viewer's folder logic. They are a small program rather than `swift test`, because `swift test` needs XCTest, which comes only with full Xcode, not with the Command Line Tools.

## Before using it with the camera

- Quit PentaxTether, PentaxWifi, Image Capture, Photos and Lightroom. Only one app can control the camera at a time.
- Stop Photos or Image Capture opening on connect: open Image Capture with the camera connected, choose the camera, and set "Connecting this camera opens" to **No application**.
- On the camera, set the USB connection mode to **PTP**, use a single-frame drive mode, and a stills exposure mode (P, Av, Tv, M).
- **A full memory card slows connecting.** When the camera connects, macOS reads the list of every photo already on the card before it lets an app use the camera, and on a card with thousands of photos that takes a minute or more. The app never needs those photos, so from 0.9.3 it asks the camera a harmless question (its battery level) while macOS reads and starts as soon as the camera answers. Whether the camera answers that early depends on the body; if it doesn't, the header shows how far macOS has got. A fresh or emptier card in the first slot connects at once.

## How it's laid out

- `Sources/PTPKit`: the camera protocol and the tethering loop from PentaxTether, plus the side shots, camera info and clock commands the tools use. Foundation only, tested with a simulated camera (`Tests/PTPKitTests`, run by `swift run RunTests`). [docs/PROTOCOL.md](docs/PROTOCOL.md) lists each command.
- `Sources/CameraKit`: finding and opening the camera (`CameraBrowser`), sending commands through ImageCaptureCore (`ICCTransport`), and the log files.
- `Sources/ImageKit`: the viewer's folder logic (which files are photos, when a file has finished copying, RAW+JPEG pairs), tested in `Tests/ImageKitTests`. It also holds the live view analysis (histogram, peaking), the maker note reader for the shutter count, the hot pixel and dust finders, the health log's summary and CSV, the sharpness measure, the Pixel Shift merge and the star size measure.
- `Sources/ToolKit`: the tools' work without their screens, shared with other apps built on this engine: reading photos into pixels for measuring (`PhotoPixels`), the body ID key (`BodySalt`), Hot Pixel Check's measuring, comparing and history (`HotPixelCheck`), and a camera connection for apps without the viewer (`CameraLink`). PTPKit, CameraKit, ImageKit and ToolKit are also library products, so another package can depend on them; a fix made here reaches every app on the engine.
- `ThirdParty/LibRaw`: LibRaw 0.22.3, unchanged, for reading the frames of Pixel Shift files. `ThirdParty/LibRawBridge` is the small C interface the app calls it through.
- `Sources/PentaxUtility`: the app.
  - `App/`: the app, its settings, the sidebar and the list of tools.
  - `Camera/CameraSession.swift`: the one object that owns the camera connection, so only one thing sends commands at a time. Every tool goes through it.
  - `Tools/`: one folder per tool (`Tether/`, `LiveView/`, `CameraInfo/`, `HotPixels/`, `DustCheck/`, `HealthLog/`, `AFFineTune/`, `FilmScan/`, `FocusStack/`, `LensTest/`, `PixelShift/`, `StarFocus/`), and `Shared/` for the preview helper and series folders.
  - `Viewer/`: the viewer window, folder watching and image decoding.
- `docs/screenshots/`: one screenshot per tool, used in this README.

## Distribution and signing

The app is ad-hoc signed, which is enough to run it on the Mac that built it. To give it to other Macs without a security warning, build with a Developer ID and notarize it (needs a paid Apple Developer membership):

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" NOTARY_PROFILE=yourprofile scripts/make-dmg.sh
```

## Credits and licence

PentaxUtility is free software under the GNU GPL version 3 (see [LICENSE](LICENSE)).

The camera command formats come from published documentation and testing in the ian-morgan99 fork of libgphoto2 (LGPL-2.1), which describes Ricoh IMAGE Transmitter 2's USB protocol, and from PentaxWifi's USB feature list. No code from either project, and nothing from Ricoh's closed camera SDK, is included.

Pixel Shift files are read with [LibRaw](https://www.libraw.org) 0.22.3, copyright LibRaw LLC, included unchanged in `ThirdParty/LibRaw` and used under the GNU LGPL version 2.1 (see `ThirdParty/LibRaw/LICENSE.LGPL` and `ThirdParty/LibRaw/COPYRIGHT`). The Pixel Shift merge itself is PentaxUtility's own code.

The app bundle and the DMG include the licence texts (`Contents/Resources/Licenses`, and a `Licenses` folder beside the app on the disk image), and the About window lists the credits.
