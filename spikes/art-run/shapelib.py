"""Shape library as data: strokes or closed outlines in a unit box, with family, tier and path mode.

Modes
  closed   a single closed outline (no retrace)
  stroke   centre-line strokes joined into ONE closed walk (connectors between separate parts,
           minimal Euler tour doubles edges; the doubled share is the inherent retrace)
  outline  centre-line buffered into one closed outer ring (silhouette, holes are lost)
Auto rule for authored strokes: stroke mode if inherent retrace <= 25% or the glyph has a hole,
otherwise outline mode (documented in RESULTS).

Excluded on purpose: swastika and any hate symbol. Cultural and religious shapes need review.
"""
import math

import networkx as nx
import numpy as np
from scipy.spatial import cKDTree
from shapely.geometry import LineString, Polygon
from shapely.ops import unary_union

# ------------------------------------------------------------------ primitives

def arc(cx, cy, rx, ry, a0, a1, n=24):
    t = np.radians(np.linspace(a0, a1, n))
    return np.c_[cx + rx * np.cos(t), cy + ry * np.sin(t)]


def circ(cx, cy, r, n=40):
    c = arc(cx, cy, r, r, 0, 360, n + 1)
    c[-1] = c[0]
    return c


def ell(cx, cy, rx, ry, n=40):
    return Polygon(arc(cx, cy, rx, ry, 0, 360, n + 1)[:-1])


def rect(x0, y0, x1, y1):
    return Polygon([(x0, y0), (x1, y0), (x1, y1), (x0, y1)])


def poly(pts):
    return Polygon(pts)


def buf(pts, w):
    return LineString(pts).buffer(w / 2, cap_style=1)


def sil(*g):
    u = unary_union(list(g))
    if u.geom_type == "MultiPolygon":
        u = max(u.geoms, key=lambda x: x.area)
    return np.array(u.simplify(0.004).exterior.coords)[:-1]


def lens(cx, cy, L, W, a=0):
    """Pointed leaf shape (two arcs) of length L, width W, rotated a degrees, centred at cx, cy."""
    s = np.linspace(-1, 1, 25)
    top = np.c_[s * L / 2, (W / 2) * (1 - s ** 2)]
    bot = np.c_[s[::-1] * L / 2, -(W / 2) * (1 - s[::-1] ** 2)]
    P = np.vstack([top, bot[1:-1]])
    c, sn = math.cos(math.radians(a)), math.sin(math.radians(a))
    return Polygon(P @ np.array([[c, -sn], [sn, c]]).T + [cx, cy])


def _norm(P):
    lo, hi = P.min(0), P.max(0)
    return (P - (lo + hi) / 2) / float(max(hi - lo))


def _resample_closed(P, n):
    Q = np.vstack([P, P[0]])
    seg = np.hypot(*np.diff(Q, axis=0).T)
    c = np.r_[0, np.cumsum(seg)]
    t = np.linspace(0, c[-1], n, endpoint=False)
    return np.c_[np.interp(t, c, Q[:, 0]), np.interp(t, c, Q[:, 1])]


# ------------------------------------------------------------------ strokes to one closed walk

