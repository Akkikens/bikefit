# Art run feasibility spike: results

Question: can a shape (loop, plus, cross, Om, trishul) be fitted onto a real street and path network so that it stays recognisable and runnable, in typical US neighbourhoods, at 5 km and 8 km?

Verdict: **NO-GO** for the Art run shape feature as pre-registered in [GO_NO_GO.md](GO_NO_GO.md). A later scope change tested a library of 89 shapes under a tiered rule ([GO_NO_GO_TIERED.md](GO_NO_GO_TIERED.md)); that is covered in "Shape library extension" below and does not change the verdict: T1 and T2 both miss the 75% bar. Loop and plus are the shapes that decide the scope-down, and plus reached only 3 of 5 areas. Details, caveats and a post-hoc recommendation follow.

## What was built

Throwaway Python prototype, no API keys, no new dependencies outside a local venv.

- `fetch.py`: OpenStreetMap ways from the Overpass API (9 tiles per area, cached under `.cache/`, gitignored).
- `artrun.py`: walkable graph, five shapes, shape fitter, metrics.
- `run.py`: runs every shape in every area at 5 and 8 km, renders PNGs. `recompute.py`: recomputes Frechet and Hausdorff at dense sampling on the saved routes (see "Measurement correction").
- Graph rules: no motorway, trunk or links, no steps, no driveways or parking aisles, primary roads only with a sidewalk tag. Footway, path, pedestrian, cycleway, track, residential, living street, service and unclassified preferred. Secondary, tertiary and primary allowed at a cost multiplier of 2.5, 1.8 and 3.0 (these count as busy). Sidewalks within 22 m of a busy road are treated as exposed to traffic. Dead-end spurs are removed by taking the 2-core of the graph.
- Fitter: coarse search over 3 scales, 5 to 11 rotations (loop 1) and 81 translations within 1 km of the area centre, scored by distance from shape samples to the nearest street. Top 30 placements are routed with shape-guided Dijkstra (edge cost is length times class multiplier times a quadratic penalty for distance from the shape), with waypoints snapped to the nearest graph node. Scale is solved per placement so route length hits the target. Best result is chosen by a combined score.
- Areas (6 km square each, centre then +/-1 km translation search): Portland OR (Alberta, regular grid), Plano TX (suburban cul-de-sacs), San Francisco (Noe Valley and Mission, hilly irregular), Central Park NYC (park heavy with the Manhattan grid), Boston (Back Bay, Common, Beacon Hill; old irregular city).

## Go/no-go (written before the run)

Cell passes when route length is within 10% of target, normalised discrete Frechet is at most 0.08, and the route has no motorway or trunk segment. An area counts for a shape only when both the 5 km and 8 km cells pass. GO needs loop and plus in at least 4 of 5 areas and Om and trishul in at least 3 of 5. Otherwise NO-GO, with a scope-down to loops and plus only if both of those reach 4 of 5.

## Verdict by the pre-registered rule

| Shape | Areas passing at both distances (numeric) | Needed for GO | Areas passing at either distance | Strict (also retraced <= 10% and exposed <= 15%) | Visual: recognisable or borderline at both | Visual: recognisable at both |
|---|---|---|---|---|---|---|
| loop | 4 | 4 | 5 | 2 | 4 | 2 |
| plus | 3 | 4 | 4 | 1 | 3 | 1 |
| cross | 4 | none set | 4 | 2 | 3 | 1 |
| Om | 2 | 3 | 4 | 1 | 2 | 0 |
| trishul | 3 | 3 | 3 | 1 | 1 | 0 |

- Plus misses the 4 of 5 bar (Plano fails at both distances, Central Park fails at 5 km). So the full GO fails and the loops-and-plus scope-down is not available either. By the rule this is a NO-GO, stated plainly.
- Om misses its bar (2 of 5, needed 3). Trishul reaches 3 of 5 numerically.
- The PNG downgrade clause applies. The numeric pass is more generous than the eye. Examples: Boston Om passes at 5 km but is not recognisable, SF trishul at 8 km passes but reads as blocks, Plus in Boston at 8 km passes but looks like a skewed diamond. By picture, only the loop (4 of 5) and arguably cross (3 of 5, as recognisable or borderline) come close, and only Portland is clean for every shape.
- Per area, numeric passes out of 5 shapes: Portland 5, San Francisco 4, Boston 4, Central Park 3, **Plano 0**. Cul-de-sac suburbs failed every shape at both distances. That matters at product level because suburbs are where many US runners live.
- Diagnostic only, post-hoc: using a stricter Frechet of 0.05 or less (plus length ok), the counts are loop 1, plus 1, cross 1, Om 0, trishul 1 of 5 areas. Even where the shape reads well the route sits about 100 to 250 m off the ideal line.

## Per-cell metrics

Columns: length error versus target; normalised discrete Frechet and Hausdorff (divided by shape bounding box diagonal); exposed share (busy roads plus sidewalks beside them); busy road share; footway or path share; busy crossings (route passes straight through a node on a busy road without using it); U-turns (immediate reversals); retraced share of route length; Numeric (pre-registered pass); Strict (numeric plus retraced <= 10% and exposed <= 15%); Visual (my rating of the PNG at 5 km / 8 km, R recognisable, B borderline, N not recognisable). The motorway or trunk segment count is 0 in every cell by construction and asserted in code.

