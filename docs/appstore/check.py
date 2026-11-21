"""Check the App Store pack against Apple limits and the TriSpike spec rules. Run: python check.py (from docs/appstore)."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).parent
MD = ROOT / "metadata" / "en-US"
LIMITS = {"name.txt": 30, "subtitle.txt": 30, "promotional_text.txt": 170, "keywords.txt": 100, "description.txt": 4000,
          "release_notes.txt": 4000, "review_notes.txt": 4000, "copyright.txt": 100}
# spec section 6: forbidden anywhere in app, metadata or site (the three Safety.strings exemptions live in the app only)
DASH = "[" + chr(0x2013) + chr(0x2014) + "]"
BANNED = ["diagnos", "treat", "doctor", "injur", "illness", "prevent", "medical grade", "clinical", "ai coach", "trainingpeaks",
          "runna", "tridot", "mottiv", "athletica", "garmin coach", "strava"]
COMPETITOR_NOTE = "competitor names and Strava are banned in listing copy (spec section 6 and 8)"
bad = 0
for f in sorted(MD.glob("*.txt")):
    t = f.read_text().strip()
    lim = LIMITS.get(f.name)
    if lim and len(t) > lim:
        print(f"FAIL {f.name}: {len(t)} > {lim}"); bad += 1
    if re.search(DASH, t):
        print(f"FAIL {f.name}: en or em dash"); bad += 1
    if f.name not in ("review_notes.txt", "review_resolution_4_3.txt"):
        low = t.lower()
        for w in BANNED:
            if w in low:
                print(f"FAIL {f.name}: banned term '{w}' ({COMPETITOR_NOTE})"); bad += 1
    if re.search(r"[\w.+-]+@[\w-]+\.\w+", t):
        print(f"FAIL {f.name}: email address in a public repo"); bad += 1
    if "TODO" in t:
        print(f"WARN {f.name}: placeholder to fill before submission")
kw = (MD / "keywords.txt").read_text().strip()
if ", " in kw:
    print("WARN keywords: spaces after commas waste characters")
for f in ROOT.rglob("*"):
    if f.suffix in (".md", ".html", ".py", ".sh", ".txt") and f.is_file():
        t = f.read_text()
        if re.search(DASH, t):
            print(f"FAIL {f.relative_to(ROOT)}: en or em dash"); bad += 1
        if re.search(r"[\w.+-]+@[\w-]+\.\w+", t):
            print(f"FAIL {f.relative_to(ROOT)}: email address"); bad += 1
print("sizes:", {f.name: len(f.read_text().strip()) for f in sorted(MD.glob("*.txt")) if f.name in LIMITS})
print("RESULT:", "FAIL" if bad else "pass")
sys.exit(1 if bad else 0)
