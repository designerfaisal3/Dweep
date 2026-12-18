#!/bin/bash
# Build a release zip in dist/. Usage: ./scripts/package.sh
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/build.sh
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)
mkdir -p dist
rm -f "dist/Dweep-$VERSION.zip"
ditto -c -k --keepParent build/Dweep.app "dist/Dweep-$VERSION.zip"
cp "dist/Dweep-$VERSION.zip" dist/Dweep.zip
echo "Packaged dist/Dweep-$VERSION.zip"
