# PentaxUtility

Native Apple silicon tools for Pentax cameras on macOS. No Java, no Rosetta and no driver: it talks to the camera over USB through macOS's own Image Capture framework (ImageCaptureCore).

Version 0.1.0 (development) · macOS 14 Sonoma or later · arm64 · unsigned by default · GPLv3

PentaxUtility grew out of PentaxTether and Tether Viewer, and puts both in one app. The main window has a sidebar of tools. Tether, Live View and Camera Info work now, and the viewer is a window of the app. The other tools are placeholders that say which version they are planned for.

## Status: 0.1, Live View and Camera Info

0.0.1 moved the PentaxTether 0.1.2 code into the new app and was checked on a Mac. 0.1 adds the first two new tools. They have not been tried with a camera yet; [docs/TESTING.md](docs/TESTING.md) lists what to try.

| Tool | Status |
| --- | --- |
| Tether | Works, as in PentaxTether 0.1.2 |
| Viewer (Window > Open Viewer, ⇧⌘T) | Works, as Tether Viewer did, inside the app |
| Live View | New in 0.1, to be tried with a camera |
| Camera Info | New in 0.1, to be tried with a camera |
| Hot Pixel Check, Star Focus Meter | Planned for 0.2 |
| Film Scanning, AF Fine-Tune Helper | Planned for 0.3 |
| Lens Test, Focus Stacking | Planned for 0.4 (merging stacks is left to Helicon Focus, Zerene Stacker or similar) |
| Pixel Shift | Planned for 0.5 (merging is left to RawTherapee or similar for now) |

Cameras: camera control is aimed at the K-1, K-1 Mark II, KP and K-3 Mark III. Older bodies will get the tools that work on files.

## Live View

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

From the camera: model, firmware, whether Pentax control mode is on, battery level and the memory cards (free space and about how many more photos). The serial number is never shown or logged. Run Camera Check saves the full read-only report as before.

From a photo: the shutter count and camera temperature that Pentax bodies write into each photo. It reads the newest photo in the save folder, or any Pentax JPEG, PEF or DNG you drop on the window or choose. The shutter count counts mechanical shutter releases only, not live view or video, and a service can reset it.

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

This builds `build/PentaxUtility.app` (arm64, ad-hoc signed) and `build/PentaxUtility-0.1.0.dmg`. To build only the app, run `bash scripts/build-app.sh`.

To run the tests:

```sh
swift run RunTests
```

They include a full connect, shoot and download run against a simulated camera, the focus check and Camera Info reads, the shutter count reader, the histogram and peaking, and the viewer's folder logic. They are a small program rather than `swift test`, because `swift test` needs XCTest, which comes only with full Xcode, not with the Command Line Tools.

## Before using it with the camera

- Quit PentaxTether, PentaxWifi, Image Capture, Photos and Lightroom. Only one app can control the camera at a time.
- Stop Photos or Image Capture opening on connect: open Image Capture with the camera connected, choose the camera, and set "Connecting this camera opens" to **No application**.
- On the camera, set the USB connection mode to **PTP**, use a single-frame drive mode, and a stills exposure mode (P, Av, Tv, M).

## How it's laid out

- `Sources/PTPKit`: the camera protocol and the tethering loop, unchanged from PentaxTether. Foundation only, tested with a simulated camera (`Tests/PTPKitTests`, run by `swift run RunTests`). [docs/PROTOCOL.md](docs/PROTOCOL.md) lists each command.
- `Sources/CameraKit`: finding and opening the camera (`CameraBrowser`), sending commands through ImageCaptureCore (`ICCTransport`), and the log files.
- `Sources/ImageKit`: the viewer's folder logic (which files are photos, when a file has finished copying, RAW+JPEG pairs), tested in `Tests/ImageKitTests`. It also holds the live view analysis (histogram, peaking) and the maker note reader for the shutter count.
- `Sources/PentaxUtility`: the app.
  - `App/`: the app, its settings, the sidebar and the list of tools.
  - `Camera/CameraSession.swift`: the one object that owns the camera connection, so only one thing sends commands at a time. Every tool goes through it.
  - `Tools/`: one folder per tool (`Tether/`, `LiveView/`, `CameraInfo/`).
  - `Viewer/`: the viewer window, folder watching and image decoding.

## Distribution and signing

The app is ad-hoc signed, which is enough to run it on the Mac that built it. To give it to other Macs without a security warning, build with a Developer ID and notarize it (needs a paid Apple Developer membership):

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" NOTARY_PROFILE=yourprofile scripts/make-dmg.sh
```

## Credits and licence

PentaxUtility is free software under the GNU GPL version 3 (see [LICENSE](LICENSE)).

The camera command formats come from published documentation and testing in the ian-morgan99 fork of libgphoto2 (LGPL-2.1), which describes Ricoh IMAGE Transmitter 2's USB protocol, and from PentaxWifi's USB feature list. No code from either project, and nothing from Ricoh's closed camera SDK, is included.
