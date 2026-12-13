#!/bin/bash
# Build script for CustomQuotesWF Garmin watch face.
# Usage:
#   ./build.sh            # build bin/CustomQuotesWF.prg for fr970 (default device)
#   ./build.sh fr965      # build for another installed device
#   ./build.sh package    # build release bin/CustomQuotesWF.iq (-r) for all manifest products

set -e

# Use the newest installed SDK (the SDK manager writes its bin dir; otherwise
# take the highest-dated connectiq-sdk-* folder). fenix 9 targets need a newer
# SDK than 9.1.0, so do not pin the path here.
CONNECTIQ_ROOT="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks"
SDK_BIN="${CONNECTIQ_SDK_BIN:-}"
if [ -z "$SDK_BIN" ] && command -v connect-iq-sdk-manager-cli >/dev/null 2>&1; then
    SDK_BIN="$(connect-iq-sdk-manager-cli sdk current-path --bin 2>/dev/null || true)"
fi
if [ -z "$SDK_BIN" ]; then
    SDK_BIN="$(ls -d "$CONNECTIQ_ROOT"/connectiq-sdk-*/bin 2>/dev/null | sort -V | tail -1)"
fi
if [ -z "$SDK_BIN" ] || [ ! -x "$SDK_BIN/monkeyc" ]; then
    echo "no Connect IQ SDK found under $CONNECTIQ_ROOT" >&2
    exit 1
fi
SDK_DIR="$(dirname "$SDK_BIN")"
MONKEYC="$SDK_BIN/monkeyc"
KEY="$(cd "$(dirname "$0")/.." && pwd)/developer_key"

mkdir -p bin

echo "Baking quotes.txt..."
python3 tools/gen-quotes.py

if [ "$1" = "package" ]; then
    echo "Packaging CustomQuotesWF.iq for all manifest products..."
    # -r strips debug info / optimizes: the .iq uploaded to the store is a
    # release build; keep -w so release-only warnings stay visible.
    "$MONKEYC" -w -r --package-app -y "$KEY" -f monkey.jungle -o bin/CustomQuotesWF.iq
    echo "Output: bin/CustomQuotesWF.iq"
else
    DEVICE="${1:-fr970}"
    echo "Building CustomQuotesWF.prg for $DEVICE..."
    "$MONKEYC" -w -y "$KEY" -f monkey.jungle -o bin/CustomQuotesWF.prg -d "$DEVICE"
    echo "Output: bin/CustomQuotesWF.prg ($DEVICE)"
fi
