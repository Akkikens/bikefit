"""Art run feasibility spike: shapes, walkable graph, shape fitting, metrics, rendering.

Throwaway prototype. All geometry is in local metres around each area centre.
"""
import math
import time

import numpy as np
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree
from shapely.geometry import LineString, MultiPolygon
from shapely.ops import unary_union

# ----------------------------------------------------------------------------- shapes

def _catmull(pts, n=10):
    p = np.asarray(pts, float)
    p = np.vstack([p[0], p, p[-1]])
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t ** 2
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(p[-2])
    return np.array(out)


def _resample_closed(P, n):
    P = np.vstack([P, P[0]])
    seg = np.hypot(*np.diff(P, axis=0).T)
    c = np.r_[0, np.cumsum(seg)]
    t = np.linspace(0, c[-1], n, endpoint=False)
    return np.c_[np.interp(t, c, P[:, 0]), np.interp(t, c, P[:, 1])]


def _normalise(P):
    """Centre on bbox centre, scale so bbox height is 1."""
    lo, hi = P.min(0), P.max(0)
    return (P - (lo + hi) / 2) / (hi[1] - lo[1])


def shape_circle():
    a = np.linspace(0, 2 * math.pi, 96, endpoint=False)
    return np.c_[np.cos(a), np.sin(a)] * 0.5


def shape_plus():
    t = 1 / 3
    v = [(t, 0), (2 * t, 0), (2 * t, t), (1, t), (1, 2 * t), (2 * t, 2 * t), (2 * t, 1), (t, 1),
         (t, 2 * t), (0, 2 * t), (0, t), (t, t)]
    return _resample_closed(np.array(v), 120)


def shape_cross():
    v = [(0.25, 0), (0.45, 0), (0.45, 0.6), (0.7, 0.6), (0.7, 0.8), (0.45, 0.8), (0.45, 1), (0.25, 1),
         (0.25, 0.8), (0, 0.8), (0, 0.6), (0.25, 0.6)]
    return _resample_closed(np.array(v), 120)


def shape_trishul():
    v = [(0.44, 0), (0.56, 0), (0.56, 0.46), (1.0, 0.46), (1.0, 0.82), (0.92, 1.0), (0.84, 0.82),
         (0.84, 0.6), (0.58, 0.6), (0.58, 0.9), (0.5, 1.12), (0.42, 0.9), (0.42, 0.6), (0.16, 0.6),
         (0.16, 0.82), (0.08, 1.0), (0.0, 0.82), (0.0, 0.46), (0.44, 0.46)]
    return _resample_closed(np.array(v), 160)


def shape_om():
    """Geometry only: thick outline of a simplified 3-form with a crescent arm.

    Built by buffering a centre-line and taking the outer ring, so it is one closed loop.
    The bindu dot is omitted (it is a separate mark and cannot be part of one loop).
    """
    body = _catmull([(0.14, 0.80), (0.32, 0.93), (0.56, 0.92), (0.66, 0.78), (0.56, 0.64), (0.36, 0.58),
                     (0.58, 0.52), (0.76, 0.40), (0.76, 0.22), (0.58, 0.08), (0.32, 0.07), (0.12, 0.20),
                     (0.08, 0.36)])
    crescent = _catmull([(0.62, 0.76), (0.74, 0.80), (0.84, 0.76), (0.94, 0.82), (1.0, 0.94)])
    poly = unary_union([LineString(body).buffer(0.075, cap_style=1), LineString(crescent).buffer(0.065, cap_style=1)])
    if isinstance(poly, MultiPolygon):
        poly = max(poly.geoms, key=lambda g: g.area)
    ring = np.array(poly.simplify(0.004).exterior.coords)[:-1]
    return _resample_closed(ring, 200)


SHAPES = {
    # name: (builder, allowed rotations in degrees)
    "loop": (shape_circle, [0]),
    "plus": (shape_plus, list(range(-30, 31, 6))),
    "cross": (shape_cross, list(range(-24, 25, 6))),
    "om": (shape_om, list(range(-24, 25, 6))),
    "trishul": (shape_trishul, list(range(-24, 25, 6))),
}


def unit_shape(name):
    return _normalise(SHAPES[name][0]())


def perimeter(P):
    Q = np.vstack([P, P[0]])
    return float(np.hypot(*np.diff(Q, axis=0).T).sum())


# ----------------------------------------------------------------------------- graph

CLASS = {  # cls: (base multiplier, busy)
    "footway": (1.0, False), "path": (1.0, False), "pedestrian": (1.0, False), "cycleway": (1.0, False),
    "track": (1.0, False), "living_street": (1.0, False), "residential": (1.1, False),
    "service": (1.3, False), "unclassified": (1.3, False),
    "tertiary": (1.8, True), "secondary": (2.5, True), "primary": (3.0, True),
}
PATHLIKE = {"footway", "path", "pedestrian", "cycleway", "track"}


