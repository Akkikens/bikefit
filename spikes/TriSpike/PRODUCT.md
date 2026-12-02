# TriSpike: product context

Durable product truth for anyone designing or building TriSpike screens. Everything here is taken from the code in this folder, the product spec (`docs/specs/tri-spec.md`), and the App Store pack (`docs/appstore/`). Nothing is invented. Visual decisions live in `DESIGN.md`, not here.

## Platform

`ios`. A SwiftUI iPhone app, iOS 18 or later, portrait only. Apple Watch is optional. No iPad, no Android, no web app. A widget extension supplies the Lock Screen and Dynamic Island Live Activity for the phone player.

## What it is

TriSpike builds an honest swim, bike and run plan for a triathlon and guides every session. Pick a race (Sprint, Olympic or Half Iron 70.3), set the date, say how many hours a week you have and which days you can train and swim, and the plan appears in under three minutes. It is free, private, and needs no account.

The plan engine is deterministic templates plus open rules. It is never presented as an AI coach. Every change the plan makes comes with a plain sentence that says why.

## Who it is for

An adult amateur triathlete, or someone about to become one, with an iPhone. In priority order:

1. The first timer who signed up for a Sprint or Olympic and is nervous, most of all about the swim.
2. The first 70.3 athlete, who signs up 6 to 9 months out.
3. The Apple Watch triathlete who wants each session on the wrist as a real structured workout.

Not the audience in 1.0: full distance athletes, people with a human coach who want deep data, children.

## The scenes it is used in

- At home the evening before or the morning of: "what do I do today, how long, how hard".
- About to train, one hand, maybe already in kit: start the session.
- During a session: phone on a bike trainer, on the pool deck, in a pocket or an armband, often locked. The athlete reads it at arm's length or hears it.
- The day after: "did you do yesterday's session".
- Race week and race morning, early, under stress.

## Jobs

1. I have a race date and no plan. Give me one that fits my hours and days.
2. Tell me exactly what today's session is, without me building intervals by hand.
3. I missed a session, or the week feels too hard. Fix the week without making me feel behind.
4. Race week is chaos. Tell me what to do each day, what to pack, how to pace and fuel.
5. Explain every number and word, so I trust the plan.

## What the app does today (all of it stays)

**Setup.** Race choice or no race yet, race date, optional race name, experience, weekly hours (3 to 16), training days, pool days, three "where you start" questions, devices, Apple Health permission, effort numbers (estimated by default, or typed in), the plan preview, and a safety note that must be acknowledged by an explicit tap. Answers save as they are entered. Every answer can be changed later and the plan rebuilds while finished sessions are kept.

**Today.** Today's session with its chart, purpose, target and duration; a second session when there is one; rest days; the "did you do this yesterday" question; a readiness line from the athlete's own sleep, resting heart rate and heart rate variability when a source exists; the week at a glance; the reason line when a rule changed a session; the done, skipped and ended early states; share card and Strava share for a finished session.

**Session detail.** Purpose, how it should feel, the chart with its legend, every step with duration or distance and target, training load, phase and week, how the athlete will follow it on their device, start on phone, send to watch (Apple Watch only), mark done, skip, put back, make the week easier.

**Week.** Any week of the plan, earlier or later; each day's sessions and their state; rest days; planned and done time; training load so far; the season in four phases with test weeks and recovery weeks; days to race.

**Race.** Countdown, predicted finish built from the athlete's own numbers, the three legs with transitions and targets, the plain "what to expect on race day" guide with a beginner gear list, a timeline of the last weeks, packing checklists that keep their ticks, fueling guidance per leg, a race morning screen, send race to watch (Apple Watch only), a share card.

**Phone player.** A count in, a large step timer, the current and next step, the target, rep count inside a set, voice cues that can be turned off, pause and resume, skip back and forward, end with or without saving, a finish summary that only claims what happened, a Live Activity on the Lock Screen and Dynamic Island, a notification at each step change when the screen is locked, and saving the workout to Apple Health.

**Learn and setup.** The athlete's answers with a way to change them; three themes (Voltage, Tideline, Midnight Plum), each in light and dark; Connections (devices, Apple Health, preferred recovery source, Strava when configured); the glossary; how effort ranges, training load, fitness and form are worked out; privacy and your data, including delete everything; redo setup. A Lab screen exists in Debug builds only.

## Devices

Apple Watch (sessions are sent to the Workout app), WHOOP band, Oura ring, Garmin watch, another watch or band, or just the phone. TriSpike has no direct integration with WHOOP, Oura or Garmin: their data arrives only through Apple Health. Copy must never say the app "works with" those brands.

## Voice

Plain words, adult, calm, honest. Written for someone who has never done a triathlon.

- Session names say what to do, with units: "Easy run, 40 min", "Swim: 8 fast hundreds".
- No unexplained shorthand. Every technical term (FTP, threshold, training load, phase names) links to a glossary entry in plain words.
- Times always carry a unit: "40 min", "1 h 10 min", never a bare "1:45".
- Targets are ranges and estimates are labelled as estimates.
- No guilt. A skipped session leaves the week quietly. A finished session is confirmed only with what actually happened.
- No hype, no exclamation marks, no "AI coach" language, no medical claims, no competitor names.
- No en or em dashes in copy. Ranges say "to".
- The safety note is fixed text (annex K, `OnboardingSafetyStep.acknowledgement`). It is never reworded.

## Constraints that outlive any redesign

- Free. No purchases, no ads, no analytics, no tracking, no third party SDKs. The privacy label is Data Not Collected.
- Plans and answers live on the phone. Health data is read only with permission, used only for training features, and stays on the phone. Strava sharing, when the athlete connects it, is the one path that sends anything out.
- System fonts and SF Symbols only. No downloaded fonts or image assets.
- Accessibility is first class: Dynamic Type through the accessibility sizes, VoiceOver labels and hints on everything, 44 point targets, Reduce Motion, Increase Contrast, light and dark. Colour contrast is proven by `Tests/ThemeContrastTests.swift` from the palette numbers, and those tests are never loosened.
- Sport colour is never the only carrier of meaning: colour, symbol and word travel together.
- Metric units throughout (per km, per 100 m, 25 m pool).
- The player screen is always true black.
- Launch arguments for screenshots and development work in Debug builds only.

## Open product questions (for the owner, not for design to settle)

- The privacy policy's short version says nothing is sent anywhere, while the Strava card describes a small helper server for sign in and shared workouts. One source of truth is needed.
- "7:05 am" and "7:05 AM" both appear; so do "breakfast 3 hours before" (checklist) and "about 2 hours before" (timeline).
- No miles or yards for US athletes.
- The App Store description names "the Learn tab". If the tab label changes, that sentence must change with it.
