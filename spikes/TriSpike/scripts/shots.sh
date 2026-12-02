#!/bin/zsh
# Takes one screenshot per screen of the Debug build on a booted simulator.
# Usage: scripts/shots.sh <out-dir> [theme] [light|dark] [udid]
# Each frame is a cold launch with the screenshot launch arguments from ContentView.swift (LaunchConfig).
# The iPhone Duo has two displays: SHOT_DISPLAY=1 is the outer phone sized one (hinge closed), 3 the inner one.
# Silent: the player frames always pass -mutePlayer, so no voice cue, notification sound or audio session.
# The -lower frames open a screen scrolled down by -shotScroll points.
set -u
OUT=${1:?out dir}
THEME=${2:-voltage}
LOOK=${3:-light}
UDID=${4:-6E7B811C-1439-404F-A537-7219AFF1CACF}
BID=com.akkikens.trispike
APP="$(cd "$(dirname "$0")/.." && pwd)/build/dd/Build/Products/Debug-iphonesimulator/TriSpike.app"
mkdir -p "$OUT"
xcrun simctl install "$UDID" "$APP" || exit 1
xcrun simctl ui "$UDID" appearance "$LOOK"

shot() { # name, wait seconds, launch args...
  local name=$1 wait=$2; shift 2
  xcrun simctl terminate "$UDID" $BID >/dev/null 2>&1
  xcrun simctl launch "$UDID" $BID -theme "$THEME" "$@" >/dev/null || return
  sleep "$wait"
  xcrun simctl io "$UDID" screenshot --display="${SHOT_DISPLAY:-1}" "$OUT/$name.png" >/dev/null 2>&1 && echo "ok $name"
}

for i in 0 1 2 3 4 5; do shot "onboarding-$i" 3 -screenOnboarding $i; done
shot onboarding-5-lower 3 -screenOnboarding 5 -shotScroll 4000
shot today 3 -screen today
# The readiness line needs a device that supplies sleep and heart data: -shotDevices sets one for the launch only.
shot today-ontrack 3 -screen today -shotDevices oura -readinessFixture onTrack
shot today-below 3 -screen today -shotDevices oura -readinessFixture below
shot today-calibrating 3 -screen today -shotDevices oura -readinessFixture calibrating
shot detail 3 -screenDetail
shot week 3 -screen week
shot race 3 -screen race
shot race-morning 3 -screen race -raceMorning
shot learn 3 -screen methods
shot connections 3 -screenConnections
shot glossary 3 -screenGlossary ftp
shot today-lower 3 -screen today -shotScroll 520
shot detail-lower 3 -screenDetail -shotScroll 520
shot week-lower 3 -screen week -shotScroll 520
shot race-lower 3 -screen race -shotScroll 520
shot learn-lower 3 -screen methods -shotScroll 520
shot player-ready 3 -screenPlayer -mutePlayer -playerReady
shot player 9 -screenPlayer -mutePlayer
shot player-paused 4 -screenPlayer -mutePlayer -playerPaused
shot player-finish 4 -screenPlayer -mutePlayer -playerFinish
xcrun simctl terminate "$UDID" $BID >/dev/null 2>&1
