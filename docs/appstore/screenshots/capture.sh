#!/bin/zsh
# Capture App Store screenshots (6.9 inch, 1320 x 2868) from the simulator.
#
# usage: ./capture.sh <app-bundle-path> <out-dir> [theme]
#   app-bundle-path  a simulator build of TriSpike.app (xcodebuild -sdk iphonesimulator, see ../README.md)
#   out-dir          where the PNGs go, for example ./draft
#   theme            optional: voltage, tideline or midnightplum (omit to use the app default)
#
# Uses only the dedicated device below, never another booted simulator. Shuts it down at the end.
set -euo pipefail
APP="$1"; OUT="$2"; THEME="${3:-}"
DEVICE_NAME="${DEVICE_NAME:-iPhone 17 Pro Max}"
UDID=$(xcrun simctl list devices available | grep -F "    $DEVICE_NAME (" | grep -v Breakthru | grep -v "Skit" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
[ -n "$UDID" ] || { echo "no simulator named $DEVICE_NAME"; exit 1; }
mkdir -p "$OUT"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularMode active --cellularBars 4 --wifiBars 3
xcrun simctl install "$UDID" "$APP"
BID=com.akkikens.trispike
THEME_ARGS=()
[ -n "$THEME" ] && THEME_ARGS=(-theme "$THEME")

shot() {  # name, then launch arguments
  local name="$1"; shift
  xcrun simctl terminate "$UDID" "$BID" 2>/dev/null || true
  # -mutePlayer on every launch: the player frame must never speak or play a sound.
  xcrun simctl launch "$UDID" "$BID" -skipOnboarding -mutePlayer "${THEME_ARGS[@]}" "$@" >/dev/null
  sleep 4
  xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null
  echo "captured $name"
}

xcrun simctl ui "$UDID" appearance light
shot 01-today        -screen today
shot 02-week         -screen week
shot 03-session      -screenDetail
shot 04-player       -screenPlayer
shot 05-race         -screen race
shot 06-connections  -screenConnections
xcrun simctl ui "$UDID" appearance dark
shot 07-today-dark   -screen today
xcrun simctl ui "$UDID" appearance light
xcrun simctl status_bar "$UDID" clear
xcrun simctl shutdown "$UDID"
# App Store Connect rejects screenshots with an alpha channel; simctl writes RGBA, so flatten to RGB.
python3 -c "
import sys
from PIL import Image
for f in sys.argv[1:]:
    im = Image.open(f)
    if im.mode != 'RGB':
        bg = Image.new('RGB', im.size, (255, 255, 255)); bg.paste(im, mask=im.split()[-1] if im.mode == 'RGBA' else None); bg.save(f)
" "$OUT"/*.png
file "$OUT"/*.png | sed 's/^/size: /'
