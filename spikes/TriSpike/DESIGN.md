---
name: TriSpike
description: A calm, plain-spoken triathlon plan. One dark plate per screen holds the session chart; everything else is quiet paper around it.
colors:
  canvas: "#F2F4F8"
  group: "#FFFFFF"
  plate: "#0B0C10"
  plate-raised: "#20232B"
  on-plate: "#F4F6FA"
  on-plate-secondary: "#A0A8B8"
  signal: "#C8FF00"
  on-signal: "#0B0C10"
  ink: "#0B0C10"
  ink-secondary: "#4A5160"
  control-fill: "#D5DAE3"
  swim-ink: "#0A5C9E"
  swim-fill: "#1E8FE8"
  swim-tint: "#DFEFFC"
  bike-ink: "#A83F00"
  bike-fill: "#C84A00"
  bike-tint: "#F7E6DB"
  run-ink: "#C2185B"
  run-fill: "#E0306F"
  run-tint: "#FBE2EB"
  success: "#0F6B3A"
  warning: "#9A4A00"
  destructive: "#C0262D"
typography:
  display:
    fontFamily: "SF Pro Expanded"
    fontSize: "96px"
    fontWeight: 800
    lineHeight: 1
    letterSpacing: "-0.01em"
  clock:
    fontFamily: "SF Pro Compressed"
    fontSize: "170px"
    fontWeight: 800
    lineHeight: 1
  screen-title:
    fontFamily: "SF Pro Expanded"
    fontSize: "34px"
    fontWeight: 700
    letterSpacing: "-0.01em"
  title:
    fontFamily: "SF Pro"
    fontSize: "28px"
    fontWeight: 700
  heading:
    fontFamily: "SF Pro"
    fontSize: "20px"
    fontWeight: 600
  body:
    fontFamily: "SF Pro"
    fontSize: "17px"
    fontWeight: 400
  secondary:
    fontFamily: "SF Pro"
    fontSize: "15px"
    fontWeight: 400
  label:
    fontFamily: "SF Pro"
    fontSize: "13px"
    fontWeight: 500
rounded:
  block: "2px"
  group: "16px"
  plate: "24px"
  control: "999px"
spacing:
  xs: "4px"
  s: "8px"
  m: "12px"
  l: "16px"
  gutter: "20px"
  xl: "24px"
  section: "32px"
components:
  button-primary:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.signal}"
    rounded: "{rounded.control}"
    padding: "0 24px"
  button-secondary:
    backgroundColor: "{colors.control-fill}"
    textColor: "{colors.ink}"
    rounded: "{rounded.control}"
  plate:
    backgroundColor: "{colors.plate}"
    textColor: "{colors.on-plate}"
    rounded: "{rounded.plate}"
    padding: "20px"
  group:
    backgroundColor: "{colors.group}"
    textColor: "{colors.ink}"
    rounded: "{rounded.group}"
---

# TriSpike design system

This file replaces `docs/design/brickline-design.md` as the visual authority for the app in this folder. Product truth is in `PRODUCT.md`. The frontmatter shows Voltage in light; the full per theme tables are below and the code in `App/Design/Tokens.swift` is normative for values.

## Overview

**The plate.** Each main screen has at most one dark plate. The plate holds the thing you came for: today's session drawn as a chart, the season, the race. Around it the screen is quiet paper: text on the canvas, settings in inset groups, ruled rows. The session chart (width is time, height is effort, colour is sport) is the brand. Lime means live, now, go.

Principles, in order:

