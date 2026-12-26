#!/bin/bash
# GitHub's Mac check for Scripts/sign-app.sh: two builds with different version numbers must
# carry the same designated requirement (what Full Disk Access is tied to), and it must name
# the certificate, not a one-off hash. Uses its own keychain, never the runner's.
set -euo pipefail
cd "$(dirname "$0")/.."
SRC="build/Clearance.app"
WORK="$(mktemp -d)"
export CLEARANCE_KEYCHAIN="$WORK/check.keychain-db"
export CLEARANCE_KEYCHAIN_PASSWORD="check"
security create-keychain -p "$CLEARANCE_KEYCHAIN_PASSWORD" "$CLEARANCE_KEYCHAIN"
security set-keychain-settings "$CLEARANCE_KEYCHAIN"
security unlock-keychain -p "$CLEARANCE_KEYCHAIN_PASSWORD" "$CLEARANCE_KEYCHAIN"
OLD="$(security list-keychains -d user | tr -d '"')"
security list-keychains -d user -s "$CLEARANCE_KEYCHAIN" $OLD
trap 'security list-keychains -d user -s $OLD; security delete-keychain "$CLEARANCE_KEYCHAIN"; rm -rf "$WORK"' EXIT

cp -R "$SRC" "$WORK/A.app"
cp -R "$SRC" "$WORK/B.app"
plutil -replace CFBundleVersion -string 99999 "$WORK/B.app/Contents/Info.plist"

bash Scripts/sign-app.sh "$WORK/A.app"
SECOND="$(bash Scripts/sign-app.sh "$WORK/B.app")"
echo "$SECOND"

codesign --verify --deep --strict "$WORK/A.app"
codesign --verify --deep --strict "$WORK/B.app"
RA="$(codesign -d -r- "$WORK/A.app" 2>&1 | grep designated)"
RB="$(codesign -d -r- "$WORK/B.app" 2>&1 | grep designated)"
echo "A: $RA"
echo "B: $RB"
fail() { echo "::error::$1"; exit 1; }
case "$SECOND" in *Making*|*one-off*) fail "the second build didn't reuse the certificate";; esac
case "$RA" in *certificate*) ;; *) fail "signed ad-hoc, not with the certificate";; esac
[ "$RA" = "$RB" ] || fail "the two builds have different designated requirements"
echo "Same rule for both builds: Full Disk Access will carry over."
