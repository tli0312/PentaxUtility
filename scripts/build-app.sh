#!/bin/bash
# build-app.sh — build "PentaxUtility.app" natively for Apple silicon.
#
# Usage:  scripts/build-app.sh
#
# Needs Xcode or the Xcode Command Line Tools (Swift 5.9 or newer).
# Output: build/PentaxUtility.app
#
# Environment (all optional):
#   SIGN_IDENTITY   "Developer ID Application: Your Name (TEAMID)" to sign for
#                   distribution. Without it the app gets an ad-hoc signature,
#                   which is all Apple silicon needs to run it on this Mac.
#   ARCHS           default "arm64". "arm64 x86_64" makes a universal app
#                   (that needs full Xcode, not only the Command Line Tools).

set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="PentaxUtility"
EXECUTABLE="PentaxUtility"
ARCHS="${ARCHS:-arm64}"
OUT="build"
APP="$OUT/$APP_NAME.app"

if ! command -v swift >/dev/null 2>&1; then
    echo "error: swift not found. Install Xcode, or the Command Line Tools with: xcode-select --install" >&2
    exit 1
fi

arch_flags=()
for arch in $ARCHS; do arch_flags+=(--arch "$arch"); done

# Keep this Mac's folder paths out of the app. Crash messages carry the source
# file's path, which would show the user name in /Users/<name>/... to anyone
# who downloads it. ConciseMagicFile makes Swift write "Module/File.swift"
# instead, and the macro map makes LibRaw's C++ __FILE__ relative to the
# package. Only names in the app change; debug info keeps its full paths, so
# the module cache is still found while building.
ROOT="$(pwd -P)"
path_flags=(
    -Xswiftc -enable-upcoming-feature -Xswiftc ConciseMagicFile
    -Xcxx "-fmacro-prefix-map=$ROOT=."
)

echo "==> Building $EXECUTABLE ($ARCHS, release)"
swift build -c release --product "$EXECUTABLE" "${arch_flags[@]}" "${path_flags[@]}"
BIN_DIR="$(swift build -c release "${arch_flags[@]}" "${path_flags[@]}" --show-bin-path)"

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$EXECUTABLE" "$APP/Contents/MacOS/$EXECUTABLE"
# The linker also lists every object file it used, by full path, for the
# debugger. Strip that list (and local symbol names); crash reports still work.
strip -S -x "$APP/Contents/MacOS/$EXECUTABLE"
# grep finds nothing (exit 1) when the app is clean; don't let that stop the script.
left="$( (LC_ALL=C grep -a -o '/Users/[^/]*/' "$APP/Contents/MacOS/$EXECUTABLE" || true) | wc -l | tr -d ' ')"
if [[ "$left" != "0" ]]; then
    echo "warning: $left folder paths under /Users are still in the app; check before sharing it" >&2
else
    echo "==> No /Users folder paths in the app"
fi
cp Resources/Info.plist "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

# App icon, drawn by a small Swift script. Optional: without it the app has the default icon.
if [[ ! -f "$OUT/AppIcon.icns" ]]; then
    echo "==> Drawing the app icon"
    rm -rf "$OUT/AppIcon.iconset"
    if swift scripts/make-icon.swift "$OUT/AppIcon.iconset" \
        && iconutil -c icns "$OUT/AppIcon.iconset" -o "$OUT/AppIcon.icns"; then
        :
    else
        echo "warning: icon not made; the app will use the default icon" >&2
    fi
fi
if [[ -f "$OUT/AppIcon.icns" ]]; then
    cp "$OUT/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

# Licence texts: PentaxUtility (GPLv3) and LibRaw (LGPL 2.1 or CDDL 1.0),
# which is compiled into the app. They travel inside the app, and make-dmg.sh
# also puts them beside it on the disk image. Added before signing, since the
# signature covers them.
echo "==> Adding licence texts"
LIC="$APP/Contents/Resources/Licenses"
for f in LICENSE ThirdParty/LibRaw/LICENSE.LGPL ThirdParty/LibRaw/LICENSE.CDDL ThirdParty/LibRaw/COPYRIGHT; do
    [[ -f "$f" ]] || { echo "error: licence file $f is missing" >&2; exit 1; }
done
mkdir -p "$LIC/LibRaw"
cp LICENSE "$LIC/PentaxUtility-LICENSE.txt"
cp ThirdParty/LibRaw/LICENSE.LGPL "$LIC/LibRaw/LICENSE.LGPL.txt"
cp ThirdParty/LibRaw/LICENSE.CDDL "$LIC/LibRaw/LICENSE.CDDL.txt"
cp ThirdParty/LibRaw/COPYRIGHT "$LIC/LibRaw/COPYRIGHT.txt"
# The standard About window shows Contents/Resources/Credits.rtf.
cp Resources/Credits.rtf "$APP/Contents/Resources/Credits.rtf"

echo "==> Signing"
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
    # Hardened runtime + secure timestamp: required for notarization.
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
else
    # Ad-hoc signature: runs on this Mac; other Macs will warn (see README).
    codesign --force --sign - "$APP"
fi
codesign --verify --strict "$APP"

echo "==> Done: $APP ($(lipo -archs "$APP/Contents/MacOS/$EXECUTABLE"))"
