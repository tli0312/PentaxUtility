# PentaxUtility

Native Apple silicon tools for Pentax cameras on macOS. No Java, no Rosetta and no driver: it talks to the camera over USB through macOS's own Image Capture framework (ImageCaptureCore).

Version 0.0.1 (development) · macOS 14 Sonoma or later · arm64 · unsigned by default · GPLv3

PentaxUtility grew out of PentaxTether and Tether Viewer, and puts both in one app. The main window has a sidebar of tools. Tether works now, and the viewer is a window of the app. The other tools are placeholders that say which version they are planned for.

## Status: restructure only

This version moves the PentaxTether 0.1.2 code into the new app without changing how the camera is controlled. The camera code (`PTPKit`) is the same code that was tested on 13 December 2026 with a K-1, a KP and a K-3 Mark III on an M3 MacBook Air.

| Tool | Status |
| --- | --- |
| Tether | Works, as in PentaxTether 0.1.2 |
| Viewer (Window > Open Viewer, ⇧⌘T) | Works, as Tether Viewer did, inside the app |
| Live View, Camera Info | Planned for 0.1. For now live view is in Tether, under Experimental, and Camera > Run Camera Check saves a report |
| Hot Pixel Check, Star Focus Meter | Planned for 0.2 |
| Film Scanning, AF Fine-Tune Helper | Planned for 0.3 |
| Lens Test, Focus Stacking | Planned for 0.4 (merging stacks is left to Helicon Focus, Zerene Stacker or similar) |
| Pixel Shift | Planned for 0.5 (merging is left to RawTherapee or similar for now) |

Cameras: camera control is aimed at the K-1, K-1 Mark II, KP and K-3 Mark III. Older bodies will get the tools that work on files.

## What changed from PentaxTether and Tether Viewer

- **One app.** The tether window is now the Tether tool in a sidebar. Tether Viewer is now the viewer window, opened with Window > Open Viewer (⇧⌘T) or the Open Viewer button.
- **The viewer follows the save folder.** It always shows the folder Tether saves to. Choosing a save folder in either window changes both.
- **The viewer's choices are on its right-click menu** (jump to each new photo, RAW or JPEG of a pair, display, keep the display awake). Its keys work as before: ← → Home End, Space or Z to zoom, F full screen, I info bar, L newest, Esc.
- **The viewer opens in a window**, not full screen. Press F to go full screen, or turn on Options > Open in Full Screen in its right-click menu.
- **Settings.** On first launch the save folder is taken from PentaxTether (or else from Tether Viewer), so photos keep going to the same place. Other settings start fresh.
- **Logs** go to `~/Library/Logs/PentaxUtility/` (Camera > Show Log Files).

PentaxTether and Tether Viewer still work and can stay installed. Run only one camera app at a time.

## Build it on your Mac

You need the Xcode Command Line Tools (or full Xcode). If `swift --version` doesn't print a version, install them with `xcode-select --install`.

```sh
bash scripts/make-dmg.sh
```

This builds `build/PentaxUtility.app` (arm64, ad-hoc signed) and `build/PentaxUtility-0.0.1.dmg`. To build only the app, run `bash scripts/build-app.sh`.

To run the tests:

```sh
swift run RunTests
```

They include a full connect, shoot and download run against a simulated camera, and the viewer's folder logic. They are a small program rather than `swift test`, because `swift test` needs XCTest, which comes only with full Xcode, not with the Command Line Tools.

## Before using it with the camera

- Quit PentaxTether, PentaxWifi, Image Capture, Photos and Lightroom. Only one app can control the camera at a time.
- Stop Photos or Image Capture opening on connect: open Image Capture with the camera connected, choose the camera, and set "Connecting this camera opens" to **No application**.
- On the camera, set the USB connection mode to **PTP**, use a single-frame drive mode, and a stills exposure mode (P, Av, Tv, M).

## How it's laid out

- `Sources/PTPKit`: the camera protocol and the tethering loop, unchanged from PentaxTether. Foundation only, tested with a simulated camera (`Tests/PTPKitTests`, run by `swift run RunTests`). [docs/PROTOCOL.md](docs/PROTOCOL.md) lists each command.
- `Sources/CameraKit`: finding and opening the camera (`CameraBrowser`), sending commands through ImageCaptureCore (`ICCTransport`), and the log files.
- `Sources/ImageKit`: the viewer's folder logic (which files are photos, when a file has finished copying, RAW+JPEG pairs), tested in `Tests/ImageKitTests`. Image analysis for later tools goes here too.
- `Sources/PentaxUtility`: the app.
  - `App/`: the app, its settings, the sidebar and the list of tools.
  - `Camera/CameraSession.swift`: the one object that owns the camera connection, so only one thing sends commands at a time. Every tool goes through it.
  - `Tools/Tether/`: the Tether tool. Each new tool gets its own folder here.
  - `Viewer/`: the viewer window, folder watching and image decoding.

## Distribution and signing

The app is ad-hoc signed, which is enough to run it on the Mac that built it. To give it to other Macs without a security warning, build with a Developer ID and notarize it (needs a paid Apple Developer membership):

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" NOTARY_PROFILE=yourprofile scripts/make-dmg.sh
```

## Credits and licence

PentaxUtility is free software under the GNU GPL version 3 (see [LICENSE](LICENSE)).

The camera command formats come from published documentation and testing in the ian-morgan99 fork of libgphoto2 (LGPL-2.1), which describes Ricoh IMAGE Transmitter 2's USB protocol, and from PentaxWifi's USB feature list. No code from either project, and nothing from Ricoh's closed camera SDK, is included.