1. **One job per screen, visible before any scroll.** Today: what, how long, how hard, go. Week: each day and how far along. Race: how far away and what the day looks like. Race morning: how long until the start and what is next.
2. **The chart leads, not a number.** The plate's first read is the session name and its chart. A numeral supports it. This is not a dashboard of statistics.
3. **Stock iPhone structure.** Real navigation bars with large titles, a tab bar, inset grouped lists for settings, system pickers, steppers, toggles, sheets and dialogs. A fluent iPhone user never pauses. Brand lives in the layer the platform leaves open: the plate, the numerals, the chart, one tint, motion.
4. **Reading text is primary ink.** Secondary grey is for metadata only. Prose sits on the canvas with headings, never in boxes.
5. **Colour means three things only:** which sport, what is live, and status.
6. **Calm.** Nothing bounces unless a finger threw it. Nothing animates every second. Haptics mark commits, not presses.
7. **Accessibility is part of the design, not a pass at the end.** Every pair of colours is proven in `Tests/ThemeContrastTests.swift`.

The player is the one screen outside this: true black, three tiers, read at arm's length.

## Colors

All colours are palette numbers in `ThemePalette` so the contrast tests can read them. Screens use `BL.*` tokens only; no raw hex and no `.opacity()` tints in screen code.

### Roles

| Token (`BL.`) | Role |
|---|---|
| `background` | Canvas. Page ground; headings, prose and notes sit directly on it. |
| `surface` | Group. Inset rows and settings-shaped content. No hairline in light; a 1 pt `separatorHighContrast` edge only under Increase Contrast. |
| `surfaceElevated` | Sheets and menus. |
| `plate` | The dark plate. One per screen at most. |
| `plateRaised` | A disc or track sitting on the plate. |
| `onPlate`, `onPlateSecondary` | Text and glyphs on the plate. |
| `signal`, `onSignal` | The live mark. Only ever on the plate, on ink, or (dark appearance) on the canvas. Never text or a bare fill on a light surface. |
| `accent`, `onAccent` | The single tint for controls: primary button, selected marks, today marker, toggles. Light: ink with signal-coloured content. Dark: signal with ink content. |
| `controlFill` | Quiet control fill (secondary buttons, tracks). The `separator` value without the Increase Contrast mapping; under Increase Contrast it gains a 1 pt `separatorHighContrast` edge. |
| `textPrimary`, `textSecondary` | Reading text and metadata. |
| `swimInk` `bikeInk` `runInk` | Sport glyphs and at most one sport-coloured word per row, on canvas and group. |
| `swimFill` `bikeFill` `runFill` | Chart blocks on canvas and group. |
| `swimTint` `bikeTint` `runTint` | Solid disc behind a sport glyph. Replaces every `fill.opacity(0.12)`. |
| `Sport.plateInk`, `Sport.plateFill` | Sport colours on the plate: the dark palette's ink and fill in both appearances (same values the player uses). |
| `success` `warning` `destructive` | Status. `warning` is for real warnings only, never for "estimate". |

### Values added by this redesign

| Theme, appearance | plate | plateRaised | onPlate | onPlateSecondary | signal | onSignal |
|---|---|---|---|---|---|---|
| Voltage light | `0B0C10` | `20232B` | `F4F6FA` | `A0A8B8` | `C8FF00` | `0B0C10` |
| Voltage dark | `20232B` | `2E323D` | `F4F6FA` | `B0B7C6` | `C8FF00` | `0B0C10` |
| Tideline light | `0B2630` | `173A47` | `EAF0F4` | `A3B4BF` | `7FD3E0` | `0D1317` |
| Tideline dark | `1E272F` | `2A3640` | `EAF0F4` | `A9B5C0` | `7FD3E0` | `0D1317` |
| Midnight Plum light | `24173A` | `36254F` | `F1ECF6` | `B9AEC8` | `CDA8F5` | `140F1A` |
| Midnight Plum dark | `281F32` | `362B43` | `F1ECF6` | `BBB0C8` | `CDA8F5` | `140F1A` |

