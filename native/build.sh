#!/bin/bash
# Build Sweep.app (and optionally Sweep.dmg) with the system Swift toolchain.
set -euo pipefail
cd "$(dirname "$0")"

VERSION="1.0.0"
APP="build/Sweep.app"
DIST="dist"
WITH_DMG="${1:-}"

echo "==> clean"
rm -rf build "$DIST" Sweep.app
mkdir -p build "$DIST"

echo "==> icon"
if [ ! -f build/AppIcon.icns ]; then
  python3 tools/make_icon.py
fi

echo "==> swiftc"
SDK="/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk"
[ -d "$SDK" ] || SDK="$(xcrun --show-sdk-path)"
mkdir -p build/ModuleCache build/obj
build_arch() {
  swiftc -O -whole-module-optimization -swift-version 5 \
    -sdk "$SDK" -target "$1-apple-macos13.0" \
    -module-cache-path build/ModuleCache \
    -framework AppKit -framework WebKit \
    Sources/Sweep/*.swift -o "build/Sweep-$1"
}
if build_arch arm64 && build_arch x86_64; then
  lipo -create build/Sweep-arm64 build/Sweep-x86_64 -output build/Sweep
  echo "==> universal binary"
else
  cp "build/Sweep-$(uname -m)" build/Sweep 2>/dev/null || cp build/Sweep-arm64 build/Sweep
  echo "==> single-arch binary"
fi

echo "==> bundle"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp build/Sweep "$APP/Contents/MacOS/Sweep"
cp Info.plist "$APP/Contents/Info.plist"
cp -R Resources/ui "$APP/Contents/Resources/ui"
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

IDENTITY="${CODESIGN_IDENTITY:--}"
if [ "$IDENTITY" = "-" ]; then
  echo "==> sign (ad-hoc)"
  codesign --force --deep --sign - "$APP"
else
  echo "==> sign (Developer ID: $IDENTITY)"
  codesign --force --deep --options runtime --timestamp     --entitlements Sweep.entitlements --sign "$IDENTITY" "$APP"
fi
codesign --verify --deep --strict "$APP"

echo "==> app ok: $APP"
if [ "$WITH_DMG" = "--dmg" ]; then
  echo "==> dmg"
  hdiutil create -volname "Sweep" -srcfolder "$APP" -ov -format UDZO "$DIST/Sweep-$VERSION.dmg" >/dev/null
  echo "==> dmg ok: $DIST/Sweep-$VERSION.dmg"
fi
