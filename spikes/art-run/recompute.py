"""Recompute Frechet and Hausdorff on the saved final routes with dense (about 15 m) sampling,
re-evaluate pass flags, rewrite results/*.json and re-render the PNGs. No refit.

The fitter ranked candidates with a coarse 90 point Frechet; this is the reported metric.
"""
import json
from pathlib import Path

import numpy as np
from shapely.geometry import LineString

import fetch
from artrun import Graph, _dfrechet, _polyline_resample
from run import RES, OUT, passes, render

SPACING = 15.0


def _j(o):
    return o.item() if hasattr(o, "item") else str(o)


def dense(P, closed):
    if closed:
        P = np.vstack([P, P[:1]])
    L = float(np.hypot(*np.diff(P, axis=0).T).sum())
    return _polyline_resample(P, max(60, int(L / SPACING)))


for key, a in fetch.AREAS.items():
    rows = json.loads((RES / f"{key}.json").read_text())
    g = Graph(fetch.fetch(key), a["lat"], a["lon"])
    for m in rows:
        P, R = np.array(m["shape_xy"]), np.array(m["route_xy"])
        S = dense(P, True)
        Rd = _polyline_resample(R, len(S))
        diag = m["shape_diag_m"]
        fr = _dfrechet(S, Rd)
        hd = LineString(S).hausdorff_distance(LineString(_polyline_resample(R, max(60, int(np.hypot(*np.diff(R, axis=0).T).sum() / SPACING)))))
        m["frechet_coarse_norm"] = m["frechet_norm"]
        m["frechet_norm"], m["frechet_m"], m["hausdorff_norm"] = fr / diag, fr, hd / diag
        m["pass"], m["runnable"] = passes(m)
        assert m["hausdorff_norm"] <= m["frechet_norm"] + 0.004, (key, m["shape"], m["target_m"])
    (RES / f"{key}.json").write_text(json.dumps(rows, default=_j))
    for shape in dict.fromkeys(r["shape"] for r in rows):
        cells = [r for r in rows if r["shape"] == shape]
        render(a["name"], shape, g, cells, OUT / f"{key}-{shape}.png")
    print(key, "done", flush=True)

summary = []
for key in fetch.AREAS:
    for x in json.loads((RES / f"{key}.json").read_text()):
        x["area"] = key
        x.pop("route_xy", None); x.pop("shape_xy", None)
        summary.append(x)
(RES / "summary.json").write_text(json.dumps(summary, indent=1, default=_j))