| Theme, appearance | swimTint | bikeTint | runTint | brickTint | strengthTint |
|---|---|---|---|---|---|
| Voltage light | `DFEFFC` | `F7E6DB` | `FBE2EB` | `ECE8FB` | `DEEEED` |
| Voltage dark | `1B3D53` | `4D331D` | `4D2036` | `352F53` | `174142` |
| Tideline light | `DAE9F5` | `EEE6D8` | `F0DEE8` | `E6E3F4` | `E4E8DD` |
| Tideline dark | `1E3C53` | `4A3E28` | `4A2E3B` | `353452` | `39412A` |
| Midnight Plum light | `DCE8F4` | `F0E8DA` | `F3DFE9` | `DAEAE7` | `E6E7EC` |
| Midnight Plum dark | `243652` | `4D3927` | `4F2B3F` | `213D3D` | `383644` |

All of these were computed against the WCAG formula before being written here: every on-plate text, signal and dark sport ink clears 4.5:1 on both `plate` and `plateRaised`, every dark sport fill clears 3:1 on both, and every sport ink clears 4.5:1 on its own tint. The foundation lane adds those assertions to `Tests/ThemeContrastTests.swift`. Existing palette values do not change, with one exception below.

### Sport colour is constant

Swim is blue, bike is orange to amber, run is pink, in every theme. Midnight Plum used green for run; its run and brick values swap (run takes `A02A55`/`C23A6C` light and `FF9DB8`/`EE6E93` dark, brick takes the former run greens). Both sets already pass on Plum's surfaces. A new test asserts the hue family of each sport in every theme (swim 190 to 220 degrees, bike 15 to 50, run 325 to 355).

### Themes

Three themes stay, each in light and dark. A theme is a plate colour, a signal, a canvas temperature and a display voice. Layout, radii of groups and controls, spacing, iconography and motion are identical across themes.

- **Voltage** (the brand and the default): near-black plate, lime signal, SF Pro Expanded heavy numerals.
- **Tideline:** deep petrol plate, pale cyan signal, SF Pro Expanded bold numerals.
- **Midnight Plum:** aubergine plate, lilac signal, New York numerals and titles.

### Named rules

- **Lime needs ink.** `signal` on a light surface is about 1.1:1. It appears only on `plate`, on `accent` in light, or as the `accent` itself in dark.
- **Numerals are not sport-coloured.** Targets are `onPlate` or `textPrimary`. Sport colour belongs to glyph discs and chart blocks.
- **Interactive is a shape, not a colour.** A text button carries a chevron or an underline, or sits in a capsule.

## Typography

System faces only. Every size is a Dynamic Type style or a `ScaledMetric` tied to one. Screens call `BLFont` roles only; raw `.font(.subheadline)` and friends are not allowed in screen code.

### Hierarchy

| Role (`BLFont.`) | Spec | Used for |
|---|---|---|
| `display(_ size)` | Theme display voice (expanded heavy, expanded bold, or New York semibold), tabular digits, tracking -1. Sizes come from `ScaledMetric(relativeTo: .largeTitle)`: 96 (race countdown), 56 (done time, plan weeks, hours stepper). | One short count per screen at most. |
| `clock(_ size)` | SF Pro `.width(.compressed)`, heavy, tabular. Size derived from the available width, fixed for the whole session. Same in every theme. | Player clock, race morning time remaining, Live Activity timer. |
| `screenTitle` | `.largeTitle`, bold, theme display width (expanded; New York in Plum). Applied to the navigation bar's large title through `BLNavigation.apply()`. Inline titles stay standard SF semibold. | Top-level titles, onboarding page titles. |
| `title` | `.title`, bold, standard width (New York semibold in Plum). | Session name, plan hero, sheet titles. |
| `heading` | `.title3`, semibold, sentence case. | Section heads. |
| `headline` | `.headline`. | Row titles. |
| `body` | `.body`, regular, primary ink. | All reading text: purpose, guide, glossary explanations, notes that matter. |
| `bodyEmphasis` | `.body`, semibold. | Button labels, emphasised row values. |
| `secondary` | `.subheadline`, regular, secondary ink. | Metadata only. |
| `caption` | `.footnote`, regular, secondary ink. | Footers, caveats, small notes. |
| `label` | `.footnote`, medium, sentence case, no tracking. | Readout labels, axis labels. |
| `unit` | `.footnote`, semibold, case preserved. | Units after numerals. |
| `numeralL` | `.largeTitle` size, theme display voice, tabular. | The headline readout on a plate. |
| `numeralM` | `.title3` size, theme display voice (semibold weight), tabular. | Secondary readouts, days to race, totals. |
| `rowNumeral` | `.body`, semibold, tabular. | Tables: step durations, dates, leg times. |
| `weekday` | `.caption2`, semibold, uppercase, tracking 0.4. | Weekday abbreviations only. |
| `labMono` | `.footnote` monospaced. | Lab screen only. |