| Shape | Area | km | Length err | Frechet | Hausdorff | Exposed | Busy road | Footway or path | Busy crossings | U-turns | Retraced | Numeric | Strict | Visual |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| loop | Portland | 5 | +3% | 0.041 | 0.040 | 9% | 8% | 13% | 2 | 0 | 0% | pass | pass | R |
| loop | Portland | 8 | +5% | 0.035 | 0.035 | 5% | 4% | 5% | 8 | 0 | 0% | pass | pass | R |
| loop | Plano | 5 | -6% | 0.107 | 0.106 | 16% | 16% | 11% | 0 | 1 | 2% | fail | fail | N |
| loop | Plano | 8 | -3% | 0.078 | 0.078 | 8% | 5% | 14% | 6 | 0 | 0% | pass | pass | B |
| loop | San Francisco | 5 | -3% | 0.060 | 0.059 | 9% | 3% | 55% | 14 | 1 | 3% | pass | pass | R |
| loop | San Francisco | 8 | -2% | 0.062 | 0.065 | 10% | 3% | 45% | 16 | 3 | 6% | pass | pass | B |
| loop | Central Park | 5 | +4% | 0.057 | 0.057 | 23% | 1% | 74% | 16 | 0 | 0% | pass | fail | R |
| loop | Central Park | 8 | +1% | 0.033 | 0.033 | 29% | 2% | 69% | 20 | 0 | 0% | pass | fail | R |
| loop | Boston | 5 | -5% | 0.042 | 0.043 | 27% | 0% | 58% | 24 | 0 | 0% | pass | fail | B |
| loop | Boston | 8 | +6% | 0.057 | 0.056 | 19% | 0% | 67% | 25 | 1 | 2% | pass | fail | B |
| plus | Portland | 5 | -4% | 0.039 | 0.039 | 2% | 2% | 10% | 4 | 0 | 0% | pass | pass | R |
| plus | Portland | 8 | +2% | 0.041 | 0.040 | 5% | 5% | 0% | 7 | 0 | 0% | pass | pass | R |
| plus | Plano | 5 | +1% | 0.101 | 0.100 | 17% | 14% | 0% | 3 | 3 | 10% | fail | fail | B |
| plus | Plano | 8 | +5% | 0.085 | 0.085 | 7% | 4% | 1% | 4 | 1 | 4% | fail | fail | B |
| plus | San Francisco | 5 | +2% | 0.056 | 0.056 | 17% | 5% | 66% | 14 | 0 | 0% | pass | fail | B |
| plus | San Francisco | 8 | +0% | 0.043 | 0.038 | 8% | 3% | 61% | 14 | 2 | 5% | pass | pass | B |
| plus | Central Park | 5 | -1% | 0.096 | 0.100 | 11% | 0% | 86% | 2 | 1 | 5% | fail | fail | N |
| plus | Central Park | 8 | -5% | 0.039 | 0.039 | 22% | 0% | 78% | 19 | 0 | 0% | pass | fail | B |
| plus | Boston | 5 | -1% | 0.064 | 0.062 | 30% | 0% | 62% | 16 | 0 | 0% | pass | fail | B |
| plus | Boston | 8 | +1% | 0.050 | 0.037 | 23% | 0% | 60% | 36 | 0 | 2% | pass | fail | N |
| cross | Portland | 5 | -6% | 0.050 | 0.050 | 3% | 3% | 8% | 2 | 0 | 1% | pass | pass | R |
| cross | Portland | 8 | -3% | 0.043 | 0.043 | 4% | 4% | 5% | 6 | 0 | 0% | pass | pass | R |
| cross | Plano | 5 | -2% | 0.119 | 0.112 | 25% | 18% | 14% | 3 | 1 | 6% | fail | fail | N |
| cross | Plano | 8 | -3% | 0.092 | 0.080 | 19% | 9% | 6% | 4 | 3 | 7% | fail | fail | N |
| cross | San Francisco | 5 | -1% | 0.062 | 0.060 | 17% | 0% | 61% | 12 | 0 | 1% | pass | fail | B |
| cross | San Francisco | 8 | +2% | 0.037 | 0.037 | 22% | 6% | 61% | 17 | 1 | 2% | pass | fail | R |
| cross | Central Park | 5 | +3% | 0.058 | 0.057 | 11% | 0% | 84% | 3 | 0 | 2% | pass | pass | B |
| cross | Central Park | 8 | +4% | 0.047 | 0.047 | 12% | 1% | 85% | 10 | 0 | 1% | pass | pass | B |
| cross | Boston | 5 | -3% | 0.056 | 0.056 | 28% | 2% | 64% | 20 | 0 | 0% | pass | fail | N |
| cross | Boston | 8 | +4% | 0.058 | 0.059 | 32% | 0% | 54% | 40 | 0 | 0% | pass | fail | B |
| om | Portland | 5 | +3% | 0.080 | 0.062 | 15% | 15% | 0% | 2 | 0 | 3% | pass | pass | B |
| om | Portland | 8 | -4% | 0.056 | 0.050 | 6% | 6% | 5% | 5 | 0 | 1% | pass | pass | B |
| om | Plano | 5 | -2% | 0.241 | 0.123 | 13% | 5% | 37% | 0 | 1 | 12% | fail | fail | N |
| om | Plano | 8 | -1% | 0.111 | 0.097 | 16% | 8% | 25% | 1 | 5 | 14% | fail | fail | N |
| om | San Francisco | 5 | -0% | 0.098 | 0.090 | 6% | 2% | 65% | 3 | 1 | 8% | fail | fail | N |
| om | San Francisco | 8 | -1% | 0.060 | 0.056 | 15% | 3% | 69% | 25 | 1 | 1% | pass | fail | N |
| om | Central Park | 5 | -2% | 0.074 | 0.063 | 34% | 1% | 63% | 28 | 0 | 0% | pass | fail | B |
| om | Central Park | 8 | +5% | 0.050 | 0.051 | 30% | 1% | 65% | 36 | 0 | 0% | pass | fail | B |
| om | Boston | 5 | +0% | 0.076 | 0.076 | 26% | 3% | 61% | 21 | 0 | 3% | pass | fail | N |
| om | Boston | 8 | +3% | 0.087 | 0.066 | 32% | 6% | 57% | 51 | 0 | 2% | fail | fail | N |
| trishul | Portland | 5 | +1% | 0.046 | 0.047 | 3% | 3% | 0% | 5 | 0 | 0% | pass | pass | R |
| trishul | Portland | 8 | -4% | 0.043 | 0.043 | 8% | 8% | 3% | 4 | 1 | 2% | pass | pass | B |
| trishul | Plano | 5 | -0% | 0.143 | 0.130 | 24% | 9% | 28% | 2 | 2 | 13% | fail | fail | N |
| trishul | Plano | 8 | +6% | 0.121 | 0.100 | 14% | 13% | 1% | 7 | 6 | 22% | fail | fail | N |
| trishul | San Francisco | 5 | -5% | 0.078 | 0.079 | 15% | 2% | 58% | 9 | 0 | 0% | pass | pass | N |
| trishul | San Francisco | 8 | -1% | 0.054 | 0.053 | 24% | 3% | 68% | 18 | 0 | 0% | pass | fail | B |
| trishul | Central Park | 5 | -4% | 0.086 | 0.074 | 12% | 0% | 85% | 3 | 0 | 2% | fail | fail | N |
| trishul | Central Park | 8 | -0% | 0.092 | 0.052 | 17% | 2% | 82% | 13 | 1 | 3% | fail | fail | N |
| trishul | Boston | 5 | -6% | 0.072 | 0.072 | 28% | 4% | 64% | 18 | 0 | 2% | pass | fail | N |
| trishul | Boston | 8 | +4% | 0.080 | 0.059 | 35% | 4% | 55% | 48 | 0 | 1% | pass | fail | B |

