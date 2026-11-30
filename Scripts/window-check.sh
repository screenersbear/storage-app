#!/bin/bash
# The window check on a Mac (Sources/Clearance/WindowCheck.swift): the real app, opened hidden under its own test
# name (so it never touches the installed Clearance's settings), on a small sample folder. Checks (a) to (d) of the
# windowed mode and saves a picture of the normal window, the small form and full screen in build/screens.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN="$(swift build -c release --show-bin-path)"
swift build -c release --product Clearance >/dev/null
APP="build/Clearance Window Check.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" build/screens
cp "$BIN/Clearance" "$APP/Contents/MacOS/Clearance"
sed -e "s/__VERSION__/1.0.0/" -e "s/__BUILD__/0/" -e "s/app.clearance.storage/app.clearance.storage.windowcheck/" \
  Support/Info.plist > "$APP/Contents/Info.plist"
codesign --force --deep --sign - "$APP" 2>/dev/null

SAMPLE="$(mktemp -d)/ClearanceSample"
mkdir -p "$SAMPLE/Photos" "$SAMPLE/Video" "$SAMPLE/Archive"
head -c 3000000 /dev/urandom > "$SAMPLE/Video/Reel.mov"
head -c 2000000 /dev/urandom > "$SAMPLE/Photos/Set.zip"
cp "$SAMPLE/Photos/Set.zip" "$SAMPLE/Archive/Set copy.zip"
defaults write app.clearance.storage.windowcheck scanWithoutAccess -bool true
defaults write app.clearance.storage.windowcheck menuBarOn -bool false
OUT="$(mktemp)"
open -g -j -W -n --stdout "$OUT" --stderr "$OUT" "$APP" --args -scanRoot "$SAMPLE" -windowCheck "$PWD/build/screens"
LINE="$(grep "^WINDOW" "$OUT" | head -1 || true)"
defaults delete app.clearance.storage.windowcheck >/dev/null 2>&1 || true
rm -rf "$APP" "$(dirname "$SAMPLE")" "$OUT"
echo "${LINE:-WINDOW fail: the check never reported}"
[[ "$LINE" == "WINDOW pass"* ]]
