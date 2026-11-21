"""Generate the TriSpike app icon set, legacy sizes, web icons and a social card.

Concept: a triangle (tri) with a sharp apex (spike). Its three sides use the app's sport colours
(swim blue, bike amber, run cream) from the design tokens. Theme independent on purpose.

Run (needs Pillow):  python make_icons.py
Writes the asset catalog into spikes/TriSpike/App/Assets.xcassets and PNGs next to this script.
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).parent
ROOT = HERE.parents[2]
CATALOG = ROOT / "spikes/TriSpike/App/Assets.xcassets"
ICONSET = CATALOG / "AppIcon.appiconset"

INK, PLATE = (0x1B, 0x1C, 0x1F), (0x27, 0x27, 0x2B)
SWIM, BIKE, RUN = (0x4F, 0xA3, 0xE0), (0xD9, 0xA0, 0x30), (0xE2, 0xDF, 0xD8)
S = 4  # supersampling


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def stroke(d, p, q, w, col):
    d.line([p, q], fill=col, width=int(w))
    for x, y in (p, q):
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=col)


def triangle_icon(size, bg_top, bg_bottom, cols, glyph_scale=1.0):
    """Draw the mark on a square background (no rounded corners, no alpha: the system masks it)."""
    n = size * S
    img = Image.new("RGB", (n, n))
    px = ImageDraw.Draw(img)
    for y in range(n):
        px.line([(0, y), (n, y)], fill=lerp(bg_top, bg_bottom, y / (n - 1)))
    d = ImageDraw.Draw(img)
    u = n / 1024.0
    k = glyph_scale
    cx, cy = 512 * u, 540 * u
    A = (cx, cy - 330 * u * k)             # apex
    B = (cx - 330 * u * k, cy + 250 * u * k)
    C = (cx + 330 * u * k, cy + 250 * u * k)
    w = 104 * u * k
    # base first, then the two sides on top so the apex reads as one sharp spike
    stroke(d, B, C, w, cols[1])
    stroke(d, A, B, w, cols[0])
    stroke(d, C, A, w, cols[2])
    return img.resize((size, size), Image.LANCZOS)


def save(img, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(path, "PNG", optimize=True)


def main():
    light = triangle_icon(1024, PLATE, INK, (SWIM, BIKE, RUN))
    dark = triangle_icon(1024, (0x12, 0x12, 0x14), (0x0A, 0x0A, 0x0B), (SWIM, BIKE, RUN))
    grey = ((0xFF,) * 3, (0xA6,) * 3, (0xD4,) * 3)   # tinted variant: greyscale on black, the system tints it
    tinted = triangle_icon(1024, (0, 0, 0), (0, 0, 0), grey)
    save(light, ICONSET / "AppIcon-1024.png")
    save(dark, ICONSET / "AppIcon-1024-dark.png")
    save(tinted, ICONSET / "AppIcon-1024-tinted.png")
    (ICONSET / "Contents.json").write_text(json.dumps({
        "images": [
            {"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
            {"appearances": [{"appearance": "luminosity", "value": "dark"}], "filename": "AppIcon-1024-dark.png",
             "idiom": "universal", "platform": "ios", "size": "1024x1024"},
            {"appearances": [{"appearance": "luminosity", "value": "tinted"}], "filename": "AppIcon-1024-tinted.png",
             "idiom": "universal", "platform": "ios", "size": "1024x1024"},
        ],
        "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n")
    (CATALOG / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n")

    # App Store marketing icon and legacy sizes (reference copies, e.g. for the privacy and support site)
    save(light, HERE / "appstore-1024.png")
    for name, size in {"apple-touch-icon-180": 180, "icon-512": 512, "icon-192": 192, "favicon-32": 32, "favicon-16": 16,
                       "iphone-60@3x": 180, "iphone-60@2x": 120, "iphone-40@3x": 120, "iphone-29@3x": 87, "iphone-20@3x": 60}.items():
        save(light.resize((size, size), Image.LANCZOS), HERE / "legacy" / f"{name}.png")
    light.convert("RGB").save(HERE / "favicon.ico", sizes=[(16, 16), (32, 32), (48, 48)])

    # social card 1200x630 for link previews on the Vercel site
    W, H = 1200, 630
    card = Image.new("RGB", (W, H), INK)
    card.paste(triangle_icon(420, PLATE, INK, (SWIM, BIKE, RUN)), (90, 105))
    dr = ImageDraw.Draw(card)
    try:
        f1 = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 92, index=1)
        f2 = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 38)
    except OSError:
        f1 = f2 = ImageFont.load_default()
    dr.text((560, 200), "TriSpike", font=f1, fill=(0xF2, 0xF0, 0xEA))
    dr.text((560, 330), "Triathlon plans on your watch.", font=f2, fill=(0x9D, 0x9B, 0x94))
    dr.text((560, 385), "Free. Private. No account.", font=f2, fill=(0x9D, 0x9B, 0x94))
    save(card, HERE / "social-card-1200x630.png")

    # contact sheet to eyeball all three appearances
    sheet = Image.new("RGB", (3 * 340, 360), (0x50, 0x50, 0x50))
    for i, im in enumerate((light, dark, tinted)):
        t = im.resize((320, 320), Image.LANCZOS)
        m = Image.new("L", (320, 320), 0)
        ImageDraw.Draw(m).rounded_rectangle([0, 0, 319, 319], radius=72, fill=255)
        sheet.paste(t, (10 + i * 340, 20), m)
    save(sheet, HERE / "preview-appearances.png")
    print("ok")


if __name__ == "__main__":
    main()
