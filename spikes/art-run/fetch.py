"""Fetch walkable OSM ways from Overpass and cache the raw JSON locally (.cache/, gitignored)."""
import hashlib
import json
import math
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

CACHE = Path(__file__).parent / ".cache"
MIRRORS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
]
UA = "trispike-art-run-spike/0.1 (feasibility prototype)"

AREAS = {
    "portland": dict(name="Portland OR (grid)", lat=45.5590, lon=-122.6500),
    "plano": dict(name="Plano TX (suburban)", lat=33.0500, lon=-96.7600),
    "sf": dict(name="San Francisco (hilly)", lat=37.7450, lon=-122.4350),
    "centralpark": dict(name="Central Park NYC (park)", lat=40.7829, lon=-73.9654),
    "boston": dict(name="Boston (old city)", lat=42.3560, lon=-71.0700),
}
HALF_M = 3000  # fetch a square of +/-3 km around each centre


def bbox(lat, lon, half_m=HALF_M):
    dlat = half_m / 111320.0
    dlon = half_m / (111320.0 * math.cos(math.radians(lat)))
    return lat - dlat, lon - dlon, lat + dlat, lon + dlon


def query(b):
    s, w, n, e = b
    hw = ("motorway|motorway_link|trunk|trunk_link|primary|primary_link|secondary|secondary_link|"
          "tertiary|tertiary_link|unclassified|residential|living_street|service|pedestrian|"
          "footway|path|cycleway|track|steps|bridleway")
    # motorway and trunk are fetched so exclusions can be audited, never routed on.
    return (f'[out:json][timeout:180];way["highway"~"^({hw})$"]'
            f'({s:.6f},{w:.6f},{n:.6f},{e:.6f});out geom tags;')


def _post(q, label):
    delay = 6
    for attempt in range(15):
        url = MIRRORS[attempt % len(MIRRORS)]
        try:
            req = urllib.request.Request(
                url, data=urllib.parse.urlencode({"data": q}).encode(),
                headers={"User-Agent": UA, "Accept": "*/*"})
            with urllib.request.urlopen(req, timeout=120) as r:
                d = json.loads(r.read())
            if "elements" in d:
                return d
        except Exception as ex:  # noqa: BLE001
            print(f"  {label} attempt {attempt} {url.split('/')[2]}: {ex}", file=sys.stderr, flush=True)
        time.sleep(delay)
        delay = min(delay * 1.4, 60)
    raise RuntimeError(f"could not fetch {label}")


def fetch(key, grid=3):
    """Fetch the +/-HALF_M square as grid x grid tiles (small queries), merged and deduped by way id."""
    CACHE.mkdir(exist_ok=True)
    a = AREAS[key]
    s, w, n, e = bbox(a["lat"], a["lon"])
    merged = CACHE / f"{key}-merged.json"
    if merged.exists():
        return json.loads(merged.read_text())
    ways = {}
    for i in range(grid):
        for j in range(grid):
            tb = (s + (n - s) * i / grid, w + (e - w) * j / grid,
                  s + (n - s) * (i + 1) / grid, w + (e - w) * (j + 1) / grid)
            q = query(tb)
            f = CACHE / f"{key}-t{i}{j}-{hashlib.sha1(q.encode()).hexdigest()[:8]}.json"
            if f.exists():
                d = json.loads(f.read_text())
            else:
                d = _post(q, f"{key} tile {i}{j}")
                f.write_text(json.dumps(d))
                time.sleep(2)
            for el in d["elements"]:
                ways[el["id"]] = el
    out = {"elements": list(ways.values())}
    merged.write_text(json.dumps(out))
    return out


if __name__ == "__main__":
    for k in (sys.argv[1:] or AREAS):
        d = fetch(k)
        print(k, len(d["elements"]), "ways")
