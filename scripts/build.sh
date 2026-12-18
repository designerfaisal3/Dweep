#!/bin/bash
# Build Dweep.app into ./build. Usage: ./scripts/build.sh
# Set SIGN_ID to a code-signing identity to keep macOS permissions across rebuilds
# (default "-" = ad-hoc signature).
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN="$(swift build -c release --show-bin-path)/Dweep"

APP="build/Dweep.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Dweep"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# App icon from Resources/icon.png
if [ -f Resources/icon.png ]; then
  SET="build/AppIcon.iconset"
  rm -rf "$SET"; mkdir -p "$SET"
  for s in 16 32 128 256 512; do
    sips -z $s $s Resources/icon.png --out "$SET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) Resources/icon.png --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$SET" -o "$APP/Contents/Resources/AppIcon.icns"
  rm -rf "$SET"
fi

xattr -cr "$APP"
codesign --force --deep --sign "${SIGN_ID:--}" "$APP"
echo "Built $APP"