def walk(strokes, spacing=0.02):
    """Return (closed polyline, inherent_retrace_share, connector_share, n_components)."""
    u = unary_union([LineString(s) for s in strokes])
    geoms = list(u.geoms) if hasattr(u, "geoms") else [u]
    G = nx.Graph()
    xy = {}
    key = lambda p: (round(float(p[0]), 4), round(float(p[1]), 4))

    def add_line(coords, kind):
        coords = np.asarray(coords)
        seg = np.hypot(*np.diff(coords, axis=0).T)
        L = float(seg.sum())
        if L < 1e-9:
            return
        n = max(1, int(round(L / spacing)))
        c = np.r_[0, np.cumsum(seg)]
        t = np.linspace(0, L, n + 1)
        pts = np.c_[np.interp(t, c, coords[:, 0]), np.interp(t, c, coords[:, 1])]
        ks = [key(p) for p in pts]
        ks[0], ks[-1] = key(coords[0]), key(coords[-1])
        pts[0], pts[-1] = coords[0], coords[-1]
        for k, p in zip(ks, pts):
            xy.setdefault(k, p)
        for a, b in zip(ks[:-1], ks[1:]):
            if a != b and not G.has_edge(a, b):
                G.add_edge(a, b, length=float(np.hypot(*(xy[a] - xy[b]))), kind=kind)

    for g in geoms:
        add_line(np.array(g.coords), "stroke")
    comps = [list(c) for c in nx.connected_components(G)]
    n_comp = len(comps)
    while len(comps) > 1:  # link components with straight connectors, nearest pair first
        a = comps[0]
        best = None
        for j in range(1, len(comps)):
            tb = cKDTree(np.array([xy[k] for k in comps[j]]))
            d, i = tb.query(np.array([xy[k] for k in a]))
            m = int(np.argmin(d))
            if best is None or d[m] < best[0]:
                best = (d[m], a[m], comps[j][int(i[m])], j)
        _, ka, kb, j = best
        add_line(np.array([xy[ka], xy[kb]]), "connector")
        comps[0] = a + comps[j]
        del comps[j]
    total = sum(d["length"] for *_, d in G.edges(data=True))
    conn = sum(d["length"] for *_, d in G.edges(data=True) if d["kind"] == "connector")
    odd = [n for n in G if G.degree(n) % 2]
    H = nx.MultiGraph()
    H.add_edges_from((a, b, {"length": d["length"]}) for a, b, d in G.edges(data=True))
    dup = 0.0
    if odd:
        dist = {o: nx.single_source_dijkstra(G, o, weight="length") for o in odd}
        K = nx.Graph()
        for i, a in enumerate(odd):
            for b in odd[i + 1:]:
                K.add_edge(a, b, weight=-dist[a][0][b])
        for a, b in nx.max_weight_matching(K, maxcardinality=True):
            path = dist[a][1][b]
            for p, q in zip(path[:-1], path[1:]):
                H.add_edge(p, q, length=G[p][q]["length"])
                dup += G[p][q]["length"]
    start = min(H.nodes, key=lambda k: (xy[k][1], xy[k][0]))
    seq = [start] + [v for _, v in nx.eulerian_circuit(H, source=start)]
    P = np.array([xy[k] for k in seq[:-1]])
    return P, dup / (total + dup), conn / (total + dup), n_comp


def has_hole(strokes, w=0.12):
    u = unary_union([LineString(s).buffer(w / 2) for s in strokes])
    gs = list(u.geoms) if hasattr(u, "geoms") else [u]
    return any(Polygon(i).area > 0.004 for g in gs for i in g.interiors)


# ------------------------------------------------------------------ the library

LIB = {}
ROT = {"none": [0], "up": list(range(-18, 19, 6)), "free": list(range(-30, 31, 6))}


def reg(name, family, tier, mode, data, rot="up", w=0.1):
    LIB[name] = dict(family=family, tier=tier, mode=mode, data=data, rot=rot, w=w)


def closed(name, family, tier, pts, rot="up"):
    reg(name, family, tier, "closed", np.array(pts, float), rot)


def strokes(name, family, tier, S, rot="up", w=0.11, force=None):
    reg(name, family, tier, force or "auto", [np.array(s, float) for s in S], rot, w)


# basics
closed("oval", "basics", "T1", arc(0.5, 0.5, 0.35, 0.5, 0, 360, 97)[:-1], "free")
closed("square", "basics", "T1", [(0, 0), (1, 0), (1, 1), (0, 1)], "free")
closed("rectangle", "basics", "T1", [(0, 0), (1, 0), (1, 0.55), (0, 0.55)], "free")
closed("triangle", "basics", "T1", [(0, 0), (1, 0), (0.5, 0.9)], "free")
closed("diamond", "basics", "T1", [(0.5, 0), (0.8, 0.5), (0.5, 1), (0.2, 0.5)], "free")
closed("star5", "basics", "T1", [(0.5 * (0.45 if k % 2 else 1) * math.cos(math.radians(90 + 36 * k)),
                                   0.5 * (0.45 if k % 2 else 1) * math.sin(math.radians(90 + 36 * k))) for k in range(10)])
