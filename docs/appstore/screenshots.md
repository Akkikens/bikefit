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
| 6 | 06-connections | Reads recovery data from Apple Health |
| 7 | 07-today-dark | Light or dark, your choice |

Notes:

- Frame 1 should show the Send to watch button only if the capture is made with Apple Watch chosen in setup. The default capture path shows Start on phone. A frame with Send to watch (use the `-tracker` launch argument or the demo setup) is worth adding as frame 2, because every session on the Apple Watch is the headline feature.
- Do not show real Health data, names, emails or a real race name. Capture uses demo data only.
- No competitor logos, no device frames with other brands, no price or comparison claims.
- Frame 6 is the Connections screen, which names WHOOP, Oura and Garmin as devices whose data arrives through Apple Health. The app has no integration with those services, so the caption must not say "works with" them. If a reviewer could read the frame as a partnership claim, leave frame 6 out of the store set; six frames are enough.
- The capture script needs a 6.9 inch simulator (iPhone 17 Pro Max or 16 Pro Max). On 2026-12-01 this Mac had only "iPhone Duo" simulators on iOS 27.1, so the final 1320 x 2868 set cannot be recaptured here until that runtime and device are installed. The draft frames predate the Mark done, Skip, Change your answers and Send to watch changes and must be recaptured.
- Keep the clock at 9:41 and full battery, as the script does.
- The first three frames decide most views, so they must read at thumbnail size.

## App preview video

Optional and not prepared. If wanted: 15 to 30 seconds, captured from the simulator or device at the same size, showing onboarding to the first session and the phone player.
