"""Fit every shape in the library in every area at 5 and 8 km.

usage: python run_lib.py [area ...]   (default: all areas, one process per area)
Metrics go to results/lib-<area>.json; coordinates (for contact sheets) to .cache/lib-coords-<area>.json.
Frechet and Hausdorff are the dense (15 m) versions, as in recompute.py.
"""
import json
import sys
import time
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from shapely.geometry import LineString

import fetch
import shapelib
from artrun import Fitter, Graph, _dfrechet, _polyline_resample

ROOT = Path(__file__).parent
RES = ROOT / "results"
CACHE = ROOT / ".cache"
TARGETS = [5000.0, 8000.0]
SPACING = 15.0


def _j(o):
    return o.item() if hasattr(o, "item") else str(o)


def dense_metrics(m, P, xy):
    Q = np.vstack([P, P[:1]])
    L = float(np.hypot(*np.diff(Q, axis=0).T).sum())
    S = _polyline_resample(Q, max(60, int(L / SPACING)))
    R = _polyline_resample(xy, len(S))
    fr = _dfrechet(S, R)
    Rl = float(np.hypot(*np.diff(xy, axis=0).T).sum())
    hd = LineString(S).hausdorff_distance(LineString(_polyline_resample(xy, max(60, int(Rl / SPACING)))))
    m["frechet_coarse_norm"] = m["frechet_norm"]
    m["frechet_norm"], m["frechet_m"], m["hausdorff_norm"] = fr / m["shape_diag_m"], fr, hd / m["shape_diag_m"]


def passes(m):
    ok_len = abs(m["len_err"]) <= 0.10
    ok_fid = m["frechet_norm"] <= 0.08
    ok_ret = m["retraced_share"] <= 0.25
    clean = m["motorway_trunk_segments"] == 0
    return bool(ok_len and ok_fid and ok_ret and clean)


def do_area(key):
    t0 = time.time()
    a = fetch.AREAS[key]
    g = Graph(fetch.fetch(key), a["lat"], a["lon"])
    fit = Fitter(g)
    rows, coords = [], {}
    for name in shapelib.LIB:
        info = shapelib.resolve(name)
        for target in TARGETS:
            ts = time.time()
            try:
                best = fit.fit(name, target)
            except Exception as ex:  # noqa: BLE001
                best = None
                print(f"[{key}] {name} {target}: error {ex}", flush=True)
            if best is None:
                rows.append(dict(shape=name, area=key, target_m=target, failed=True, tier=info["tier"], family=info["family"]))
                continue
            _, m, seq, P, par = best
            xy = g.xy[seq]
            dense_metrics(m, P, xy)
            m.update(shape=name, area=key, target_m=target, tier=info["tier"], family=info["family"], mode=info["mode"],
                     inherent_retrace=info["inherent_retrace"], connector_share=info["connector_share"],
                     holes_lost=info["holes_lost"], **par, runtime_s=time.time() - ts)
            m["pass"] = passes(m)
            rows.append(m)
            coords[f"{name}|{int(target)}"] = dict(route=xy.round(0).tolist(), shape=P.round(0).tolist())
        done = [r for r in rows if r["shape"] == name and not r.get("failed")]
        print(f"[{key}] {name} ({info['tier']},{info['mode']}): " + ", ".join(
            f"{r['target_m']/1000:.0f}km F={r['frechet_norm']:.3f} L={r['len_err']*100:+.0f}% R={r['retraced_share']*100:.0f}% {'PASS' if r['pass'] else 'fail'}"
            for r in done) + f" ({time.time()-t0:.0f}s)", flush=True)
        RES.mkdir(exist_ok=True)
        (RES / f"lib-{key}.json").write_text(json.dumps(rows, default=_j))
        (CACHE / f"lib-coords-{key}.json").write_text(json.dumps(coords))
    return key


if __name__ == "__main__":
    keys = [k for k in sys.argv[1:] if not k.startswith("-")] or list(fetch.AREAS)
    with Pool(min(len(keys), 5)) as p:
        p.map(do_area, keys)