## Renders

Orange dashed is the ideal shape, blue is the fitted route, green dot is the start. Grey lines are streets, green are paths, red are busy roads or sidewalks beside them. Left panel 5 km, right panel 8 km.

### loop

![Portland OR loop](out/portland-loop.png)

![Plano TX loop](out/plano-loop.png)

![San Francisco loop](out/sf-loop.png)

![Central Park NYC loop](out/centralpark-loop.png)

![Boston loop](out/boston-loop.png)


### plus

![Portland OR plus](out/portland-plus.png)

![Plano TX plus](out/plano-plus.png)

![San Francisco plus](out/sf-plus.png)

![Central Park NYC plus](out/centralpark-plus.png)

![Boston plus](out/boston-plus.png)


### cross

![Portland OR cross](out/portland-cross.png)

![Plano TX cross](out/plano-cross.png)

![San Francisco cross](out/sf-cross.png)

![Central Park NYC cross](out/centralpark-cross.png)

![Boston cross](out/boston-cross.png)


### om

![Portland OR om](out/portland-om.png)

![Plano TX om](out/plano-om.png)

![San Francisco om](out/sf-om.png)

![Central Park NYC om](out/centralpark-om.png)

![Boston om](out/boston-om.png)


### trishul

![Portland OR trishul](out/portland-trishul.png)

![Plano TX trishul](out/plano-trishul.png)

![San Francisco trishul](out/sf-trishul.png)

![Central Park NYC trishul](out/centralpark-trishul.png)

![Boston trishul](out/boston-trishul.png)


## Measurement correction (disclosed)

The fitter ranks candidates with a quick 90-point discrete Frechet. Reviewing the first numbers, several cells showed Hausdorff above Frechet (impossible for the continuous definitions), caused by sampling about 60 to 90 m apart. All reported Frechet and Hausdorff values, pass flags and counts above come from `recompute.py`, which resamples at 15 m on the saved final routes (no refit). The original coarse values are kept in `results/*.json` as `frechet_coarse_norm`. The verdict is the same under both; recount changed Om from 3 to 2 and trishul from 2 to 3 areas.

## Artifacts and caveats

