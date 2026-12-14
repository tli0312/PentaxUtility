// swift-tools-version:5.9
//
// PentaxUtility: native Apple silicon tools for Pentax cameras. It grew out of
// PentaxTether and Tether Viewer, and holds both in one app: tethered shooting
// over USB, plus a built-in viewer window, with room for more camera tools.
// Build the .app with scripts/build-app.sh and the DMG with scripts/make-dmg.sh.

import PackageDescription

let package = Package(
    name: "PentaxUtility",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "PentaxUtility", targets: ["PentaxUtility"]),
        .executable(name: "RunTests", targets: ["RunTests"]),
    ],
    targets: [
        // The camera protocol and tethering loop. Foundation only, so it can be
        // tested with a simulated camera and no hardware.
        .target(name: "PTPKit"),

        // Finding and opening the camera with ImageCaptureCore, sending PTP
        // commands through it, and the log files.
        .target(
            name: "CameraKit",
            dependencies: ["PTPKit"],
            linkerSettings: [
                .linkedFramework("ImageCaptureCore"),
            ]
        ),

        // Plain Foundation logic for watching a folder of photos (the session
        // list, the file-finished check, image formats). No AppKit, so it can be
        // unit tested on its own.
        .target(name: "ImageKit"),

        // LibRaw (ThirdParty/LibRaw, LGPL 2.1 or CDDL 1.0, unchanged) reads the
        // four frames of a Pixel Shift file, behind a small C interface
        // (ThirdParty/LibRawBridge) that Swift can import. It is compiled from
        // source with the app, so the first build takes a little longer.
        .target(
            name: "LibRawBridge",
            path: "ThirdParty",
            exclude: [
                "LibRaw/src/Makefile",
                "LibRaw/src/postprocessing/postprocessing_ph.cpp",
                "LibRaw/src/preprocessing/preprocessing_ph.cpp",
                "LibRaw/src/write/write_ph.cpp",
            ],
            sources: ["LibRaw/src", "LibRawBridge/LibRawBridge.cpp"],
            publicHeadersPath: "LibRawBridge/include",
            cxxSettings: [
                .headerSearchPath("LibRaw"),
                .unsafeFlags(["-w"]),
            ]
        ),

        // The app: SwiftUI main window with a sidebar of tools, the AppKit
        // viewer window, folder watching (FSEvents) and image decoding (ImageIO).
        .executableTarget(
            name: "PentaxUtility",
            dependencies: ["PTPKit", "CameraKit", "ImageKit", "LibRawBridge"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreServices"),
                .linkedFramework("ImageCaptureCore"),
                .linkedFramework("ImageIO"),
                .linkedFramework("SwiftUI"),
            ]
        ),

        // The tests, as a small program: `swift run RunTests`. It needs no
        // XCTest, so it runs with only the Xcode Command Line Tools. It covers a
        // full connect, shoot and download run against a simulated camera, and
        // the viewer's folder logic.
        .executableTarget(
            name: "RunTests",
            dependencies: ["PTPKit", "ImageKit"],
            path: "Tests"
        ),
    ],
    cxxLanguageStandard: .cxx17
)
