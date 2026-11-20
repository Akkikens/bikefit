# Art run spike, shape library extension: tiered go/no-go (written before the library run)

Extends GO_NO_GO.md (which stays as the record for the first five shapes). Committed before any library result exists.

## Library

About 90 shapes as data (strokes or closed outlines in a unit box), in five families: basics, letters and numbers, nature and animals, sports and objects, cultural and religious symbols. Each has a complexity tier and a path mode:

- closed: a single closed outline, no retrace.
- outline: thick centre-line buffered into one closed outer ring, no retrace.
- stroke: centre-line strokes joined into ONE continuous closed walk (separate parts are linked by straight connectors, then edges are doubled by a minimal Euler tour). The inherent retrace share of the ideal walk is recorded per shape.

Excluded on purpose: the swastika (sacred in Hinduism and Buddhism but widely misread, a review and community risk) and any hate symbol. The cultural and religious set needs a cultural review before anything ships.

## Tiers

- T1 simple: circle, oval, square, rectangle, triangle, diamond, plus, X, star, heart, arrow.
- T2 medium: letters, numbers, cross, lightning, crescent, infinity, figure eight, spiral, zigzag, wave, Om, trishul (simple), diya, lotus, leaf, and simple objects and symbols.
- T3 complex multi-stroke: animals, bicycle, shoe, medal, trophy, Ganesh, Khanda, Dharma wheel, Hamsa, words (RUN, 10K) and similar.

## Cell and area rules (unchanged where possible)

- Same 5 areas, same 5 km and 8 km targets, same search space as before.
- Cell passes: route length within 10% of target, normalised discrete Frechet at most 0.08 (dense 15 m sampling, as in the corrected first spike), no motorway or trunk segment, AND retraced share of the route at most 25% (hard limit for continuous-path shapes).
- A shape counts in an area only if BOTH distances pass.

## Tier verdicts

- A T1 shape qualifies with at least 4 of 5 areas. A T2 shape qualifies with at least 3 of 5. T3 is report only: list the T3 shapes by area count and recommend ship or cut.
- A tier is GO when at least 75% of its shapes qualify. Otherwise the tier is NO-GO and only the qualifying shapes are candidates.
- The visual downgrade applies, as in the first spike. Numeric qualifying shapes are also reviewed on per-tier contact sheets. A shape that qualifies numerically but is not recognisable by eye is marked not launch-ready. Ratings are my own judgement from the sheets, not a user study.
- Launch set recommendation: qualifying and visually recognisable shapes only. Anything touching cultural or religious symbols is marked as pending cultural review regardless of score.

## Known simplifications

Same as GO_NO_GO.md (no elevation, no connector legs from home, OSM sidewalks counted as footways). Shapes are my own simple geometric approximations, not artwork. Letters use a plain stroke font of angular glyphs.