- Separately mapped sidewalks are counted as footways, so "footway or path share" is not off-road. San Francisco averages 61% mostly because of sidewalk ways, Plano 14%.
- Exposure failures in Central Park (20% mean) and Boston (28%) are driven by sidewalks mapped beside busy roads, which my 22 m rule flags. Real exposure differs, and there is no signal or crossing-control data.
- Spurs of 80 m or less (waypoint snapping artefacts) are silently removed before metrics are taken. Retraced and U-turn counts are after that cleanup.
- 30 of the 50 best placements sit on the edge of the search space (translation of +/-1 km or the rotation limit). Better fits may exist farther from home, but that conflicts with a runner starting near home. This is a limit of the test, not a proof that no fit exists.
- The Om is geometry only: a thick outline of a simplified 3-form with a crescent arm, as one closed loop. The dot (bindu) is omitted because it cannot be part of one loop. Detail finer than roughly 10% of the glyph height cannot be drawn on a street grid. Treat Om with respect in any product; this spike only tests geometry.
- Elevation is not modelled (OSM has none), so San Francisco is judged on layout only. Real hills could change what is runnable.
- There are no connector legs from home to the shape start and back. A real feature has to budget them inside the planned distance.
- Single run, deterministic code, one centre point per area. Five areas is a small sample. Neighbourhoods within the same city can differ a lot.
- Overpass was unreliable during the spike (502, 504, 429), hence the tiled fetch. A shipped app cannot depend on it.
- Sample size of images: all 25 shape and area panels were viewed. Visual ratings are one person's judgement (mine), not a user study.

## Shape library extension (89 shapes, tiered rule)

Scope change after the first spike: test a much larger library so the feature could serve the whole running community. The tiered criteria were committed before the run ([GO_NO_GO_TIERED.md](GO_NO_GO_TIERED.md)).

### What was added

- `shapelib.py`: 84 new shapes as data (strokes or closed outlines in a unit box, with family, tier and path mode), plus the 5 original shapes reused from the first run without refitting (loop, plus, cross, Om, trishul). 89 in total.
- Families: basics 19, letters and numbers 38 (A to Z, 0 to 9, words RUN and 10K), nature and animals 10, sports and objects 10, cultural and religious symbols 12 (Om, trishul, Ganesh, diya, Khanda, Star of David, star and crescent, yin yang, Dharma wheel, Hamsa, peace sign, Celtic-style ring cross without knotwork). The lotus is counted under nature. Latin cross is in basics.
- **Excluded on purpose: the swastika (sacred in Hinduism and Buddhism but widely misread, a review and community risk) and any hate symbol. The whole cultural and religious set is simple geometry, my own approximation, and needs a cultural review before anything ships.**
- Path modes: closed outline (no retrace); outline (centre-line thickened to one closed ring, holes lost); stroke (centre-line strokes joined into ONE continuous closed walk: separate parts linked by straight connectors, then a minimal Euler tour doubles edges). The doubled share is the shape's inherent retrace. Auto rule for authored strokes: stroke mode if inherent retrace is at most 25% or the glyph has a hole, otherwise a thick silhouette. 20 shapes ended up as stroke, 28 as thick outline, 36 as closed outlines, plus the originals.
- Cell pass: length within 10%, dense Frechet at most 0.08, route retraced share at most 25% (new hard limit), no motorway or trunk. A shape counts in an area only if both 5 km and 8 km pass. Same fitter, same five areas, same search space as the first spike. Shape sizes are normalised by the larger bounding box side (the original five by height).

### Tier verdicts (pre-registered rule)

| Tier | Shapes | Qualifying (T1 needs 4 of 5 areas, T2 needs 3 of 5) | Share | Tier verdict |
|---|---|---|---|---|
| T1 simple | 11 | 6 (square 5; heart, rectangle, diamond, triangle, loop 4) | 55% | NO-GO (needs 75%) |
| T2 medium | 61 | 33 | 54% | NO-GO (needs 75%) |
| T3 complex | 17 | report only | n/a | see below |

By family, qualifying shapes: basics T1 6 of 11, basics T2 5 of 8, letters and numbers 17 of 36 (letters 10 of 26, digits 7 of 10), nature T2 3 of 3, sports and objects T2 4 of 6, cultural T2 4 of 8.

**Where it works is a property of the place, not just the shape.** Library cells passing at both distances, out of 89 shapes: Portland 72, San Francisco 61, Boston 61, Central Park 40, **Plano 2**. Cul-de-sac suburbs again fail almost everything. This is the strongest finding: availability of a shape depends on the user's streets, so any picker must be area-aware.

### Visual downgrade, applied

Contact sheets per tier are in `out/` (best and worst area per shape at 8 km). My rating (R recognisable in the best area and at least borderline in the worst, B recognisable only in the best area, N not recognisable even in the best area). I reviewed T1 fully, the first four T2 sheets (every shape with 3 or more areas, plus a few with 2) and the first T3 sheet. Shapes on sheets I did not open (the T2 shapes that pass in 2 or fewer areas, and the last T3 sheet) are shown as n/a and do not qualify numerically anyway.

- Numerically qualifying and visually R, the **launch-ready candidates (22)**: loop, square, rectangle, triangle, heart (T1); cross, crescent, infinity, figure eight, tree, leaf, house, lightbulb, and glyphs D, E, F, L, O, P, 0, 7, 8 (T2).
- Qualifying but not launch-ready (17): diamond, lightning, key, coffee cup, diya, Star of David, trishul, glyphs J, Q, T, Y, 1, 2, 3, 6 are only borderline in the best area (B); lotus and star and crescent look like blobs (N).
- Om does not qualify (2 of 5) and is not recognisable even in its best area. Letters are the weak spot: only 10 of 26 qualify numerically and only 6 are launch-ready (D, E, F, L, O, P), so a feature to "run your initials" would work for few people.
- The numeric 0.08 bar is generous (as in the first spike). Many passing cells look like a staircase approximation of the shape.

