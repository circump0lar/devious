#!/usr/bin/env bash
# Generate the release keystore used by .github/workflows/android.yml.
# Usage: KEYSTORE_PASSWORD='...' ./scripts/generate-keystore.sh
set -euo pipefail

OUT="${1:-release.jks}"
ALIAS="${KEY_ALIAS:-devious}"
STORE_PASS="${KEYSTORE_PASSWORD:?Set KEYSTORE_PASSWORD first}"
KEY_PASS="${KEY_PASSWORD:-$STORE_PASS}"

if [ -e "$OUT" ]; then
  echo "Refusing to overwrite $OUT — a new keystore means users must reinstall." >&2
  exit 1
fi

keytool -genkeypair \
  -keystore "$OUT" \
  -alias "$ALIAS" \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -storetype JKS \
  -storepass "$STORE_PASS" \
  -keypass "$KEY_PASS" \
  -dname "CN=Devious, OU=Mobile, O=Devious, C=FR"

base64 -w0 "$OUT" > "$OUT.base64"

cat <<EOF

Keystore written to $OUT (base64: $OUT.base64).

Add these to the GitHub repository:
  Secret ANDROID_KEYSTORE_BASE64   = $(printf 'contents of %s' "$OUT.base64")
  Secret ANDROID_KEYSTORE_PASSWORD = $STORE_PASS
  Secret ANDROID_KEY_ALIAS         = $ALIAS
  Secret ANDROID_KEY_PASSWORD      = $KEY_PASS
  Variable DEVIANTART_CLIENT_ID    = <your OAuth client id>

Keep $OUT somewhere safe and NEVER commit it: losing it makes future
updates impossible to install over the current app.
EOF
