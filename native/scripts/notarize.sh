#!/bin/bash
# Sign is done by build.sh when CODESIGN_IDENTITY is set; this script notarizes + staples.
# Credentials: either NOTARY_PROFILE (xcrun notarytool store-credentials) or APPLE_ID/TEAM_ID/APP_PASSWORD.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="1.0.0"
APP="build/Sweep.app"
DMG="dist/Sweep-$VERSION.dmg"

if [ -z "${CODESIGN_IDENTITY:-}" ]; then
  echo "CODESIGN_IDENTITY is not set. First: CODESIGN_IDENTITY='Developer ID Application: ...' ./build.sh --dmg" >&2
  exit 1
fi
if ! codesign -dv --verbose=2 "$APP" 2>&1 | grep -q "Authority=Developer ID Application"; then
  echo "App is not signed with a Developer ID certificate." >&2
  exit 1
fi

TMP="$(mktemp -d)"
ZIP="$TMP/Sweep.zip"
ditto -c -k --keepParent "$APP" "$ZIP"

echo "==> notarize (this can take a few minutes)"
if [ -n "${NOTARY_PROFILE:-}" ]; then
  xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --wait
elif [ -n "${APPLE_ID:-}" ] && [ -n "${TEAM_ID:-}" ] && [ -n "${APP_PASSWORD:-}" ]; then
  xcrun notarytool submit "$ZIP" --apple-id "$APPLE_ID" --team-id "$TEAM_ID" --password "$APP_PASSWORD" --wait
else
  echo "Set NOTARY_PROFILE, or APPLE_ID + TEAM_ID + APP_PASSWORD." >&2
  exit 1
fi

echo "==> staple app"
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"

echo "==> rebuild dmg from stapled app"
rm -f "$DMG"
hdiutil create -volname "Sweep" -srcfolder "$APP" -ov -format UDZO "$DMG" >/dev/null
xcrun stapler staple "$DMG" >/dev/null 2>&1 || true
spctl -a -vvv -t install "$DMG" 2>&1 || true

echo "==> notarized: $DMG"