_t = np.linspace(0, 2 * math.pi, 80, endpoint=False)
closed("heart", "basics", "T1", np.c_[16 * np.sin(_t) ** 3, 13 * np.cos(_t) - 5 * np.cos(2 * _t) - 2 * np.cos(3 * _t) - np.cos(4 * _t)])
closed("arrow", "basics", "T1", [(0.5, 1), (1, 0.5), (0.7, 0.5), (0.7, 0), (0.3, 0), (0.3, 0.5), (0, 0.5)])
reg("x", "basics", "T1", "outline", [np.array([(0, 0), (1, 1)]), np.array([(0, 1), (1, 0)])], "free", 0.14)
closed("lightning", "basics", "T2", [(0.45, 1), (0.1, 0.45), (0.4, 0.45), (0.3, 0), (0.9, 0.6), (0.55, 0.6), (0.8, 1)])
_d = 0.25
closed("crescent", "basics", "T2", np.vstack([arc(0.5, 0.5, 0.5, 0.5, 90, 270, 30),
                                               arc(0.5 + _d, 0.5, math.hypot(_d, 0.5), math.hypot(_d, 0.5), 243.4, 116.6, 30)]))
_u = np.linspace(0, 2 * math.pi, 100, endpoint=False)
_lem = np.c_[np.cos(_u) / (1 + np.sin(_u) ** 2), np.sin(_u) * np.cos(_u) / (1 + np.sin(_u) ** 2)]
closed("infinity", "basics", "T2", _lem)
closed("figure8", "basics", "T2", _lem[:, ::-1])
_s = np.linspace(0, 2.5 * 2 * math.pi, 120)
reg("spiral", "basics", "T2", "outline", [np.c_[(0.1 + 0.4 * _s / _s.max()) * np.cos(_s), (0.1 + 0.4 * _s / _s.max()) * np.sin(_s)]], "free", 0.06)
reg("zigzag", "basics", "T2", "outline", [np.array([(0, 0), (0.25, 0.6), (0.5, 0), (0.75, 0.6), (1, 0)])], "free", 0.14)
_w = np.linspace(0, 1, 60)
reg("wave", "basics", "T2", "outline", [np.c_[_w, 0.25 * np.sin(_w * 4 * math.pi)]], "free", 0.12)

