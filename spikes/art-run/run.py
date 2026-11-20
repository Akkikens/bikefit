"""Driver: fit every shape in every area at 5 km and 8 km, write results JSON and PNGs.

usage: python run.py [area ...]      (default: all areas)
       python run.py --report        (aggregate results/*.json into results/summary.json)
"""
import json
import sys
import time
from multiprocessing import Pool
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

import fetch
from artrun import Fitter, Graph, SHAPES, unit_shape, transform

ROOT = Path(__file__).parent
OUT = ROOT / "out"
RES = ROOT / "results"
TARGETS = [5000.0, 8000.0]


def render(area_name, shape, graph, cells, path):
    fig, axes = plt.subplots(1, 2, figsize=(12, 6.2))
    for ax, c in zip(axes, cells):
        P, xy = np.array(c["shape_xy"]), np.array(c["route_xy"])
        lo = np.minimum(P.min(0), xy.min(0))
        hi = np.maximum(P.max(0), xy.max(0))
        pad = 0.06 * float(np.max(hi - lo))
        lo, hi = lo - pad, hi + pad
        g = graph
        inb = ((g.pm >= lo) & (g.pm <= hi)).all(1)
        for mask, col, lw in ((inb & ~g.exposed & ~g.pathlike, "#c9ccd1", 0.7),
                              (inb & g.pathlike, "#a8d5ba", 0.9),
                              (inb & g.exposed, "#e0b0a0", 1.0)):
            segs = np.stack([g.p0[mask], g.p1[mask]], 1)
            from matplotlib.collections import LineCollection
            ax.add_collection(LineCollection(segs, colors=col, linewidths=lw, zorder=1))
        Pc = np.vstack([P, P[:1]])
        ax.plot(Pc[:, 0], Pc[:, 1], color="#f08c00", lw=2.0, ls="--", zorder=3, label="shape")
        ax.plot(xy[:, 0], xy[:, 1], color="#1c4fd8", lw=2.4, alpha=0.9, zorder=4, label="route")
        ax.plot(*xy[0], "o", color="#2b9348", ms=8, zorder=5)
        ax.set_xlim(lo[0], hi[0]); ax.set_ylim(lo[1], hi[1]); ax.set_aspect("equal")
        ax.set_xticks([]); ax.set_yticks([])
        ok = "PASS" if c["pass"] else "fail"
        ax.set_title(f"{c['target_m']/1000:.0f} km target: route {c['route_len_m']/1000:.2f} km ({c['len_err']*100:+.0f}%)  "
                     f"Frechet {c['frechet_norm']:.3f}  [{ok}]\n"
                     f"busy share {c['busy_road_share']*100:.0f}%  exposed {c['exposed_share']*100:.0f}%  "
                     f"retraced {c['retraced_share']*100:.0f}%  U-turns {c['uturns']}  busy crossings {c['busy_crossings']}",
                     fontsize=9)
    axes[0].legend(loc="lower left", fontsize=8)
    fig.suptitle(f"{area_name}: {shape}   (grey: streets, green: paths, red: busy roads or sidewalks beside them)", fontsize=10)
    fig.tight_layout()
    fig.savefig(path, dpi=85)
    plt.close(fig)


def passes(m):
    ok_len = abs(m["len_err"]) <= 0.10
    ok_fid = m["frechet_norm"] <= 0.08
    clean = m["motorway_trunk_segments"] == 0
    runnable = ok_len and ok_fid and clean and m["retraced_share"] <= 0.10 and m["exposed_share"] <= 0.15
    return ok_len and ok_fid and clean, runnable


def do_area(key):
    t0 = time.time()
    a = fetch.AREAS[key]
    osm = fetch.fetch(key)
    g = Graph(osm, a["lat"], a["lon"])
    fit = Fitter(g)
    rows = []
    OUT.mkdir(exist_ok=True); RES.mkdir(exist_ok=True)
    for shape in SHAPES:
        cells = []
        for target in TARGETS:
            ts = time.time()
            best = fit.fit(shape, target)
            if best is None:
                cells.append(dict(shape=shape, target_m=target, failed=True))
                continue
            sco, m, seq, P, par = best
            p, r = passes(m)
            m.update(shape=shape, area=key, target_m=target, **par, **{"pass": p, "runnable": r},
                     runtime_s=time.time() - ts, nodes=int(g.n), edges=int(len(g.eu)),
                     route_xy=g.xy[seq].round(1).tolist(), shape_xy=P.round(1).tolist())
            cells.append(m)
        good = [c for c in cells if not c.get("failed")]
        if len(good) == 2:
            render(a["name"], shape, g, good, OUT / f"{key}-{shape}.png")
        rows.extend(cells)
        print(f"[{key}] {shape}: " + ", ".join(
            f"{c['target_m']/1000:.0f}km F={c['frechet_norm']:.3f} L={c['len_err']*100:+.0f}% {'PASS' if c['pass'] else 'fail'}"
            for c in good), f"({time.time()-t0:.0f}s)", flush=True)
    (RES / f"{key}.json").write_text(json.dumps(rows, default=lambda o: o.item() if hasattr(o, "item") else str(o)))
    return key


if __name__ == "__main__":
    args = sys.argv[1:]
    keys = [k for k in args if not k.startswith("-")] or list(fetch.AREAS)
    if "--serial" in args:
        for k in keys:
            do_area(k)
    else:
        with Pool(min(len(keys), 5)) as p:
            p.map(do_area, keys)