### T3 (report only) and recommendation

Areas passing at both distances: fish 4, Khanda 4, medal 4, cat head 4, trophy 4, bird 4, running shoe 4, paw 4, Ganesh 3, dog head 3, butterfly 2, Hamsa 2, flower 1, and **0 for RUN, bicycle, 10K and Dharma wheel**. T3 shapes are solid silhouettes, which survive the street grid best, but they read as blobs rather than as a bird or cat, and are only borderline by eye.

- Ship as showpieces if anything: running shoe, medal, trophy, paw print (silhouettes related to running, recognisable enough in good areas). Fish and bird are candidates after artwork improves.
- Cut: words (RUN, 10K: retrace over 25% and zero areas), bicycle, Dharma wheel (thin multi-stroke needing retrace beyond the limit), Ganesh (blob, and sacred imagery drawn as an outline on a map is a review risk), Hamsa, flower, butterfly, dog and cat head, Khanda (Khanda is a sacred Sikh symbol; drawn as a map outline it also needs a community review and I would not ship it without one).

### Launch shape set recommendation (post-hoc, still gated by the NO-GO verdict)

If the feature goes ahead later, launch only with: the 5 T1 launch-ready shapes (loop, square, rectangle, triangle, heart), plus crescent, infinity, figure eight, tree, leaf, house, lightbulb, cross, a handful of T3 silhouettes (running shoe, medal, trophy, paw print) and the digits 0, 7, 8 and letters D, E, F, L, O, P. Treat cross as a religious symbol pending review, along with every other cultural item. Do not offer initials, words or distances (10K) as a feature.

### What a user facing shape picker could look like

- Categories as chips: Basics, Letters and numbers, Nature, Sports, Symbols (the Symbols chip hidden until cultural review is done).
- Search box over shape names.
- **Fits near you** badge: the app runs a quick on-device fit check for the planned distance at the user's usual start point and shows only shapes whose fit score is good, greyed out with an explanation otherwise. In cul-de-sac suburbs most of the list would be greyed out, which is honest.
- A preview of the fitted route on the map before the run, with its length, and the option to rotate or slide the shape.
- Distance comes from the plan session, not the picker.

### Per-shape table (all 89 shapes)

Columns: family, tier, path mode, inherent retrace of the ideal walk, pass at both distances per area (y), area count, median dense Frechet and median route retrace at 8 km, whether the shape qualifies under its tier, and visual rating. Areas: Po Portland, Pl Plano, SF San Francisco, CP Central Park, Bo Boston.