# letters and digits (plain angular stroke font, glyph box 0.6 x 1)
_O = [(.15, 0), (.45, 0), (.6, .15), (.6, .85), (.45, 1), (.15, 1), (0, .85), (0, .15), (.15, 0)]
_P = [(0, 0), (0, 1), (.45, 1), (.6, .9), (.6, .6), (.45, .5), (0, .5)]
_6 = [(.55, 1), (.2, .8), (0, .45), (0, .15), (.15, 0), (.45, 0), (.6, .15), (.6, .4), (.45, .55), (.15, .55), (0, .4)]
FONT = {
    "A": [[(0, 0), (.3, 1), (.6, 0)], [(.12, .4), (.48, .4)]],
    "B": [[(0, 0), (0, 1), (.4, 1), (.55, .9), (.55, .6), (.4, .5), (0, .5)], [(.4, .5), (.6, .4), (.6, .1), (.45, 0), (0, 0)]],
    "C": [[(.6, .85), (.45, 1), (.15, 1), (0, .85), (0, .15), (.15, 0), (.45, 0), (.6, .15)]],
    "D": [[(0, 0), (0, 1), (.35, 1), (.6, .8), (.6, .2), (.35, 0), (0, 0)]],
    "E": [[(.6, 1), (0, 1), (0, 0), (.6, 0)], [(0, .5), (.45, .5)]],
    "F": [[(.6, 1), (0, 1), (0, 0)], [(0, .5), (.45, .5)]],
    "G": [[(.6, .85), (.45, 1), (.15, 1), (0, .85), (0, .15), (.15, 0), (.45, 0), (.6, .15), (.6, .45), (.35, .45)]],
    "H": [[(0, 0), (0, 1)], [(.6, 0), (.6, 1)], [(0, .5), (.6, .5)]],
    "I": [[(.1, 1), (.5, 1)], [(.3, 1), (.3, 0)], [(.1, 0), (.5, 0)]],
    "J": [[(.6, 1), (.6, .15), (.45, 0), (.15, 0), (0, .15)]],
    "K": [[(0, 0), (0, 1)], [(.6, 1), (0, .45)], [(.15, .6), (.6, 0)]],
    "L": [[(0, 1), (0, 0), (.6, 0)]],
    "M": [[(0, 0), (0, 1), (.3, .45), (.6, 1), (.6, 0)]],
    "N": [[(0, 0), (0, 1), (.6, 0), (.6, 1)]],
    "O": [_O],
    "P": [_P],
    "Q": [_O, [(.35, .3), (.6, 0)]],
    "R": [_P, [(.3, .5), (.6, 0)]],
    "S": [[(.6, .85), (.45, 1), (.15, 1), (0, .85), (0, .65), (.15, .5), (.45, .5), (.6, .35), (.6, .15), (.45, 0), (.15, 0), (0, .15)]],
    "T": [[(0, 1), (.6, 1)], [(.3, 1), (.3, 0)]],
    "U": [[(0, 1), (0, .15), (.15, 0), (.45, 0), (.6, .15), (.6, 1)]],
    "V": [[(0, 1), (.3, 0), (.6, 1)]],
    "W": [[(0, 1), (.15, 0), (.3, .55), (.45, 0), (.6, 1)]],
    "X": [[(0, 0), (.6, 1)], [(0, 1), (.6, 0)]],
    "Y": [[(0, 1), (.3, .5), (.6, 1)], [(.3, .5), (.3, 0)]],
    "Z": [[(0, 1), (.6, 1), (0, 0), (.6, 0)]],
    "0": [_O],
    "1": [[(.1, .8), (.3, 1), (.3, 0)], [(.1, 0), (.5, 0)]],
    "2": [[(0, .85), (.15, 1), (.45, 1), (.6, .85), (.6, .65), (0, 0), (.6, 0)]],
    "3": [[(0, .9), (.15, 1), (.45, 1), (.6, .85), (.6, .65), (.45, .52), (.2, .52)],
          [(.45, .52), (.6, .4), (.6, .15), (.45, 0), (.15, 0), (0, .1)]],
    "4": [[(.45, 0), (.45, 1), (0, .3), (.6, .3)]],
    "5": [[(.6, 1), (.05, 1), (0, .55), (.4, .6), (.6, .45), (.6, .15), (.45, 0), (.15, 0), (0, .1)]],
    "6": [_6],
    "7": [[(0, 1), (.6, 1), (.2, 0)]],
    "8": [[(.3, .52), (.1, .62), (.1, .88), (.3, 1), (.5, .88), (.5, .62), (.3, .52), (.08, .4), (.08, .12), (.3, 0), (.52, .12), (.52, .4), (.3, .52)]],
    "9": [[(.6 - x, 1 - y) for x, y in _6]],
}
for ch, S in FONT.items():
    strokes("glyph_" + ch, "letters and numbers", "T2", S)


def word(txt):
    out, x = [], 0.0
    for ch in txt:
        for s in FONT[ch]:
            out.append([(px + x, py) for px, py in s])
        x += 0.8
    return out


strokes("word_RUN", "letters and numbers", "T3", word("RUN"), force="stroke")
strokes("word_10K", "letters and numbers", "T3", word("10K"), force="stroke")