### Named rules

- **Four weights, one job each:** regular reads, semibold labels controls and rows, bold titles, heavy counts.
- **Uppercase lives in one place:** weekday abbreviations. No kickers, no eyebrows, no tracked caps above a heading.
- **More space above a heading than below it:** 32 above, 8 below.
- **Purpose never outweighs the name.** Session name is `title`; its purpose is `body`.
- **Units keep their case** and never scale down below `.footnote`.
- At accessibility sizes, rows stack vertically, numerals take their own line, and nothing truncates with an ellipsis except navigation titles.

## Layout

- **Gutter** 20 pt (`BL.Space.gutter`). **Between sections** 32 pt (`sectionGap`). **Inside a group or between related items** 12 pt (`cardGap`), 8 pt between a heading and its content. Row padding 12 pt vertical, 16 pt horizontal. Plate padding 20 pt.
- Spacing comes from `BL.Space` only. No literal paddings in screen code.
- Reading columns (race guide, methodology pages, privacy) cap at 560 pt wide.
- Design for 375 to 440 pt wide iPhones. The iPhone Duo preview narrows content to about 340 pt because the system draws a side column; that is the device.
- The primary action is reachable by thumb: under the plate on Today, in a pinned bar on Session detail and onboarding.
- Dividers inside a group are inset to the text edge, never to the icon.

### Screens

**Today.** Navigation title is the weekday, large. Under it one line: date and week ("December 2, week 1 of 13"), then the readiness line as a single expandable row. Then the plate: sport disc beside the session name, a two-line purpose, the chart at about 104 pt with its repeat bracket and no legend, one readout row, and the reason line when a rule changed the session. Directly under the plate: the primary action and "Mark done". Then a second session if there is one, the yesterday question as a compact row, and the week as seven cells. Notes appear only when they carry news. Done state: the same plate with the chart solid and the done time large.

**Session detail.** Inline title. Name, purpose and how it should feel as reading text on canvas. The plate holds the chart at about 168 pt with its minute ruler, the legend (the only place it appears) and the readouts. Steps are a tight ruled table. The action bar is pinned at the bottom with the same actions as Today.

**Week.** Large title is the week ("Week 1 of 13"), with earlier and later chevrons and an overflow menu in the navigation bar, and a horizontal swipe between weeks. One progress sentence, a slim plate with the season band, then the seven days immediately as ruled rows. No week strip, no key, no totals grid.

**Race.** Far out: the plate holds the countdown and the race-day chart with the predicted finish. Legs are a ruled table. The guide is a prominent row. Timeline, checklists and fueling are pushed rows until race week, then open inline. Race morning: the plate shows the time remaining until the start (said once) and the wake time, then the next thing to do in reading weight with its clock times semibold, then the checklist. Clock times are written "4:00 am" everywhere. A ticked checklist item and a done timeline item are both `success`. After the start time: a calm state with the targets.

**Onboarding.** An uncounted welcome with the product drawn on a plate, then five counted steps: Your race, Your week, Where you start, Your devices, Your plan. One thin progress band, a back chevron, a full-width primary button. Grouped rows with checkmarks and system controls. The plan step is the payoff: the plate with the race, the weeks and the first week drawn as charts; then the plan's size in one sentence, phases, the reasoning behind a disclosure, effort numbers as one row, and the safety note verbatim at the end. The button reads "Read the safety note" and brings the note on screen; it becomes "I understand, start training" only once the end of the note has been shown, so the acknowledgement is never taken for a note that was off screen.

