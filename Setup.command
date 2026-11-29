#!/bin/bash
# Builds Clearance from this folder and installs it to /Applications.
# Run it again after `git pull` to update. Safe to run any number of times.
set -euo pipefail
cd "$(dirname "$0")"

say() { printf '\n\033[1m%s\033[0m\n' "$1"; }

if ! command -v swift >/dev/null 2>&1; then
  say "Swift isn't installed yet."
  echo "Install Apple's Command Line Tools (free) with:  xcode-select --install"
  echo "Then run this again."
  exit 1
fi

say "1/4  Building Clearance (the first build takes a minute or two)"
swift build -c release --product Clearance
swift build -c release --product IconMaker
BIN="$(swift build -c release --show-bin-path)"

say "2/4  Putting the app together"
APP="build/Clearance.app"
rm -rf "$APP" build/Clearance.iconset
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/Clearance" "$APP/Contents/MacOS/Clearance"
"$BIN/IconMaker" build/Clearance.iconset
iconutil -c icns build/Clearance.iconset -o "$APP/Contents/Resources/Clearance.icns"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
sed -e "s/__VERSION__/1.0.${BUILD_NUMBER}/" -e "s/__BUILD__/${BUILD_NUMBER}/" Support/Info.plist > "$APP/Contents/Info.plist"
codesign --force --deep --sign - "$APP" >/dev/null

say "3/4  Installing"
pkill -x Clearance 2>/dev/null && sleep 1 || true
DEST="/Applications"
if [ ! -w "$DEST" ]; then
  DEST="$HOME/Applications"
  mkdir -p "$DEST"
fi
rm -rf "$DEST/Clearance.app"
cp -R "$APP" "$DEST/"
# Make macOS pick up a new icon: mark the app as changed, re-register it,
# and restart the Dock (it redraws in a second; nothing else is touched).
touch "$DEST/Clearance.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
[ -x "$LSREGISTER" ] && "$LSREGISTER" -f "$DEST/Clearance.app" >/dev/null 2>&1 || true
killall Dock 2>/dev/null || true

say "4/4  Opening Clearance"
open "$DEST/Clearance.app"
echo "Installed to $DEST/Clearance.app (version 1.0.${BUILD_NUMBER})."
echo "If macOS asks for Full Disk Access again after an update, turn Clearance off and on in"
echo "System Settings > Privacy & Security > Full Disk Access."