# nature and animals (silhouettes from primitives)
closed("tree", "nature", "T2", sil(ell(0.5, 0.68, 0.38, 0.32), rect(0.43, 0, 0.57, 0.4)))
closed("leaf", "nature", "T2", sil(lens(0.5, 0.58, 0.9, 0.5, 90), rect(0.47, 0, 0.53, 0.25)))
closed("flower", "nature", "T3", sil(*[ell(0.5 + 0.28 * math.cos(math.radians(90 + 72 * k)), 0.62 + 0.28 * math.sin(math.radians(90 + 72 * k)), 0.16, 0.16) for k in range(5)],
                                       ell(0.5, 0.62, 0.2, 0.2), rect(0.47, 0, 0.53, 0.5)))
closed("lotus", "nature", "T2", sil(lens(0.5, 0.6, 0.8, 0.28, 90), lens(0.33, 0.52, 0.7, 0.26, 62), lens(0.67, 0.52, 0.7, 0.26, 118),
                                      lens(0.2, 0.36, 0.6, 0.22, 28), lens(0.8, 0.36, 0.6, 0.22, 152)))
closed("paw", "nature", "T3", sil(ell(0.5, 0.3, 0.26, 0.22), ell(0.5, 0.5, 0.25, 0.25), ell(0.16, 0.57, 0.11, 0.14), ell(0.36, 0.8, 0.11, 0.14),
                                    ell(0.64, 0.8, 0.11, 0.14), ell(0.84, 0.57, 0.11, 0.14)))
closed("fish", "nature", "T3", sil(ell(0.4, 0.5, 0.4, 0.26), poly([(0.7, 0.5), (1, 0.82), (1, 0.18)])))
closed("bird", "nature", "T3", sil(ell(0.45, 0.4, 0.32, 0.2), ell(0.8, 0.58, 0.13, 0.13), poly([(0.9, 0.62), (1, 0.55), (0.9, 0.5)]),
                                     poly([(0.2, 0.45), (0, 0.62), (0.08, 0.32)]), poly([(0.3, 0.5), (0.5, 0.9), (0.62, 0.5)])))
closed("cat_head", "nature", "T3", sil(ell(0.5, 0.42, 0.38, 0.36), poly([(0.14, 0.6), (0.12, 1), (0.42, 0.78)]), poly([(0.86, 0.6), (0.88, 1), (0.58, 0.78)])))
closed("dog_head", "nature", "T3", sil(ell(0.5, 0.55, 0.28, 0.32), ell(0.15, 0.5, 0.11, 0.26), ell(0.85, 0.5, 0.11, 0.26), ell(0.5, 0.15, 0.17, 0.13)))
closed("butterfly", "nature", "T3", sil(ell(0.25, 0.66, 0.22, 0.3), ell(0.75, 0.66, 0.22, 0.3), ell(0.3, 0.27, 0.18, 0.22), ell(0.7, 0.27, 0.18, 0.22), rect(0.46, 0.05, 0.54, 0.95)))

# sports and objects
strokes("bicycle", "sports and objects", "T3", [circ(0.2, 0.25, 0.2), circ(0.8, 0.25, 0.2),
        [(0.2, 0.25), (0.38, 0.6)], [(0.45, 0.25), (0.38, 0.6)], [(0.45, 0.25), (0.7, 0.6)], [(0.38, 0.6), (0.7, 0.6)], [(0.7, 0.6), (0.8, 0.25)],
        [(0.33, 0.66), (0.44, 0.66)], [(0.64, 0.72), (0.76, 0.72)], [(0.7, 0.6), (0.7, 0.72)]], force="stroke")
