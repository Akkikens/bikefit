# Brickline theme comparison

Three looks for the same app. Every screen draws from the same design tokens, so only the theme changes between frames.

Each theme has these screenshots: Today, Week, Session detail, Player and Race in light, plus Today in dark. File names are `<theme>-<screen>.png`, for example `voltage-today.png`, `tideline-detail.png`, `midnightplum-today-dark.png`.

Capture command pattern (cold launch per frame):

    xcrun simctl launch <sim> com.akkikens.trispike -skipOnboarding -theme <name> -screen today
    screens: -screen today, -screen week, -screen race, -screenDetail, -screenPlayer

Theme names accepted after `-theme`: voltage, tideline, midnightplum.

## Voltage

Idea: a sports watch face. Near black and white with one electric lime accent, used for the primary action text and a short tick on the leading edge of the hero card.

- Primary buttons are black full height pills with lime text.
- Heavy, wide, uppercase labels and expanded numerals. Tight corners on chips and plan blocks.
- Swim is blue, bike is orange, run is hot pink.

## Tideline

Idea: calm and cool, like open water at dawn. Blue grey surfaces with a deep teal accent. Quiet and practical rather than loud.

- Rounded rectangle buttons and chips, medium corners.
- Semibold expanded numerals, small caps labels that keep normal case.
- Swim is blue, bike is amber, run is rose.

## Midnight Plum

Idea: editorial and warm. Soft lilac paper in light, deep plum in dark, with a violet accent. Reads like a training journal.

- Serif numerals and headings, with an italic serif line for the purpose of a session.
- Pill buttons, capsule sport chips, the roundest cards of the three.
- Dark cards get a fine lit edge along the top, and section kickers have a thin rule after them.
- Swim is blue, bike is gold, run is green.
