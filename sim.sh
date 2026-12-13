#!/bin/bash
# Build CustomQuotesWF, launch it in the Connect IQ simulator, take a screenshot.
# Usage: ./sim.sh [device] [outfile]
set -e

DEVICE="${1:-fr970}"
OUT="${2:-screenshots/face_${DEVICE}.png}"
# Newest installed SDK; see build.sh.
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
SIMULATOR_APP="$SDK_DIR/bin/ConnectIQ.app"
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"
mkdir -p screenshots bin

echo "Baking quotes.txt..."
python3 tools/gen-quotes.py

echo "Building for $DEVICE..."
"$SDK_BIN/monkeyc" -w -y ../developer_key -f monkey.jungle -o bin/CustomQuotesWF.prg -d "$DEVICE" 2>&1 | grep -v 'launcher icon' || true

pkill -f "MonkeyDoDeux" 2>/dev/null || true
pkill -f "monkeydo" 2>/dev/null || true
# The app's AppleScript name is not "simulator", so quit never matched and a
# stale simulator (with cached properties/config) survived every run. Kill the
# binary instead so each build starts clean.
pkill -f 'ConnectIQ\.app/Contents/MacOS/simulator' 2>/dev/null || true
sleep 1

echo "Launching simulator..."
open -a "$SIMULATOR_APP"
sleep 4

# The simulator auto-runs the last installed app on start; a monkeydo push
# does not relaunch an app that is already running, so the screen would keep
# the stale build. Kill it first, then push.
osascript -e 'tell application "System Events" to tell process "simulator" to click menu item "Kill App" of menu 1 of menu bar item "File" of menu bar 1' >/dev/null 2>&1 || true
sleep 1

nohup "$SDK_BIN/monkeydo" "bin/CustomQuotesWF.prg" "$DEVICE" > /tmp/monkeydo_customquoteswf.log 2>&1 &
sleep 6

osascript -e 'tell application "System Events" to set frontmost of process "simulator" to true' 2>/dev/null || true
sleep 1
wid=$(osascript -e 'tell application "System Events" to tell process "simulator" to get id of window 1' 2>/dev/null || true)
win_info=$(osascript 2>/dev/null <<'EOF' || true
tell application "System Events"
    tell process "simulator"
        if (count of windows) > 0 then
            tell window 1
                set p to position
                set s to size
                return ((item 1 of p) as string) & "," & ((item 2 of p) as string) & "," & ((item 1 of s) as string) & "," & ((item 2 of s) as string)
            end tell
        end if
    end tell
end tell
EOF
)
echo "simulator window id: $wid bounds: $win_info"
if [ -n "$wid" ]; then
    screencapture -x -l "$wid" "$OUT"
elif [ -n "$win_info" ]; then
    x=$(echo "$win_info" | cut -d',' -f1); y=$(echo "$win_info" | cut -d',' -f2)
    w=$(echo "$win_info" | cut -d',' -f3); h=$(echo "$win_info" | cut -d',' -f4)
    screencapture -x -R "$x,$y,$w,$h" "$OUT"
else
    screencapture -x "$OUT"
fi
echo "screenshot: $OUT"