closed("running_shoe", "sports and objects", "T3", [(0, 0), (1, 0), (1, 0.2), (0.7, 0.32), (0.5, 0.38), (0.38, 0.9), (0.1, 0.9), (0, 0.3)])
closed("medal", "sports and objects", "T3", sil(ell(0.5, 0.3, 0.3, 0.3), poly([(0.28, 0.55), (0.15, 1), (0.4, 0.88), (0.5, 1), (0.6, 0.88), (0.85, 1), (0.72, 0.55)])))
closed("trophy", "sports and objects", "T3", [(0.2, 1), (0.8, 1), (0.75, 0.6), (0.6, 0.45), (0.6, 0.25), (0.75, 0.2), (0.75, 0), (0.25, 0), (0.25, 0.2), (0.4, 0.25), (0.4, 0.45), (0.25, 0.6)])
closed("dumbbell", "sports and objects", "T2", sil(rect(0, 0.25, 0.1, 0.75), rect(0.1, 0.12, 0.22, 0.88), rect(0.22, 0.42, 0.78, 0.58), rect(0.78, 0.12, 0.9, 0.88), rect(0.9, 0.25, 1, 0.75)))
closed("house", "sports and objects", "T2", [(0, 0), (1, 0), (1, 0.55), (0.5, 1), (0, 0.55)])
closed("key", "sports and objects", "T2", sil(ell(0.2, 0.5, 0.2, 0.2), rect(0.35, 0.44, 1, 0.56), rect(0.8, 0.2, 0.88, 0.5), rect(0.92, 0.2, 1, 0.5)))
strokes("anchor", "sports and objects", "T2", [circ(0.5, 0.9, 0.08), [(0.5, 0.82), (0.5, 0.05)], [(0.3, 0.68), (0.7, 0.68)],
        arc(0.5, 0.35, 0.4, 0.3, 200, 340, 24)], force="stroke")
closed("lightbulb", "sports and objects", "T2", sil(ell(0.5, 0.65, 0.35, 0.35), rect(0.35, 0.1, 0.65, 0.4)))
closed("coffee_cup", "sports and objects", "T2", sil(poly([(0.1, 0.75), (0.7, 0.75), (0.62, 0.05), (0.18, 0.05)]), ell(0.8, 0.45, 0.17, 0.17)))

# cultural and religious symbols (simple geometry only; needs cultural review before shipping)
closed("ganesh", "cultural", "T3", sil(ell(0.5, 0.64, 0.28, 0.28), ell(0.15, 0.66, 0.15, 0.22), ell(0.85, 0.66, 0.15, 0.22),
                                         buf([(0.5, 0.5), (0.48, 0.25), (0.4, 0.08), (0.28, 0.06)], 0.12), ell(0.5, 0.2, 0.2, 0.2),
                                         poly([(0.35, 0.86), (0.5, 1), (0.65, 0.86)])))
closed("diya", "cultural", "T2", sil(Polygon(np.vstack([arc(0.5, 0.45, 0.5, 0.35, 180, 360, 30), [(0.98, 0.5), (1.0, 0.62)], [(0.0, 0.5)]])),
                                       poly([(0.5, 0.5), (0.38, 0.7), (0.5, 1), (0.62, 0.7)])))
closed("khanda", "cultural", "T3", sil(poly([(0.5, 1), (0.58, 0.8), (0.58, 0.3), (0.42, 0.3), (0.42, 0.8)]), rect(0.46, 0, 0.54, 0.32),
                                         buf(circ(0.5, 0.55, 0.26), 0.07), buf(arc(0.5, 0.25, 0.46, 0.4, 20, 160, 20), 0.07)))
closed("star_of_david", "cultural", "T2", [(0.5 * (0.5774 if k % 2 else 1) * math.cos(math.radians(90 + 30 * k)),
                                              0.5 * (0.5774 if k % 2 else 1) * math.sin(math.radians(90 + 30 * k))) for k in range(12)])
