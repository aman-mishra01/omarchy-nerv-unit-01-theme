#!/usr/bin/env python3
"""NERV v4 lock backdrop: texture only (no text, no monoliths).

usage: /usr/bin/python3 make_lock_bg_v4.py <out lock-hud.png>

v3 baked the SEELE monoliths into a 1920x1080 picture, but the lock is drawn
at the screen's *logical* size (1536x864 at scale 1.25), so the baked
monoliths landed on top of the clock and the captions. v4 keeps the picture to
pure texture -- violet void, hex grid, scanlines, vignette, hazard stripe --
and SeeleHud.qml draws every element that has a position, in screen units.
Slightly transparent, so the blurred wallpaper glows through.
"""
import math
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = sys.argv[1]
W, H = 2560, 1440
VIOLET = (106, 53, 184)
ORANGE = (251, 140, 42)


def clamp(v):
    return max(0, min(255, int(v)))


def radial(power=1.0):
    """0 at the centre -> 255 at the corners, as an L image."""
    g = Image.radial_gradient("L").resize((W, W)).crop((0, (W - H) // 2, W, (W + H) // 2))
    return g.point(lambda v: clamp(255 * (v / 255) ** power))


def main():
    r = radial()

    # Void: Unit-01 violet in the middle, near-black at the edges.
    centre = Image.new("RGB", (W, H), (40, 16, 72))
    edge = Image.new("RGB", (W, H), (5, 2, 9))
    img = Image.composite(edge, centre, r.point(lambda v: clamp(v * 1.35))).convert("RGBA")

    # Hex grid, brighter towards the edges (the centre stays calm for the field).
    grid = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(grid)
    size = 46
    hw = math.sqrt(3) * size
    for row in range(-1, int(H / (1.5 * size)) + 2):
        for col in range(-1, int(W / hw) + 2):
            cx = col * hw + (hw / 2 if row % 2 else 0)
            cy = row * 1.5 * size
            pts = [(cx + size * math.cos(math.radians(60 * k + 30)),
                    cy + size * math.sin(math.radians(60 * k + 30))) for k in range(6)]
            d.line(pts + [pts[0]], fill=255, width=2)
    grid = ImageChops.multiply(grid, r.point(lambda v: clamp(40 + v * 0.75)))
    layer = Image.new("RGBA", (W, H), (*VIOLET, 0))
    layer.putalpha(grid.point(lambda v: clamp(v * 0.20)))
    img = Image.alpha_composite(img, layer)

    # Scanlines.
    scan = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(scan)
    for y in range(0, H, 4):
        d.line([(0, y), (W, y)], fill=(0, 0, 0, 34))
    img = Image.alpha_composite(img, scan)

    # Vignette.
    vig = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    vig.putalpha(r.point(lambda v: clamp(max(0, v - 120) * 1.4)))
    img = Image.alpha_composite(img, vig)

    # Hazard stripe along the bottom edge.
    stripe = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(stripe)
    sh = 16
    d.rectangle([0, H - sh, W, H], fill=(8, 4, 12, 230))
    for x in range(-sh * 2, W + sh * 2, 44):
        d.polygon([(x, H), (x + 22, H), (x + 22 + sh, H - sh), (x + sh, H - sh)], fill=(*ORANGE, 150))
    img = Image.alpha_composite(img, stripe)

    # Let ~12% of the blurred wallpaper through.
    img.putalpha(224)
    img.save(OUT, optimize=True)
    print("ok", OUT)


main()