| Shape | Family | Tier | Mode | Inherent retrace | Po | Pl | SF | CP | Bo | Areas (both km) | Median Frechet 8 km | Median retraced 8 km | Qualifies | Visual |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| arrow | basics | T1 | closed | 0% | y | - | y | - | y | 3/5 | 0.046 | 0% | no | B |
| diamond | basics | T1 | closed | 0% | y | - | y | y | y | 4/5 | 0.048 | 2% | yes | B |
| heart | basics | T1 | closed | 0% | y | - | y | y | y | 4/5 | 0.040 | 1% | yes | R |
| loop | basics | T1 | closed | 0% | y | - | y | y | y | 4/5 | 0.057 | 0% | yes | R |
| oval | basics | T1 | closed | 0% | y | - | y | - | y | 3/5 | 0.047 | 1% | no | R |
| plus | basics | T1 | closed | 0% | y | - | y | - | y | 3/5 | 0.043 | 2% | no | R |
| rectangle | basics | T1 | closed | 0% | y | - | y | y | y | 4/5 | 0.046 | 3% | yes | R |
| square | basics | T1 | closed | 0% | y | y | y | y | y | 5/5 | 0.049 | 1% | yes | R |
| star5 | basics | T1 | closed | 0% | y | - | y | - | y | 3/5 | 0.053 | 3% | no | B |
| triangle | basics | T1 | closed | 0% | y | - | y | y | y | 4/5 | 0.056 | 2% | yes | R |
| x | basics | T1 | outline | 0% | y | - | y | - | - | 2/5 | 0.060 | 1% | no | B |
| crescent | basics | T2 | closed | 0% | y | - | y | - | y | 3/5 | 0.056 | 3% | yes | R |
| cross | basics | T2 | closed | 0% | y | - | y | y | y | 4/5 | 0.047 | 1% | yes | R |
| figure8 | basics | T2 | closed | 0% | y | - | y | - | y | 3/5 | 0.063 | 1% | yes | R |
| infinity | basics | T2 | closed | 0% | y | - | y | - | y | 3/5 | 0.049 | 1% | yes | R |
| lightning | basics | T2 | closed | 0% | y | - | y | - | y | 3/5 | 0.055 | 2% | yes | B |
| spiral | basics | T2 | outline | 0% | - | - | - | - | - | 0/5 | 0.123 | 21% | no | n/a |
| wave | basics | T2 | outline | 0% | y | - | y | - | - | 2/5 | 0.062 | 1% | no | n/a |
| zigzag | basics | T2 | outline | 0% | y | - | - | y | - | 2/5 | 0.048 | 1% | no | B |
| celtic_ring_cross | cultural | T2 | stroke | 23% | y | - | - | - | - | 1/5 | 0.088 | 20% | no | n/a |
| diya | cultural | T2 | closed | 0% | y | - | y | y | y | 4/5 | 0.050 | 1% | yes | B |
| om | cultural | T2 | outline | 0% | y | - | - | y | - | 2/5 | 0.060 | 1% | no | N |
| peace | cultural | T2 | stroke | 21% | - | - | - | - | - | 0/5 | 0.122 | 16% | no | n/a |
| star_crescent | cultural | T2 | closed | 0% | y | - | - | y | y | 3/5 | 0.068 | 2% | yes | N |
| star_of_david | cultural | T2 | closed | 0% | y | - | y | y | y | 4/5 | 0.053 | 1% | yes | B |
| trishul | cultural | T2 | closed | 0% | y | - | y | - | y | 3/5 | 0.080 | 2% | yes | B |
| yin_yang | cultural | T2 | stroke | 25% | - | - | - | y | - | 1/5 | 0.110 | 26% | no | n/a |
| glyph_0 | letters and numbers | T2 | stroke | 0% | y | - | y | y | y | 4/5 | 0.050 | 0% | yes | R |
| glyph_1 | letters and numbers | T2 | outline | 0% | y | - | y | y | y | 4/5 | 0.052 | 0% | yes | B |
| glyph_2 | letters and numbers | T2 | outline | 0% | y | - | y | y | y | 4/5 | 0.057 | 1% | yes | B |
| glyph_3 | letters and numbers | T2 | outline | 0% | y | - | y | - | y | 3/5 | 0.058 | 1% | yes | B |
| glyph_4 | letters and numbers | T2 | stroke | 16% | - | - | y | - | y | 2/5 | 0.045 | 16% | no | N |
| glyph_5 | letters and numbers | T2 | outline | 0% | - | - | y | - | y | 2/5 | 0.065 | 2% | no | n/a |
| glyph_6 | letters and numbers | T2 | stroke | 23% | y | - | y | - | y | 3/5 | 0.054 | 18% | yes | B |
| glyph_7 | letters and numbers | T2 | outline | 0% | y | - | y | y | y | 4/5 | 0.051 | 0% | yes | R |
| glyph_8 | letters and numbers | T2 | stroke | 0% | y | - | y | y | y | 4/5 | 0.057 | 0% | yes | R |
| glyph_9 | letters and numbers | T2 | stroke | 23% | y | - | y | - | - | 2/5 | 0.063 | 24% | no | n/a |
| glyph_A | letters and numbers | T2 | stroke | 26% | - | - | - | - | y | 1/5 | 0.057 | 25% | no | n/a |
| glyph_B | letters and numbers | T2 | stroke | 10% | - | - | y | - | - | 1/5 | 0.058 | 9% | no | n/a |
| glyph_C | letters and numbers | T2 | outline | 0% | y | - | - | - | y | 2/5 | 0.051 | 0% | no | B |
| glyph_D | letters and numbers | T2 | stroke | 0% | y | - | y | y | y | 4/5 | 0.065 | 0% | yes | R |
| glyph_E | letters and numbers | T2 | outline | 0% | y | - | y | y | y | 4/5 | 0.063 | 3% | yes | R |
| glyph_F | letters and numbers | T2 | outline | 0% | y | - | y | y | y | 4/5 | 0.063 | 2% | yes | R |
| glyph_G | letters and numbers | T2 | outline | 0% | - | - | - | - | y | 1/5 | 0.063 | 0% | no | n/a |
| glyph_H | letters and numbers | T2 | outline | 0% | y | - | - | y | - | 2/5 | 0.055 | 3% | no | B |
| glyph_I | letters and numbers | T2 | outline | 0% | y | - | - | - | y | 2/5 | 0.063 | 0% | no | n/a |
| glyph_J | letters and numbers | T2 | outline | 0% | y | - | y | - | y | 3/5 | 0.050 | 0% | yes | B |
| glyph_K | letters and numbers | T2 | outline | 0% | y | - | - | y | - | 2/5 | 0.062 | 1% | no | n/a |
| glyph_L | letters and numbers | T2 | outline | 0% | y | - | y | - | y | 3/5 | 0.060 | 2% | yes | R |
| glyph_M | letters and numbers | T2 | outline | 0% | y | - | - | - | - | 1/5 | 0.089 | 1% | no | n/a |
| glyph_N | letters and numbers | T2 | outline | 0% | - | - | - | - | - | 0/5 | 0.067 | 1% | no | n/a |
| glyph_O | letters and numbers | T2 | stroke | 0% | y | - | y | y | y | 4/5 | 0.050 | 0% | yes | R |
| glyph_P | letters and numbers | T2 | stroke | 16% | y | y | y | y | y | 5/5 | 0.040 | 16% | yes | R |
| glyph_Q | letters and numbers | T2 | stroke | 11% | y | - | y | - | y | 3/5 | 0.060 | 9% | yes | B |
| glyph_R | letters and numbers | T2 | stroke | 26% | - | - | - | - | - | 0/5 | 0.078 | 21% | no | n/a |
| glyph_S | letters and numbers | T2 | outline | 0% | - | - | - | - | - | 0/5 | 0.076 | 1% | no | n/a |
| glyph_T | letters and numbers | T2 | outline | 0% | y | - | y | - | y | 3/5 | 0.057 | 1% | yes | B |
| glyph_U | letters and numbers | T2 | outline | 0% | y | - | - | - | - | 1/5 | 0.086 | 5% | no | n/a |
| glyph_V | letters and numbers | T2 | outline | 0% | y | - | y | - | - | 2/5 | 0.061 | 2% | no | n/a |
| glyph_W | letters and numbers | T2 | outline | 0% | y | - | - | - | - | 1/5 | 0.061 | 3% | no | n/a |
| glyph_X | letters and numbers | T2 | outline | 0% | y | - | - | - | y | 2/5 | 0.059 | 2% | no | B |
| glyph_Y | letters and numbers | T2 | outline | 0% | y | - | y | y | y | 4/5 | 0.054 | 0% | yes | B |
| glyph_Z | letters and numbers | T2 | outline | 0% | y | - | - | - | - | 1/5 | 0.064 | 4% | no | n/a |
| leaf | nature | T2 | closed | 0% | y | - | y | y | y | 4/5 | 0.039 | 0% | yes | R |
| lotus | nature | T2 | closed | 0% | y | - | y | y | y | 4/5 | 0.042 | 1% | yes | N |
| tree | nature | T2 | closed | 0% | y | - | y | - | y | 3/5 | 0.048 | 1% | yes | R |
| anchor | sports and objects | T2 | stroke | 45% | - | - | - | - | - | 0/5 | 0.109 | 31% | no | n/a |
| coffee_cup | sports and objects | T2 | closed | 0% | y | - | y | y | y | 4/5 | 0.043 | 1% | yes | B |
| dumbbell | sports and objects | T2 | closed | 0% | y | - | y | - | - | 2/5 | 0.053 | 0% | no | B |
| house | sports and objects | T2 | closed | 0% | y | - | y | y | y | 4/5 | 0.044 | 1% | yes | R |
| key | sports and objects | T2 | closed | 0% | y | - | y | - | y | 3/5 | 0.049 | 3% | yes | B |
| lightbulb | sports and objects | T2 | closed | 0% | y | - | y | y | y | 4/5 | 0.041 | 0% | yes | R |
| dharma_wheel | cultural | T3 | stroke | 21% | - | - | - | - | - | 0/5 | 0.109 | 18% | report | n/a |
| ganesh | cultural | T3 | closed | 0% | y | - | - | y | y | 3/5 | 0.049 | 0% | report | N |
| hamsa | cultural | T3 | closed | 0% | y | - | y | - | - | 2/5 | 0.063 | 10% | report | n/a |
| khanda | cultural | T3 | closed | 0% | y | - | y | y | y | 4/5 | 0.048 | 1% | report | B |
| word_10K | letters and numbers | T3 | stroke | 39% | - | - | - | - | - | 0/5 | 0.108 | 26% | report | n/a |
| word_RUN | letters and numbers | T3 | stroke | 44% | - | - | - | - | - | 0/5 | 0.082 | 35% | report | n/a |
| bird | nature | T3 | closed | 0% | y | - | y | y | y | 4/5 | 0.055 | 1% | report | B |
| butterfly | nature | T3 | closed | 0% | y | - | - | - | y | 2/5 | 0.061 | 1% | report | n/a |
| cat_head | nature | T3 | closed | 0% | y | - | y | y | y | 4/5 | 0.053 | 1% | report | B |
| dog_head | nature | T3 | closed | 0% | y | - | y | - | y | 3/5 | 0.054 | 2% | report | B |
| fish | nature | T3 | closed | 0% | y | - | y | y | y | 4/5 | 0.046 | 0% | report | B |
| flower | nature | T3 | closed | 0% | - | - | y | - | - | 1/5 | 0.061 | 2% | report | n/a |
| paw | nature | T3 | closed | 0% | y | - | y | y | y | 4/5 | 0.058 | 2% | report | B |
| bicycle | sports and objects | T3 | stroke | 20% | - | - | - | - | - | 0/5 | 0.084 | 13% | report | n/a |
| medal | sports and objects | T3 | closed | 0% | y | - | y | y | y | 4/5 | 0.050 | 1% | report | B |
| running_shoe | sports and objects | T3 | closed | 0% | y | - | y | y | y | 4/5 | 0.056 | 1% | report | B |
| trophy | sports and objects | T3 | closed | 0% | y | - | y | y | y | 4/5 | 0.054 | 1% | report | B |