**You** (the fourth tab, formerly Learn). A real inset grouped list: Plan (each answer shows its value and opens its own editor), Appearance (three live tiles), Connections, Learn (glossary and reading pages), Privacy and support, and a last section alone with the two destructive actions.

**Player.** True black. Tier 1: the clock, as large as the width allows. Tier 2: step name, target and rep count. Tier 3: next step and a thin chart strip. One large pause button. Paused is unmistakable. The target is primary ink like every other numeral; sport colour stays on the glyph and the chart. The control tray is a flat raised surface, not glass. The pause and skip glyphs are fixed sizes inside fixed 88 and 56 pt discs: they are controls read at arm's length, not text.

## Elevation & Depth

Flat. Three levels separated by value, not shadow: canvas, group, plate. No drop shadows, no glass used as decoration, no gradients. System bar materials appear where the system puts them (navigation bar on scroll, tab bar). The pinned action bar is the flat canvas with a hairline on top, so the page ends cleanly at it. Sheets use the system sheet with `surfaceElevated`.

### Named rules

- **One plate per screen.** If two things want the plate, one of them is not the screen's job.
- **Never nest surfaces.** No group inside a group, no plate inside a group.
- **Objects get a surface, prose does not.**

## Shapes

- Controls are capsules (`Capsule()`), so they stay pills at every text size. Minimum height 52 pt for primary and secondary, 44 pt for compact.
- Groups: continuous corners, 16 pt (`BL.Radius.group`).
- Plate: continuous corners, `BL.Radius.hero` (24 pt in Voltage, 28 Tideline, 30 Plum).
- Chart blocks: `BL.Radius.block` (2 to 3 pt).
- Sport discs and date markers are circles.
- No one-sided stripes, no outlined boxes as buttons, no dashed borders.

## Components

All in `App/Design/Components.swift` unless noted.

### Buttons

- **`PrimaryButtonStyle`**: capsule, `accent` fill, `onAccent` label in `bodyEmphasis`, full width, min height 52. One per screen region.
- **`SecondaryButtonStyle`**: the same capsule with `controlFill` and `textPrimary` label. No outline. `compact: true` gives 44 pt height and hugging width; `beside: true` hugs at the full 52 pt for a secondary that shares a row with the primary.
- **`LinkButtonStyle`**: `textPrimary` semibold with a trailing small chevron, or underlined when inline in a sentence. 44 pt tap height without changing layout.
- Destructive actions are plain rows or text in `BL.destructive`, always behind a confirmation.
- Press: `PressFeel` sinks to 0.97 and dims; no haptic by default. `CardPressStyle` (0.985 scale, 4 percent ink overlay) for tappable plates and rows.

### Plate

`Plate { ... }`: `plate` fill, `Radius.hero`, 20 pt padding, sets the environment value `\.onPlate` so child components pick plate colours. Charts on it are drawn with `onBlack: true`. Buttons do not go on the plate; they sit under it.

### Groups and rows

- **`.group()`** replaces `.card()`: `surface`, 16 pt radius, optional 16 pt padding, no light hairline.
- **`RowGroup { ... }`**: rows with inset dividers on one group surface.
- **`ValueRow`**: optional glyph, title, trailing value, chevron. 44 pt minimum.
- **`ChoiceRow`**: title, optional detail, trailing `checkmark.circle.fill` in `accent` when selected, `circle` in secondary when not. The mark is always present and cross-fades.
- **`ChecklistRow`**: unchanged behaviour; 12 pt vertical padding so two-line text never touches a divider.
- Settings-shaped screens (You, Connections, glossary list, privacy) use a real `List(.insetGrouped)` with `scrollContentBackground(.hidden)` over `background` and `listRowBackground(BL.surface)`. The list keeps the system's own side margins; do not add `contentMargins` to it, which drops the side safe area.

### Section heading

