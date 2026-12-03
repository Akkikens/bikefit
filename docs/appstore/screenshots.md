# TriSpike 1.0 screenshots

Required set: 6.9 inch iPhone, 1320 x 2868 (the spec's size; this is also what the iPhone 17 Pro Max and 16 Pro Max simulators produce). Apple scales this set down for smaller iPhones, so no other iPhone size is required for an iPhone only app. Up to 10 screenshots, PNG or JPEG, no transparency. iPad is not supported, so no iPad set.

Draft frames from the current working tree are in `screenshots/draft/` (RGB, 1320 x 2868). Recapture after the theme is chosen:

    xcodebuild -project spikes/TriSpike/TriSpike.xcodeproj -scheme TriSpike -sdk iphonesimulator -derivedDataPath /tmp/trispike-dd CODE_SIGNING_ALLOWED=NO build
    docs/appstore/screenshots/capture.sh /tmp/trispike-dd/Build/Products/Debug-iphonesimulator/TriSpike.app docs/appstore/screenshots/final <theme>

The script uses only the "iPhone 17 Pro Max" simulator (never another booted device), sets a 9:41 status bar, captures light then dark, and shuts the device down.

## Order and captions (overlay text is optional; plain frames are accepted)

Lead with what is unique. Captions use the same banned word rules as the listing (checked by `check.py` when kept in metadata, keep them short).

| # | Frame | Caption |
|---|---|---|
| 1 | 01-today | Today's session, in plain words |
| 2 | 04-player | Follow it on your phone with voice cues |
| 3 | 03-session | Every step, with the effort it should feel like |
| 4 | 02-week | Your week, and your plan to race day |
| 5 | 05-race | Race week, handled |
| 6 | 07-today-dark | Light or dark, your choice |

`06-connections` is captured but not in the store set (see the notes).

Notes:

- The listing leads with the phone player (decided 2026-12-03, Send to watch not yet tested on a real watch), so every frame uses the default Just my phone setup and shows Start on phone. Do not add a Send to watch frame until the watch is tested.
- Every launch passes `-mutePlayer`, so the player frame is captured without voice cues or sounds.
- Do not show real Health data, names, emails or a real race name. Capture uses demo data only.
- No competitor logos, no device frames with other brands, no price or comparison claims.
- `06-connections` is left out of the store set (decided 2026-12-03). The frame shows WHOOP, Oura and Garmin rows with Beta badges and every toggle off, so it says nothing about Apple Health and could be read as a partnership claim. Six frames are enough.
- The final set in `screenshots/final/` was captured on 2026-12-03 in the Voltage theme on an "iPhone 17 Pro Max" simulator (iOS 27.2), 1320 x 2868, RGB. `capture.sh` flattens the alpha channel, which App Store Connect rejects. `screenshots/draft/` is stale and kept only for comparison.
- In `04-player` the speaker icon at the top right shows the muted state, because capture passes `-mutePlayer`. To show the speaker on, capture that frame on a device with the sound off, or make `-mutePlayer` silence output without changing the icon.
- Keep the clock at 9:41 and full battery, as the script does.
- The first three frames decide most views, so they must read at thumbnail size.

## App preview video

Optional and not prepared. If wanted: 15 to 30 seconds, captured from the simulator or device at the same size, showing onboarding to the first session and the phone player.
