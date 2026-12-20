#!/bin/bash
# Signs Clearance.app with the same local certificate on every build.
#
# Why: macOS remembers Full Disk Access by the app's signature. An ad-hoc signature
# (`codesign --sign -`) changes with every build, so each update looked like a new app and
# the switch in System Settings stopped working. Signed with one certificate that stays in
# this Mac's login keychain, every build matches the same rule
# (identifier app.clearance.storage + this certificate), so the switch stays on.
#
# The first run makes the certificate ("Clearance Local Signing", self-signed, only for
# signing this app, never leaves the Mac). macOS may ask once to let codesign use it, or for
# the login password to trust it: choose Always Allow. If anything fails, it falls back to
# the old ad-hoc signature so the install still works.
#
# Usage: Scripts/sign-app.sh path/to/Clearance.app
# CLEARANCE_KEYCHAIN / CLEARANCE_KEYCHAIN_PASSWORD pick another keychain (the CI check uses it).
set -euo pipefail

APP="$1"
NAME="Clearance Local Signing"
KEYCHAIN="${CLEARANCE_KEYCHAIN:-$HOME/Library/Keychains/login.keychain-db}"

# The SHA-1 of the certificate, or nothing. Signing by hash never trips over two copies.
cert_hash() {
  security find-certificate -a -c "$NAME" -Z "$KEYCHAIN" 2>/dev/null \
    | awk '/^SHA-1 hash:/ { print $NF; exit }'
}

make_identity() {
  local dir pass ssl
  dir="$(mktemp -d)"
  cat > "$dir/cert.cnf" <<EOF
[req]
distinguished_name = dn
prompt = no
x509_extensions = ext
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF
  ssl=/usr/bin/openssl
  [ -x "$ssl" ] || ssl=openssl
  "$ssl" req -x509 -newkey rsa:2048 -nodes -days 7300 -config "$dir/cert.cnf" \
    -keyout "$dir/key.pem" -out "$dir/cert.pem" >/dev/null 2>&1
  pass="$("$ssl" rand -hex 16)"
  # macOS's keychain only reads the older .p12 format; OpenSSL 3 needs -legacy for it.
  local legacy=""
  "$ssl" version | grep -q '^OpenSSL 3' && legacy="-legacy"
  "$ssl" pkcs12 -export $legacy -inkey "$dir/key.pem" -in "$dir/cert.pem" \
    -name "$NAME" -out "$dir/id.p12" -passout "pass:$pass" >/dev/null 2>&1
  security import "$dir/id.p12" -k "$KEYCHAIN" -P "$pass" -T /usr/bin/codesign >/dev/null
  if [ -n "${CLEARANCE_KEYCHAIN_PASSWORD:-}" ]; then
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s \
      -k "$CLEARANCE_KEYCHAIN_PASSWORD" "$KEYCHAIN" >/dev/null
  fi
  rm -rf "$dir"
}

sign_with() { codesign --force --deep --sign "$1" --keychain "$KEYCHAIN" "$APP" >/dev/null 2>&1; }

trust_identity() {
  local pem
  pem="$(mktemp)"
  security find-certificate -c "$NAME" -p "$KEYCHAIN" > "$pem"
  security add-trusted-cert -r trustRoot -p codeSign -k "$KEYCHAIN" "$pem" >/dev/null 2>&1 || true
  rm -f "$pem"
}

NEW=0
if [ -z "$(cert_hash)" ]; then
  echo "Making Clearance's signing certificate (once, so Full Disk Access survives updates)."
  make_identity || true
  NEW=1
fi
HASH="$(cert_hash)"

if [ -n "$HASH" ] && { sign_with "$HASH" || { trust_identity; sign_with "$HASH"; }; }; then
  if [ "$NEW" = 1 ]; then
    # The old ad-hoc entry in Full Disk Access no longer matches; clear it so the switch
    # macOS shows is the real one. Turning it on once more is the last time.
    tccutil reset SystemPolicyAllFiles app.clearance.storage >/dev/null 2>&1 || true
    echo "Signed with the new certificate. Turn Full Disk Access on for Clearance one last time;"
    echo "later updates keep it."
  fi
else
  echo "Couldn't sign with the local certificate; using a one-off signature instead."
  echo "Full Disk Access may need turning off and on again after this update."
  codesign --force --deep --sign - "$APP" >/dev/null
fi