`SectionHeading(text, trailing:)`: `heading` in primary ink, sentence case, header trait. Trailing text is `secondary`.

### Sport disc

`SportDisc(sport, second:, size:)`: sport glyph in sport ink, semibold, on a solid sport tint circle (28 or 36 pt, scaled). A brick shows two overlapping discs. On the plate the disc is `plateRaised` with `Sport.plateInk`. It replaces `SportChip`. The accessibility label is always the sport word.

### Readout

`Readout`: value in `numeralM` (or `numeralL` for the headline), unit in `unit`, label beneath in `label`. An estimated value says "estimate" in secondary ink, never in warning orange. One link per readout: when the label is a glossary term the label is the link and "estimate" is plain text beside it; otherwise "estimate" is the link.

### Glossary term

`JargonText`: the term with a dotted underline, no info glyph. The tap area is 44 pt through `contentShape`, the layout height is the text height. One presentation everywhere: the glossary sheet (medium then large detent, drag indicator, a bar that holds only Done, the `surfaceElevated` ground) with the term as `title`, the short line as `body`, the explanation as `body`, and "See all words".

### Week strip (Today only)

Seven equal cells about 92 pt tall: weekday in `weekday`, the date numeral in a 32 pt circle (today: `accent` circle with `onAccent` numeral), the sport glyph at 17 pt in sport ink, and an 18 pt mini chart whose fill carries state (solid done, hollow planned, hollow with a slash skipped). A rest day shows the weekday and date and nothing else. No key.

### Season band

`SeasonBand`: one 14 pt segment per week with 2 pt gaps and 6 pt gaps between phases. Past weeks `onPlate`, the current week `signal`, future weeks `onPlateSecondary`. A test week has a 4 pt dot above its segment; a recovery week is drawn at 60 percent height. Each phase is named under its first week in `label` (the phase you are in bright, the rest quiet), and a one line key names the dot and the short block when the plan has them. It lives on a plate. Tapping it opens the phase sheet (the four phases, their lengths and plain lines, each name a glossary term).

### Chart (`ProfileView`, `App/Design/ProfileView.swift`)

Unchanged in meaning: width is time, height is effort, colour is sport, never text inside blocks. Solid fills only. The tallest block of a session stands at least three quarters of the chart height (relative heights inside the session are kept, and a hard session is still taller than an easy one), the frame ends at the tallest block, and the repeat bracket sits directly on the bars it spans, so there is no empty band inside a plate. In the player the remaining blocks are clearly dimmer than done and current, the current block is full brightness, and the playhead is a 4 pt line in `signal`. The legend names its entries from the step names and appears only in Session detail.

### Navigation

- `TabView` with four tabs: Today (`calendar.day.timeline.left`), Week (`calendar`), Race (`flag.checkered`), You (`person.crop.circle`).
- Every tab root is a `NavigationStack` with a visible navigation bar, `.navigationTitle` and large display mode. Pushed screens are inline.
- `BLNavigation.apply()` sets the large title font to `screenTitle` through `UINavigationBarAppearance`. If a system version ignores the font, the standard large title is acceptable; titles are never hand-drawn.
- `PinnedActionBar`: `safeAreaInset(edge: .bottom)` on the flat canvas (`background`) with a top hairline. A secondary beside the primary in the bar is the same 52 pt tall (`SecondaryButtonStyle(beside: true)`). At accessibility text sizes the bar holds the primary action only.

### Iconography

SF Symbols only. One weight (semibold) and two sizes (17 pt in rows, 22 pt for leading row glyphs), both scaled. Filled variants for selected and done. State marks: `checkmark.circle.fill` in `success` (done), `chevron.right` in secondary (planned, navigates), `minus.circle` in secondary (skipped). Never an empty circle on a row that navigates. Beyond symbols, the only drawn marks are the chart's own vocabulary: block, bracket, tick, playhead.

### Motion

Tokens live beside `Motion` in `Tokens.swift`. Each has a Reduce Motion form; Reduce Motion means fewer and gentler, never a hard cut.

