#!/bin/bash
# CI only: bundles the app, opens it on a small sample folder, and takes
# screenshots of each tab so the look can be checked without a Mac.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN="$(swift build -c release --show-bin-path)"
APP="build/Clearance.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/screens
cp "$BIN/Clearance" "$APP/Contents/MacOS/Clearance"
cp build/Clearance.icns "$APP/Contents/Resources/Clearance.icns"
sed -e "s/__VERSION__/1.0.0/" -e "s/__BUILD__/0/" Support/Info.plist > "$APP/Contents/Info.plist"
codesign --force --deep --sign - "$APP"

# A sample folder with a few big files and some duplicates.
SAMPLE="$HOME/ClearanceSample"
rm -rf "$SAMPLE"
mkdir -p "$SAMPLE/Photos/2025 Shoots" "$SAMPLE/Photos/Selects" "$SAMPLE/Video/Exports" \
  "$SAMPLE/Downloads" "$SAMPLE/Music" "$SAMPLE/Archive/Old Sessions"
mkfile -n 420m "$SAMPLE/Video/Exports/Reel final.mov"
mkfile -n 260m "$SAMPLE/Video/Exports/Reel v2.mov"
head -c 180000000 /dev/urandom > "$SAMPLE/Photos/2025 Shoots/Portrait set.zip"
cp "$SAMPLE/Photos/2025 Shoots/Portrait set.zip" "$SAMPLE/Downloads/Portrait set.zip"
cp "$SAMPLE/Photos/2025 Shoots/Portrait set.zip" "$SAMPLE/Archive/Portrait set copy.zip"
head -c 90000000 /dev/urandom > "$SAMPLE/Photos/Selects/Selects.zip"
head -c 140000000 /dev/urandom > "$SAMPLE/Archive/Old Sessions/Session 14.zip"
head -c 60000000 /dev/urandom > "$SAMPLE/Music/Live set.wav"
for i in $(seq 1 40); do head -c 200000 /dev/urandom > "$SAMPLE/Downloads/scan_$i.jpg"; done

defaults write app.clearance.storage scanWithoutAccess -bool true
defaults write app.clearance.storage menuBarOn -bool false
# The runner has Reduce Motion on; turn it off so the wave's motion can be checked.
defaults write com.apple.universalaccess reduceMotion -bool false || echo "couldn't turn Reduce Motion off"
open "$APP" --args -scanRoot "$SAMPLE"
sleep 20
screencapture -x build/screens/1-map.png
# A second frame, to check the header wave moves.
sleep 2
screencapture -x build/screens/1-map-later.png
defaults read com.apple.universalaccess reduceMotion || echo "reduceMotion not set"
# Again with a folder picked, to show the lit tile and the connector to its row.
pkill -x Clearance || true
sleep 2
open "$APP" --args -scanRoot "$SAMPLE" -pickForScreenshot Photos
sleep 15
screencapture -x build/screens/1b-map-picked.png
osascript -e 'tell application "System Events" to keystroke "2" using command down' || true
osascript -e 'tell application "System Events" to keystroke "d" using {command down, shift down}' || true
sleep 10
screencapture -x build/screens/2-duplicates.png
osascript -e 'tell application "System Events" to keystroke "3" using command down' || true
sleep 3
screencapture -x build/screens/3-growing.png
osascript -e 'tell application "System Events" to keystroke "4" using command down' || true
sleep 3
screencapture -x build/screens/4-report.png
# Once more, saving a sample report (PDF and CSV) beside the screenshots.
pkill -x Clearance || true
sleep 2
open "$APP" --args -scanRoot "$SAMPLE" -exportReportTo "$PWD/build/screens"
sleep 20
ls -la build/screens
test -s build/screens/clearance-report-sample.pdf
test -s build/screens/clearance-report-sample.csv
pkill -x Clearance || true
# The windowed mode: the normal window, the small form and full screen, from the real window (window-check.sh).
Scripts/window-check.sh