def classify(tags):
    h = tags.get("highway", "")
    h = h.replace("_link", "") if h.endswith("_link") and h.split("_")[0] in ("primary", "secondary", "tertiary") else h
    if h in ("motorway", "motorway_link", "trunk", "trunk_link", "steps", "bridleway"):
        return None
    if tags.get("area") == "yes":
        return None
    if tags.get("foot") == "no":
        return None
    if tags.get("access") in ("private", "no") and tags.get("foot") not in ("yes", "designated", "permissive"):
        return None
    if h == "service" and tags.get("service") in ("driveway", "parking_aisle", "drive-through"):
        return None
    if h == "primary":
        sw = [tags.get(k) for k in ("sidewalk", "sidewalk:both", "sidewalk:left", "sidewalk:right")]
        if not any(s and s not in ("no", "none") for s in sw):
            return None
    return h if h in CLASS else None


class Graph:
    def __init__(self, osm, lat0, lon0):
        self.lat0, self.lon0 = lat0, lon0
        kx = 111320.0 * math.cos(math.radians(lat0))
        coords, edges, audit_excluded = {}, {}, 0
        for w in osm["elements"]:
            if w.get("type") != "way" or "geometry" not in w:
                continue
            tags = w.get("tags", {})
            cls = classify(tags)
            if cls is None:
                audit_excluded += 1
                continue
            geo = w["geometry"]
            ids = [None if q is None else (round(q["lat"], 7), round(q["lon"], 7)) for q in geo]
            for i in range(len(ids)):
                if ids[i] is None:
                    continue
                coords[ids[i]] = ((geo[i]["lon"] - lon0) * kx, (geo[i]["lat"] - lat0) * 111320.0)
            sidewalk = tags.get("footway") == "sidewalk"
            crossing = tags.get("footway") == "crossing" or tags.get("highway") == "crossing"
            for a, b in zip(ids[:-1], ids[1:]):
                if a is None or b is None or a == b:
                    continue
                key = (a, b) if a < b else (b, a)  # coordinate tuples as node keys
                if key not in edges:
                    edges[key] = (cls, sidewalk, crossing)
        self.audit_excluded_ways = audit_excluded
        # keep the 2-core's largest component (removes dead-end spurs)
        import networkx as nx
        G = nx.Graph()
        G.add_edges_from(edges.keys())
        core = nx.k_core(G, 2)
        comp = max(nx.connected_components(core), key=len)
        keep = sorted(comp)
        idx = {n: i for i, n in enumerate(keep)}
        self.xy = np.array([coords[n] for n in keep])
        eu, ev, cls_l, sw_l, cr_l = [], [], [], [], []
        for (a, b), (cls, sw, cr) in edges.items():
            if a in idx and b in idx:
                eu.append(idx[a]); ev.append(idx[b]); cls_l.append(cls); sw_l.append(sw); cr_l.append(cr)
        self.eu, self.ev = np.array(eu), np.array(ev)
        self.cls = np.array(cls_l)
        self.sidewalk = np.array(sw_l)
        self.crossing = np.array(cr_l)
        self.elen = np.hypot(*(self.xy[self.eu] - self.xy[self.ev]).T)
        self.busy_way = np.array([CLASS[c][1] for c in cls_l])
        # sidewalks that run next to a busy road count as exposed to traffic
        busy_pts = self._sample(np.where(self.busy_way)[0], 15.0)
        near = np.zeros(len(eu), bool)
        if len(busy_pts):
            bt = cKDTree(busy_pts)
            mid = (self.xy[self.eu] + self.xy[self.ev]) / 2
            near = (bt.query(mid)[0] < 22.0) & self.sidewalk & ~self.busy_way
        self.near_busy = near
        mult = np.array([CLASS[c][0] for c in cls_l])
        mult = np.where(near, 1.6, mult)
        mult = np.where(self.crossing, mult * 1.05, mult)
        self.mult = mult
        self.exposed = self.busy_way | near
        self.pathlike = np.array([c in PATHLIKE for c in cls_l]) & ~near
        self.node_tree = cKDTree(self.xy)
        self.edge_pts = self._sample(np.arange(len(eu)), 20.0)
        self.edge_tree = cKDTree(self.edge_pts)
        self.p0 = self.xy[self.eu]
        self.p1 = self.xy[self.ev]
        self.pm = (self.p0 + self.p1) / 2
        self.eidx = {}
        for i, (a, b) in enumerate(zip(self.eu, self.ev)):
            self.eidx[(a, b)] = i
            self.eidx[(b, a)] = i
        busy_nodes = np.zeros(len(self.xy), bool)
        busy_nodes[self.eu[self.busy_way]] = True
        busy_nodes[self.ev[self.busy_way]] = True
        self.busy_nodes = busy_nodes
        self.n = len(self.xy)

    def _sample(self, ids, step):
        pts = []
        for i in ids:
            a, b = self.xy[self.eu[i]], self.xy[self.ev[i]]
            k = max(1, int(self.elen[i] // step))
            for t in np.linspace(0, 1, k + 1):
                pts.append(a + (b - a) * t)
        return np.array(pts) if pts else np.zeros((0, 2))


# ----------------------------------------------------------------------------- fitting

def transform(U, s, rot_deg, t):
    c, sn = math.cos(math.radians(rot_deg)), math.sin(math.radians(rot_deg))
    R = np.array([[c, -sn], [sn, c]])
    return (U * s) @ R.T + np.asarray(t)


def _dense(P, step):
    Q = np.vstack([P, P[0]])
    seg = np.hypot(*np.diff(Q, axis=0).T)
    c = np.r_[0, np.cumsum(seg)]
    n = max(8, int(c[-1] // step))
    t = np.linspace(0, c[-1], n, endpoint=False)
    return np.c_[np.interp(t, c, Q[:, 0]), np.interp(t, c, Q[:, 1])]


def _dfrechet(A, B):
    n, m = len(A), len(B)
    D = np.hypot(A[:, None, 0] - B[None, :, 0], A[:, None, 1] - B[None, :, 1])
    ca = np.empty((n, m))
    ca[0, 0] = D[0, 0]
    for j in range(1, m):
        ca[0, j] = max(ca[0, j - 1], D[0, j])
    for i in range(1, n):
        ca[i, 0] = max(ca[i - 1, 0], D[i, 0])
        prev, cur, d = ca[i - 1], ca[i], D[i]
        for j in range(1, m):
            cur[j] = max(min(prev[j], prev[j - 1], cur[j - 1]), d[j])
    return ca[-1, -1]


def _polyline_resample(P, n):
    seg = np.hypot(*np.diff(P, axis=0).T)
    c = np.r_[0, np.cumsum(seg)]
    t = np.linspace(0, c[-1], n)
    return np.c_[np.interp(t, c, P[:, 0]), np.interp(t, c, P[:, 1])]


class Fitter:
    def __init__(self, g):
        self.g = g

    # cost for one placement -----------------------------------------------------
    def _csr(self, shape_dense, diag):
        g = self.g
        tree = cKDTree(shape_dense)
        d0 = max(45.0, 0.03 * diag)
        lo, hi = shape_dense.min(0) - 4 * d0, shape_dense.max(0) + 4 * d0
        inb = ((g.pm >= lo) & (g.pm <= hi)).all(1)
        dev = np.full(len(g.elen), 4 * d0)
        i = np.where(inb)[0]
        dev[i] = (tree.query(g.p0[i])[0] + 2 * tree.query(g.pm[i])[0] + tree.query(g.p1[i])[0]) / 4
        dev = np.minimum(dev, 4 * d0)
        w = g.elen * g.mult * (1 + (dev / d0) ** 2)
        m = csr_matrix((np.r_[w, w], (np.r_[g.eu, g.ev], np.r_[g.ev, g.eu])), shape=(g.n, g.n))
        return m

    def route(self, P):
        """P: closed shape polygon in metres. Returns node sequence or None."""
        g = self.g
        diag = float(np.hypot(*(P.max(0) - P.min(0))))
        dense = _dense(P, 8.0)
        m = self._csr(dense, diag)
        spacing = max(110.0, 0.065 * diag)
        wps = _dense(P, spacing)
        snaps = g.node_tree.query(wps)[1]
        seq = [snaps[0]]
        order = list(snaps[1:]) + [snaps[0]]
        for tgt in order:
            src = seq[-1]
            if src == tgt:
                continue
            straight = float(np.hypot(*(g.xy[src] - g.xy[tgt])))
            lim = 10 * straight + 500
            dist, pred = dijkstra(m, directed=False, indices=src, return_predecessors=True, limit=lim)
            if not np.isfinite(dist[tgt]):
                dist, pred = dijkstra(m, directed=False, indices=src, return_predecessors=True)
                if not np.isfinite(dist[tgt]):
                    return None
            path, cur = [], tgt
            while cur != src:
                path.append(cur)
                cur = pred[cur]
            seq.extend(reversed(path))
        return self._despur(seq)

    def _despur(self, seq, max_spur=80.0):
        g = self.g
        seq = list(seq)
        changed = True
        while changed:
            changed = False
            for i in range(1, len(seq) - 1):
                if seq[i - 1] == seq[i + 1]:
                    e = g.eidx[(seq[i - 1], seq[i])]
                    if g.elen[e] <= max_spur:
                        del seq[i:i + 2]
                        changed = True
                        break
        return seq

    # metrics ---------------------------------------------------------------------
    def metrics(self, seq, P, target):
        g = self.g
        eids = [g.eidx[(a, b)] for a, b in zip(seq[:-1], seq[1:])]
        L = g.elen[eids]
        total = float(L.sum())
        xy = g.xy[seq]
        diag = float(np.hypot(*(P.max(0) - P.min(0))))
        shape_line = np.vstack([_dense(P, 25.0), P[:1]])
        route_line = xy
        n = 90
        fr = _dfrechet(_polyline_resample(shape_line, n), _polyline_resample(route_line, n))
        hd = LineString(shape_line).hausdorff_distance(LineString(route_line))
        # retrace and U-turns
        cnt = {}
        for e in eids:
            cnt[e] = cnt.get(e, 0) + 1
        retraced = sum(g.elen[e] * (c - 1) for e, c in cnt.items() if c > 1)
        retraced_edges = sum(c - 1 for c in cnt.values() if c > 1)
        uturns = sum(1 for i in range(1, len(seq) - 1) if seq[i - 1] == seq[i + 1])
        # busy crossings: node on a busy road, route uses non-busy edges on both sides
        crossings = 0
        for i in range(1, len(seq) - 1):
            if g.busy_nodes[seq[i]] and not g.busy_way[eids[i - 1]] and not g.busy_way[eids[i]]:
                crossings += 1
        exposed = float(L[g.exposed[eids]].sum())
        busy_len = float(L[g.busy_way[eids]].sum())
        path_len = float(L[g.pathlike[eids]].sum())
        assert not any(c in ("motorway", "trunk") for c in g.cls[eids])
        return dict(
            route_len_m=total, len_err=total / target - 1, frechet_norm=fr / diag, hausdorff_norm=hd / diag,
            frechet_m=fr, shape_diag_m=diag, retraced_share=retraced / total, retraced_edges=int(retraced_edges),
            uturns=int(uturns), busy_crossings=int(crossings), busy_road_share=busy_len / total,
            exposed_share=exposed / total, footway_path_share=path_len / total,
            quiet_share=1 - exposed / total, motorway_trunk_segments=0,
        )

    @staticmethod
    def score(m):
        return (m["frechet_norm"] + 2 * max(0, abs(m["len_err"]) - 0.05) + 0.3 * m["retraced_share"]
                + 0.3 * m["exposed_share"])

    # search ----------------------------------------------------------------------
    def fit(self, name, target, span=1000.0, step=250.0, topk=30, log=None):
        g = self.g
        if name in SHAPES:
            U, rots = unit_shape(name), SHAPES[name][1]
        else:
            import shapelib
            r = shapelib.resolve(name)
            U, rots = r["U"], r["rots"]
        per = perimeter(U)
        s_base = target / (per * 1.25)
        scales = [s_base * f for f in (0.8, 1.0, 1.25)]
        ts = np.arange(-span, span + 1, step)
        T = np.array([(x, y) for x in ts for y in ts])
        base = _dense(U * 1.0, 0.02)  # sample in unit space
        cand = []
        for si, s in enumerate(scales):
            for ri, r in enumerate(rots):
                pts = transform(base, s, r, (0, 0))
                allp = (pts[None, :, :] + T[:, None, :]).reshape(-1, 2)
                d = g.edge_tree.query(allp)[0].reshape(len(T), -1)
                dc = np.minimum(d, 250.0)
                sc = dc.mean(1) + 0.5 * np.percentile(dc, 90, axis=1)
                for ti in range(len(T)):
                    cand.append((sc[ti], si, ri, ti))
        cand.sort()
        picked, seen = [], set()
        for sc, si, ri, ti in cand:
            key = (int(T[ti][0] // 500), int(T[ti][1] // 500), ri // 2, si)
            if key in seen:
                continue
            seen.add(key)
            picked.append((sc, si, ri, ti))
            if len(picked) >= topk:
                break
        best = None
        for sc, si, ri, ti in picked:
            s = scales[si]
            for it in range(4):
                P = transform(U, s, rots[ri], T[ti])
                seq = self.route(P)
                if seq is None or len(seq) < 4:
                    break
                m = self.metrics(seq, P, target)
                sco = self.score(m)
                if best is None or sco < best[0]:
                    best = (sco, m, seq, P, dict(scale_m=float(s), rot_deg=float(rots[ri]),
                                                  tx=float(T[ti][0]), ty=float(T[ti][1])))
                if abs(m["len_err"]) < 0.03:
                    break
                s *= (1 / (1 + m["len_err"])) ** 0.95
        return best
