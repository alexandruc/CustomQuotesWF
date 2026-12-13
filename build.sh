#!/bin/bash
# Build script for CustomQuotesWF Garmin watch face.
# Usage:
#   ./build.sh            # build bin/CustomQuotesWF.prg for fr970 (default device)
#   ./build.sh fr965      # build for another installed device
#   ./build.sh package    # build release bin/CustomQuotesWF.iq for all manifest products

set -e

SDK_DIR="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.1.0-2026-03-09-6a872a80b"
MONKEYC="$SDK_DIR/bin/monkeyc"
KEY="$(cd "$(dirname "$0")/.." && pwd)/developer_key"

mkdir -p bin

echo "Baking quotes.txt..."
python3 tools/gen-quotes.py

if [ "$1" = "package" ]; then
    echo "Packaging CustomQuotesWF.iq for all manifest products..."
    "$MONKEYC" -w --package-app -y "$KEY" -f monkey.jungle -o bin/CustomQuotesWF.iq
    echo "Output: bin/CustomQuotesWF.iq"
else
    DEVICE="${1:-fr970}"
    echo "Building CustomQuotesWF.prg for $DEVICE..."
    "$MONKEYC" -w -y "$KEY" -f monkey.jungle -o bin/CustomQuotesWF.prg -d "$DEVICE"
    echo "Output: bin/CustomQuotesWF.prg ($DEVICE)"
fi
