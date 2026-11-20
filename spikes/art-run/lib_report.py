"""Aggregate library results: per-shape table, tier verdicts, contact sheets per tier."""
import json
import statistics as st
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

import fetch
import shapelib
from run_lib import passes

ROOT = Path(__file__).parent
RES, OUT, CACHE = ROOT / "results", ROOT / "out", ROOT / ".cache"
AREAS = list(fetch.AREAS)
ABBR = dict(portland="Po", plano="Pl", sf="SF", centralpark="CP", boston="Bo")
NEED = {"T1": 4, "T2": 3, "T3": None}
OLD = {"loop": ("basics", "T1", "closed"), "plus": ("basics", "T1", "closed"), "cross": ("basics", "T2", "closed"),
       "om": ("cultural", "T2", "outline"), "trishul": ("cultural", "T2", "closed")}

rows, coords = [], {}
for a in AREAS:
    for r in json.loads((RES / f"lib-{a}.json").read_text()):
        rows.append(r)
    coords.update({f"{a}|{k}": v for k, v in json.loads((CACHE / f"lib-coords-{a}.json").read_text()).items()})
    for r in json.loads((RES / f"{a}.json").read_text()):  # the five original shapes, already run
        fam, tier, mode = OLD[r["shape"]]
        coords[f"{a}|{r['shape']}|{int(r['target_m'])}"] = dict(route=r.pop("route_xy"), shape=r.pop("shape_xy"))
        r.update(area=a, tier=tier, family=fam, mode=mode, inherent_retrace=0.0, connector_share=0.0, holes_lost=False)
        r["pass"] = passes(r)
        rows.append(r)

shapes = {}
for r in rows:
    shapes.setdefault(r["shape"], []).append(r)
tbl = []
for name, rs in shapes.items():
    ok = [r for r in rs if not r.get("failed")]
    per_area = {a: all(x["pass"] for x in ok if x["area"] == a) and sum(1 for x in ok if x["area"] == a) == 2 for a in AREAS}
    k = sum(per_area.values())
    tier = rs[0]["tier"]
    r8 = [x for x in ok if x["target_m"] == 8000]
    tbl.append(dict(shape=name, family=rs[0]["family"], tier=tier, mode=rs[0]["mode"], inherent=rs[0]["inherent_retrace"],
                    holes_lost=rs[0]["holes_lost"], areas=k, per_area=per_area,
                    med_f8=st.median(x["frechet_norm"] for x in r8), med_ret8=st.median(x["retraced_share"] for x in r8),
                    either=sum(any(x["pass"] for x in ok if x["area"] == a) for a in AREAS),
                    qualifies=(NEED[tier] is not None and k >= NEED[tier])))
json.dump(tbl, open(RES / "lib-summary.json", "w"), indent=1, default=lambda o: o.item() if hasattr(o, "item") else str(o))

# tier verdicts
for t in ("T1", "T2", "T3"):
    ts = [x for x in tbl if x["tier"] == t]
    q = sum(x["qualifies"] for x in ts)
    print(t, len(ts), "shapes; qualifying", q, f"({q/len(ts)*100:.0f}%)" if NEED[t] else "(report only)")
    for fam in sorted({x["family"] for x in ts}):
        fs = [x for x in ts if x["family"] == fam]
        print("   ", fam, len(fs), "qualify", sum(x["qualifies"] for x in fs))
print("area totals (cells passing both distances over all library shapes):",
      {a: sum(x["per_area"][a] for x in tbl) for a in AREAS}, "of", len(tbl))

# contact sheets: best and worst area at 8 km for each shape, 12 shapes per page
def tile(ax, name, area, fm, count, label):
    c = coords[f"{area}|{name}|8000"]
    P, R = np.array(c["shape"]), np.array(c["route"])
    Pc = np.vstack([P, P[:1]])
    ax.plot(Pc[:, 0], Pc[:, 1], color="#f08c00", lw=1.0, ls="--")
    ax.plot(R[:, 0], R[:, 1], color="#1c4fd8", lw=1.3)
    ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
    for s in ax.spines.values():
        s.set_color("#bbb")
    ax.set_title(f"{label} {ABBR[area]} F={fm:.3f}", fontsize=6.5, pad=2)


PER = 10
for t in ("T1", "T2", "T3"):
    ts = sorted([x for x in tbl if x["tier"] == t], key=lambda x: (-x["areas"], x["med_f8"]))
    for pg in range(0, len(ts), PER):
        chunk = ts[pg:pg + PER]
        fig, axs = plt.subplots(len(chunk), 2, figsize=(5.2, 2.5 * len(chunk) / 1.6))
        axs = np.atleast_2d(axs)
        for i, x in enumerate(chunk):
            cells = {a: next(r for r in shapes[x["shape"]] if r["area"] == a and r["target_m"] == 8000 and not r.get("failed")) for a in AREAS}
            best = min(AREAS, key=lambda a: cells[a]["frechet_norm"])
            worst = max(AREAS, key=lambda a: cells[a]["frechet_norm"])
            tile(axs[i, 0], x["shape"], best, cells[best]["frechet_norm"], x["areas"], f"{x['shape']} {x['areas']}/5 best")
            tile(axs[i, 1], x["shape"], worst, cells[worst]["frechet_norm"], x["areas"], "worst")
        fig.suptitle(f"{t} at 8 km: orange dashed shape, blue fitted route (left best area, right worst area)", fontsize=8)
        fig.tight_layout()
        fig.savefig(OUT / f"sheet-{t}-{pg // PER + 1}.png", dpi=95)
        plt.close(fig)
print("sheets:", sorted(p.name for p in OUT.glob("sheet-*.png")))

vis_f = RES / "lib_visual.json"
vis = json.loads(vis_f.read_text()) if vis_f.exists() else {}
L = ["| Shape | Family | Tier | Mode | Inherent retrace | Po | Pl | SF | CP | Bo | Areas (both km) | Median Frechet 8 km | Median retraced 8 km | Qualifies | Visual |",
     "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
for x in sorted(tbl, key=lambda x: (x["tier"], x["family"], x["shape"])):
    pa = x["per_area"]
    L.append(f"| {x['shape']} | {x['family']} | {x['tier']} | {x['mode']}{' (hole lost)' if x['holes_lost'] else ''} | {x['inherent']*100:.0f}% | "
             + " | ".join("y" if pa[a] else "-" for a in AREAS)
             + f" | {x['areas']}/5 | {x['med_f8']:.3f} | {x['med_ret8']*100:.0f}% | {('yes' if x['qualifies'] else 'no') if NEED[x['tier']] else 'report'} | {vis.get(x['shape'], 'n/a')} |")
(RES / "lib-table.md").write_text("\n".join(L) + "\n")