| Token | Value | Under Reduce Motion | Applies to |
|---|---|---|---|
| `pressIn` | timing curve (0.23, 1, 0.32, 1), 0.12 s | same, opacity only, no scale | press down |
| `pressOut` | spring response 0.28, damping 1 | ease out 0.12 s, opacity only | press release |
| `quick` | timing curve (0.23, 1, 0.32, 1), 0.2 s | same | colour, selection mark, numeric text, pause dim, progress band, theme crossfade (0.25 s) |
| `layout` | spring response 0.35, damping 1 | ease out 0.2 s, inserts and removals as opacity | rows appearing and leaving, expanders, watch and Strava state, done, skip, ease |
| `page` | spring response 0.4, damping 1, with a 24 pt offset and opacity | ease out 0.2 s crossfade, no offset | onboarding step, week paging, player step change, ready to running |
| `release(velocity:)` | interpolating spring, duration 0.35, bounce 0.15 | ease out 0.2 s, no bounce | only after a drag |
| `moment` | spring response 0.5, damping 1; stagger 0, 60, 110, 150 ms; 12 pt rise | the group fades in together over 0.2 s | setup finished, session complete, plan reveal |
| `draw` | timing curve (0.23, 1, 0.32, 1), 0.5 s on a leading mask | the final state fades in over 0.2 s | the chart filling on completion; the plan step |

Rules: bounce exists only in `release`. Nothing outside `moment` and `draw` runs longer than 0.4 s. Nothing eases in and out on enter or exit. The per-second clock and the playhead never animate. Daily screens have no entrance animation.

**The one authored moment:** when a session is completed, its chart fills left to right once, the week cell fills with it, and a success haptic lands on the same frame.

**Transitions:** the Today plate zooms into Session detail (iOS 18 zoom navigation transition, not under Reduce Motion). The player cover never zooms. Weeks page with a direction-aware slide and follow the finger 1:1.

**Haptics** (all `sensoryFeedback`, once per event, on the frame of the visual change):

| Event | Feedback |
|---|---|
| Ordinary button press | none |
| Choice, theme, week page, stepper change, skip, undo, put back | `.selection` |
| Stepper at its limit, destructive confirm | `.warning` |
| Countdown tick | `.impact(weight: .light)` |
| Session start | `.impact(weight: .heavy)` |
| Step change | `.impact(weight: .medium)` |
| Pause, resume | `.impact(flexibility: .rigid)`, `.impact(flexibility: .soft)` |
| Session finished, marked done, yesterday answered yes, sent to watch, shared to Strava, setup finished | `.success` |
| Watch or Strava failure | `.error` |

## Do's and Don'ts

### Do:

- Put the screen's one job above the fold and give it the plate.
- Let the chart be large. It is the brand.
- Use system controls and real navigation.
- Write headings as headings and prose as primary-ink body.
- Show notes only when they carry news.
- Add a contrast test for every new colour pair.
- Check every screen in dark, at an accessibility text size, and with Reduce Motion.

### Don't (TriSpike never does these):

- Never an uppercase kicker or eyebrow above a heading, and no per-word info icons.
- Never a stripe down one side of a rounded box, an outlined rectangle as a button, or two button shapes side by side.
- Never a page built as a stack of identical cards, and never a surface inside a surface.
- Never lime as text or a bare fill on a light surface, and never colour as the only sign that something is tappable or what state it is in.
- Never sport colour on numerals or body text.
- Never a hidden navigation bar with a hand-drawn title.
- Never an animation that repeats every second, a bounce without a drag, or a haptic on an ordinary press.
- Never a gradient, glow, drop shadow, glass card, progress ring or sparkline used as decoration.
- Never monospace, gauges or bezels as a costume. The plate is a surface, not a dashboard.
- Never a claim in the interface that the app did not earn: no praise for a session that ended early, no "works with" for devices that only reach it through Apple Health.
- Never sound, except the athlete's own voice cues in the player.
