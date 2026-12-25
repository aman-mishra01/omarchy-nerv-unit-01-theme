#!/usr/bin/env python3
"""Finish the dark-eyed Unit-01 face (the v2 terminal logo) without changing its look.

usage: /usr/bin/python3 finish_eva_face.py <ff-unit01-v2.png> <out.png> [preview.png]

The v2 cut-out keeps its dark eye sockets and forehead mark; only the edges
are finished:
  1. the outer outline is redrawn as a smooth curve (4x supersampled, so it
     is anti-aliased) just inside the old cut, which was wavy and left black
     specks along it, and gets a clean dark ink line like the line art.
     Holes inside the head are filled first, so the see-through eye sockets
     and forehead mark stay exactly as they were; colour for the few pixels
     the smooth outline adds is bled in from their neighbours;
  2. a thin Unit-01 violet rim light follows that smooth outline;
  3. the body fades out smoothly before the bottom row instead of being cut;
  4. a NERV base line (violet -> EVA green -> orange, fading at both ends,
     with a small green diamond) closes the bottom;
  5. nothing faint is left outside the head for kitty to show as a box.
"""
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SRC, OUT = sys.argv[1], sys.argv[2]
PREVIEW = sys.argv[3] if len(sys.argv) > 3 else None

VIOLET = (143, 107, 242)
VIOLET_DEEP = (91, 46, 145)
GREEN = (158, 240, 26)
ORANGE = (251, 140, 42)
SS = 4


def clamp(v):
    return max(0, min(255, int(v)))


def vertical_ramp(W, H, start, end, power):
    """255 above start, falling to 0 at end."""
    m = Image.new("L", (W, H), 255)
    d = ImageDraw.Draw(m)
    for y in range(start, H):
        t = min(1.0, (y - start) / max(1, end - start))
        d.line([(0, y), (W, y)], fill=clamp(255 * (1 - t) ** power))
    return m


def main():
    face = Image.open(SRC).convert("RGBA")
    W, H = face.size
    a = face.getchannel("A")

    # Outer silhouette with the holes filled.
    solid = a.point(lambda x: 255 if x >= 24 else 0)
    pad = Image.new("L", (W + 2, H + 2), 0)
    pad.paste(solid, (1, 1))
    ImageDraw.floodfill(pad, (0, 0), 128)
    filled = pad.crop((1, 1, W + 1, H + 1)).point(lambda x: 0 if x == 128 else 255)

    # 1. Smooth outline: blur away the waves at 4x and cut well past the
    #    middle, so the new edge runs just inside the old wavy ink line and its
    #    dark specks; scale back down for an anti-aliased edge.
    big = filled.resize((W * SS, H * SS), Image.BILINEAR).filter(ImageFilter.GaussianBlur(4.2 * SS))
    big = big.point(lambda x: 255 if x >= 205 else 0)
    smooth = big.resize((W, H), Image.LANCZOS)
    ink_big = ImageChops.subtract(big, big.filter(ImageFilter.MinFilter(int(2.6 * SS) * 2 + 1)))
    ink_ring = ink_big.resize((W, H), Image.LANCZOS)

    # Inside the head keep the original alpha (eye sockets, forehead mark,
    # the faded shoulder plates); in the band along the outline use the
    # local maximum, so the wave valleys are filled in, not cut out.
    inner = filled.filter(ImageFilter.MinFilter(11))
    band_alpha = a.filter(ImageFilter.MaxFilter(9))
    body_alpha = Image.composite(a, band_alpha, inner)
    alpha = ImageChops.multiply(body_alpha, smooth)

    # Colour for the pixels the smooth outline adds: bleed it in from the
    # neighbours (blurred premultiplied, so the empty pixels add no black).
    bled = face.convert("RGBa").filter(ImageFilter.GaussianBlur(3)).convert("RGBA")
    rgb = Image.composite(face.convert("RGB"), bled.convert("RGB"), a)

    # 3. Gentle bottom fade, fully clear above the base line.
    fade = vertical_ramp(W, H, int(H * 0.82), int(H * 0.935), 1.4)
    alpha = ImageChops.multiply(alpha, fade)
    # A clean ink outline (like the original line art) along the new edge,
    # covering what is left of the old wavy one; it fades with the body.
    ink = Image.new("RGB", (W, H), (24, 14, 38))
    rgb = Image.composite(ink, rgb, ink_ring.point(lambda x: int(x * 0.92)))
    body = rgb.convert("RGBA")
    body.putalpha(alpha)

    # 2. Rim light along the smooth outer outline, faded at the bottom and
    #    kept off the far sides, where the shoulder plates fade out.
    rim_big = ImageChops.subtract(big.filter(ImageFilter.MaxFilter(2 * SS + 1)), big)
    ring = rim_big.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.6))
    side = Image.new("L", (W, H), 255)
    sd = ImageDraw.Draw(side)
    edge = int(W * 0.14)
    for x in range(edge):
        v = clamp(255 * (x / edge) ** 1.5)
        sd.line([(x, 0), (x, H)], fill=v)
        sd.line([(W - 1 - x, 0), (W - 1 - x, H)], fill=v)
    ring = ImageChops.multiply(ring, side)
    ring = ImageChops.multiply(ring, vertical_ramp(W, H, int(H * 0.55), int(H * 0.80), 1.0))
    ring = ImageChops.multiply(ring, body_alpha.filter(ImageFilter.MaxFilter(7)))
    ring = ring.point(lambda x: int(x * 0.50))
    rim = Image.new("RGBA", (W, H), (*VIOLET, 0))
    rim.putalpha(ring)

    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.alpha_composite(rim)
    out.alpha_composite(body)

    # 4. NERV base line under the shoulders.
    y = int(H * 0.955)
    x0, x1 = int(W * 0.10), int(W * 0.90)
    line = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lp = line.load()
    stops = [(0.0, VIOLET_DEEP), (0.5, GREEN), (1.0, ORANGE)]
    for x in range(x0, x1):
        t = (x - x0) / (x1 - x0)
        for (sa, ca), (sb, cb) in zip(stops, stops[1:]):
            if t <= sb:
                f = (t - sa) / (sb - sa)
                c = tuple(round(ca[i] + (cb[i] - ca[i]) * f) for i in range(3))
                break
        ends = min(1.0, t / 0.18, (1 - t) / 0.18)
        for dy, k in ((-1, 0.35), (0, 1.0), (1, 1.0), (2, 0.35)):
            lp[x, y + dy] = (*c, clamp(235 * ends * k))
    dm = ImageDraw.Draw(line)
    cx = W // 2
    dm.polygon([(cx, y - 7), (cx + 7, y + 0.5), (cx, y + 8), (cx - 7, y + 0.5)], fill=(*GREEN, 255))
    dm.polygon([(cx, y - 3), (cx + 3, y + 0.5), (cx, y + 4), (cx - 3, y + 0.5)], fill=(14, 9, 22, 255))
    out.alpha_composite(line)

    # 5. No faint pixels anywhere.
    out.putalpha(out.getchannel("A").point(lambda x: 0 if x < 6 else x))
    out.save(OUT, optimize=True)

    if PREVIEW:
        bg = Image.new("RGBA", (W * 2, H), (9, 6, 15, 255))
        bg.alpha_composite(Image.open(SRC).convert("RGBA"), (0, 0))
        bg.alpha_composite(out, (W, 0))
        bg.convert("RGB").save(PREVIEW)
    print("ok", OUT)


main()