### Library caveats

- The shapes are my own simple approximations, drawn quickly, not artwork. Better artwork could change the rating of specific shapes either way.
- The visual ratings are one reviewer's judgement from contact sheets, not a user study.
- Thick-outline silhouettes lose holes, so the auto rule keeps glyphs with holes (O, D, 0, 8 and similar) as strokes. The mode chosen for each shape is in the table.
- Pass rate is dominated by the area. Five areas and one centre point each is a small sample.
- Library results use the same fitter. The coarse candidate ranking is used for selection and the dense Frechet for reporting, as in the corrected first spike.

## Production notes

**Routing engine.** MKDirections per segment would be infeasible for the search. One fit here routes about 35 legs per candidate, with 30 candidates and up to 4 scale iterations each, so up to about 4,000 leg routes per fit. Apple documents only that [MapKit requests are rate limited](https://developer.apple.com/documentation/mapkit/mkerror/code/loadingthrottled) (the page itself would not load for me) and a [forum answer](https://developer.apple.com/forums/thread/786947) describes limits as "at user speed" with no numbers. So candidate search needs an on-device graph. MKDirections could at most route the legs of the one chosen placement (about 35 requests) and would not honour the shape-guided cost, so it would not follow the shape.

**On-device graph.** The graphs here are 24k to 78k nodes for a 6 km square. Python needed a median of 2.2 s and at most 5.8 s per cell for 30 candidates. A Swift port should be faster, but I did not measure it. Region data would have to be bundled or downloaded, or fetched at run time. Fetching from Overpass at run time sends the user's approximate location to a third party, which conflicts with the app's private, no-account stance, and bundling extracts adds app size.

**OpenStreetMap licence.** Bundling or distributing OSM-derived data needs the attribution "(c) OpenStreetMap contributors", and a distributed derived routing database falls under ODbL share-alike (derived database shared under the same licence). See [openstreetmap.org/copyright](https://www.openstreetmap.org/copyright). I read only a summary, not the ODbL text.

**Apple Maps terms.** From the Apple Developer Program License Agreement, Attachment 6, as a subagent read it (summary extraction, not verbatim, verify against [the agreement](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/)): map data may be shown only on an Apple map, may not be used for a "secondary or derived database" or to create another mapping service, and may not be cached, pre-fetched or stored beyond temporary use. I found no wording about overlaying routes not computed by Apple. A route from your own OSM graph drawn as a polyline on MapKit appears allowed, as long as the Apple map stays visible and no Apple route data is stored. The Apple Maps terms page returned 404. Unverified, needs a lawyer or Apple confirmation.

**Watch constraint (WorkoutKit).** I found no route, GPX, waypoint or navigation type in WorkoutKit. The reference pages for `CustomWorkout`, `WorkoutPlan` and `WorkoutScheduler` loaded only as titles in my fetch, so this is an absence of evidence, not a quoted negative. What I could read: the [watchOS 27 What's new](https://developer.apple.com/watchos/whats-new/) page and the [WWDC26 session 207](https://developer.apple.com/videos/play/wwdc2026/207/) transcript cover workout zones with no route or navigation item. [WWDC25 session 334](https://developer.apple.com/videos/play/wwdc2025/334/) shows MapKit routes and overlays on Watch for apps, and "use an HKWorkoutRouteBuilder to add location data throughout the workout" (recording a route, not following one). Working conclusion: a TriSpike custom workout pushed to the stock Workout app cannot carry a route. Route following would have to happen on the iPhone (MapKit view) or in a separate watchOS app with a live workout session, which is a larger scope than TriSpike's stock-Workout design. Verify in the Xcode 27 documentation before committing to this.

## Recommendation (post-hoc, outside the pre-registered rule)

The library run strengthens, not weakens, the first conclusion: a shape feature is a per-area capability, so it needs an on-device fit check and a curated shape set, not a big library. Details in the library section above.

- **Do not build the Art run shape feature for 1.2.** The pre-registered verdict is NO-GO, and the visual check agrees. The biggest product risk is not Om or trishul but that suburbs (Plano) failed every shape, and the Watch cannot follow a route in the stock Workout app.
- If there is appetite for something cheap in 1.2 (label this clearly as post-hoc): an **optional "loop of the planned distance" on easy days**, shown as a map preview, with no shape theme, preferring quiet streets and paths. The loop was the most robust shape (numeric pass in 4 of 5 areas, 5 of 5 at either distance), it is useful as plain route suggestion, and it needs the on-device graph but not art fidelity. It would be iPhone only, with route sharing via the existing Health to Strava path, and it would not work well in cul-de-sac suburbs.
- Keep plus and cross as a possible later experiment limited to regular-grid cities (Portland scored well, San Francisco and Boston were borderline). Gate by an up-front fit check: show only when a candidate fit scores well (Frechet at most 0.05 and recognisable), otherwise hide the option.
- Needed before any 1.3 revisit: a measured Swift prototype of the fitter on device, a legal read on the Apple Maps and ODbL points above, user testing of recognisability (whether runners care), and a better shape-aware router (for example map matching, or letting the user draw a shape).

## Files

- `GO_NO_GO.md` criteria, committed before the first result.
- `fetch.py`, `artrun.py`, `run.py`, `recompute.py`, `shapelib.py`, `run_lib.py`, `lib_report.py` code. `.venv/` and `.cache/` are gitignored.
- `results/*.json` per-area results (with coordinates), `results/summary.json`, `results/table.md`, `results/visual_ratings.json`.
- `out/*.png` the 25 renders for the first five shapes, `out/library-shapes.png` (all 89 shape outlines) and `out/sheet-T*-*.png` contact sheets per tier. `results/lib-*.json`, `lib-summary.json`, `lib-table.md`, `lib_visual.json` library results.

To reproduce: create a venv, install numpy scipy shapely networkx matplotlib, then `python fetch.py`, `python run.py`, `python recompute.py`, `python run_lib.py`, `python lib_report.py`.