closed("star_crescent", "cultural", "T2", sil(Polygon(np.vstack([arc(0.4, 0.5, 0.4, 0.4, 90, 270, 30),
        arc(0.4 + 0.2, 0.5, math.hypot(0.2, 0.4), math.hypot(0.2, 0.4), 243.4, 116.6, 30)])),
        poly([(0.62 + 0.15 * (0.4 if k % 2 else 1) * math.cos(math.radians(90 + 36 * k)), 0.5 + 0.15 * (0.4 if k % 2 else 1) * math.sin(math.radians(90 + 36 * k))) for k in range(10)]),
        rect(0.1, 0.47, 0.5, 0.53)))
strokes("yin_yang", "cultural", "T2", [circ(0.5, 0.5, 0.5), arc(0.5, 0.75, 0.25, 0.25, 90, -90, 20), arc(0.5, 0.25, 0.25, 0.25, 90, 270, 20)], force="stroke")
strokes("dharma_wheel", "cultural", "T3", [circ(0.5, 0.5, 0.5), circ(0.5, 0.5, 0.1)] +
        [[(0.5 + 0.1 * math.cos(math.radians(45 * k)), 0.5 + 0.1 * math.sin(math.radians(45 * k))),
          (0.5 + 0.5 * math.cos(math.radians(45 * k)), 0.5 + 0.5 * math.sin(math.radians(45 * k)))] for k in range(8)], force="stroke")
closed("hamsa", "cultural", "T3", sil(Polygon([(0.12, 0), (0.88, 0), (0.88, 0.45), (0.12, 0.45)]), rect(0.43, 0.4, 0.57, 1), rect(0.27, 0.4, 0.4, 0.88),
                                        rect(0.6, 0.4, 0.73, 0.88), rect(0.12, 0.4, 0.25, 0.7), rect(0.75, 0.4, 0.88, 0.7)))
strokes("peace", "cultural", "T2", [circ(0.5, 0.5, 0.5), [(0.5, 0), (0.5, 1)], [(0.5, 0.5), (0.146, 0.146)], [(0.5, 0.5), (0.854, 0.146)]], force="stroke")
strokes("celtic_ring_cross", "cultural", "T2", [circ(0.5, 0.5, 0.5), [(0.5, 0), (0.5, 1)], [(0, 0.5), (1, 0.5)]], force="stroke")


# ------------------------------------------------------------------ resolve

_CACHE = {}


def resolve(name):
    """Return dict(U=closed unit polygon (n,2), rots, mode, inherent_retrace, connector_share, tier, family)."""
    if name in _CACHE:
        return _CACHE[name]
    e = LIB[name]
    mode, data = e["mode"], e["data"]
    inh = con = 0.0
    comps = 1
    holes_lost = False
    P = None
    if mode == "auto":
        P, inh, con, comps = walk(data)
        mode = "stroke" if (inh <= 0.25 or has_hole(data)) else "outline"
    if mode == "stroke":
        if P is None:
            P, inh, con, comps = walk(data)
    elif mode == "outline":
        u = unary_union([LineString(s).buffer(e["w"] / 2, cap_style=1) for s in data])
        if u.geom_type == "MultiPolygon":
            u = max(u.geoms, key=lambda g: g.area)
        holes_lost = any(Polygon(i).area > 0.004 for i in u.interiors)
        P, inh, con = np.array(u.simplify(0.004).exterior.coords)[:-1], 0.0, 0.0
    else:
        P = data
    U = _norm(_resample_closed(np.asarray(P, float), 240))
    out = dict(U=U, rots=ROT[e["rot"]], mode=mode, inherent_retrace=float(inh), connector_share=float(con), components=int(comps),
               holes_lost=bool(holes_lost), tier=e["tier"], family=e["family"])
    _CACHE[name] = out
    return out


if __name__ == "__main__":
    from collections import Counter
    rows = {n: resolve(n) for n in LIB}
    print(len(rows), "shapes", Counter(r["tier"] for r in rows.values()), Counter(r["mode"] for r in rows.values()))
    print({n: round(r["inherent_retrace"], 2) for n, r in rows.items() if r["inherent_retrace"] > 0.1})
