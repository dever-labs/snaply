#!/bin/bash
# Builds dist/Snaply.app (universal) and dist/Snaply-<version>.zip.
#
#   VERSION=1.2.3 scripts/build-app.sh
#
# Environment:
#   VERSION        App version. Default: 0.0.0-dev
#   ARCHS          Architectures to build. Default: "arm64 x86_64"
#   SECURE_TIMESTAMP  Set to 1 to have Apple's server timestamp the signature.
#                  Required for notarization; needs network access. Default: off.
#   SIGN_IDENTITY  codesign identity. Default: "-" (ad-hoc). Use a stable
#                  identity for releases: macOS ties the Accessibility grant to
#                  the signature, and an ad-hoc one changes with every build.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${VERSION:-0.0.0-dev}"
ARCHS="${ARCHS:-arm64 x86_64}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

arch_flags=()
for arch in $ARCHS; do arch_flags+=(--arch "$arch"); done

swift build -c release --product Snaply "${arch_flags[@]}"
BIN_DIR="$(swift build -c release "${arch_flags[@]}" --show-bin-path)"

APP="dist/Snaply.app"
rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Snaply" "$APP/Contents/MacOS/Snaply"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
sed -e "s/__VERSION__/${VERSION}/" -e "s/__BUILD__/${BUILD_NUMBER:-1}/" \
  Resources/Info.plist > "$APP/Contents/Info.plist"

if [ "${SECURE_TIMESTAMP:-0}" = "1" ] && [ "$SIGN_IDENTITY" != "-" ]; then
  timestamp_flag="--timestamp"
else
  timestamp_flag="--timestamp=none"
fi

codesign --force --options runtime "$timestamp_flag" \
  --identifier com.deverlabs.snaply --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --strict "$APP"

ditto -c -k --keepParent "$APP" "dist/Snaply-${VERSION}.zip"
echo "Built $APP ($(lipo -archs "$APP/Contents/MacOS/Snaply")) and dist/Snaply-${VERSION}.zip"
