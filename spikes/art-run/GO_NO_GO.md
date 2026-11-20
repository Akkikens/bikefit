# Art run spike: go/no-go criteria (written before any run)

This file was committed before the first routing result existed. The thresholds below were not tuned after seeing results.

## Setup that the criteria assume

- Five US areas: Portland OR (regular grid), Plano TX (suburban cul-de-sacs), San Francisco (hilly, irregular), Central Park NYC (park heavy), Boston (dense old city).
- Five shapes: loop (circle), plus, cross (Latin), Om (single stroke, simplified), trishul (trident outline).
- Two target distances: 5 km and 8 km.
- The fitter may translate the shape within about 1 km of the area centre (a runner starts near home), rotate it, and scale it (scale is solved so the route length hits the target).
- Walkable graph: no motorway, trunk or their links. Primary roads only when tagged with a sidewalk. No steps, driveways or parking aisles. Footway, path, pedestrian, cycleway, track, residential, living street, service and unclassified are preferred. Busy roads (secondary, tertiary, primary) are allowed but cost more.

## Per cell (shape x area x distance) definitions

- Length ok: route length within +/-10% of the target distance.
- Fidelity good: discrete Frechet distance between the shape and the route portion that follows the shape, divided by the shape bounding box diagonal, is at most 0.08. For a 2.5 km wide shape this is about 200 m, roughly one to one and a half city blocks. Hausdorff is reported too (it is always at most Frechet).
- Clean: no motorway or trunk segment in the route (true by construction, asserted in code).
- Cell passes (the user criterion): Length ok AND Fidelity good AND Clean.
- Cell is runnable (stricter, reported separately): passes AND retraced share of route length is at most 10% AND share of route on busy roads (secondary, primary, tertiary) is at most 15%.

## Per area per shape

An area counts for a shape only if BOTH the 5 km cell and the 8 km cell pass. An "either distance" count is reported as a secondary number only.

## Verdict

- GO for the full set: loop AND plus count in at least 4 of 5 areas, AND Om AND trishul count in at least 3 of 5 areas.
- Otherwise: NO-GO for the full set. If loop and plus both reach at least 4 of 5, recommend scoping down to loops and plus (and cross if it reaches 4 of 5 too). If not even that, NO-GO.
- Inspection of the PNGs is a sanity check on top of the numbers. If the numbers pass but the picture is not recognisable, that is reported as a caveat, and the verdict is downgraded.

## Known simplifications (stated up front)

- Elevation is not modelled (OSM has none), so hilly San Francisco is judged on layout only.
- Connector legs from home to the shape start and back are not modelled. The shape start is the run start.
- Open shapes (Om) include a closing leg from the end of the stroke back to its start, counted in route length but not in fidelity.
- Crossing counts use OSM topology, not signal data.
