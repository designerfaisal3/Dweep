#!/bin/bash
# Build, install to /Applications and launch Dweep.
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/build.sh
pkill -x Dweep 2>/dev/null || true
sleep 0.5
rm -rf /Applications/Dweep.app
ditto build/Dweep.app /Applications/Dweep.app
open /Applications/Dweep.app
echo "Dweep is running. Hover the notch."
