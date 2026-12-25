#!/usr/bin/env python3
"""NERV v5: the Unit-01 face as a finished hexagon badge for the terminal greeting.

usage: /usr/bin/python3 make_eva_face_v5.py <unit01-wallpaper.png> <out.png> [preview.png]
(needs the 2560x1440 MSI x EVA e:PROJECT Unit-01 wallpaper, which is not in this repo)

v4 floated the cut-out head on a violet aura and faded its body and shoulder
plates out. Those fades and the aura left faint pixels over most of the square,
which read as a dark box on the kitty backdrop, and the body dissolved into a
murky smear at the bottom. v5 keeps v4's clean silhouette (holes filled, so
highlights and eye glow survive) but sets it in a pointy-top hexagon: a dark
Unit-01 violet field with a faint MAGI hex grid, the face clipped by the frame,
and a Unit-01 violet frame with EVA-green side bars and an orange chevron.
Everything outside the hexagon is fully transparent.
"""
import math
import sys

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

SRC, OUT = sys.argv[1], sys.argv[2]
PREVIEW = sys.argv[3] if len(sys.argv) > 3 else None

# Head + shoulder plates of the 2560x1440 MSI x EVA wallpaper.
BOX = (1485, 140, 2245, 900)
SIZE = 600            # output
SS = 4                # supersampling for clean edges
N = SIZE * SS

VIOLET_DEEP = (91, 46, 145)
VIOLET = (106, 53, 184)
GREEN = (158, 240, 26)
ORANGE = (251, 140, 42)


def clamp(v):
    return max(0, min(255, int(v)))


def silhouette():
    """v4 steps 1-4: the head and plates, every hole inside filled."""
    src = Image.open(SRC).convert("RGB").crop(BOX).resize((SIZE, SIZE), Image.LANCZOS)
    _, s, v = src.convert("HSV").split()
    fg = ImageChops.multiply(s.point(lambda x: 255 if x > 60 else 0), v.point(lambda x: 255 if x > 38 else 0))
    fg = fg.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7))
    pad = Image.new("L", (SIZE + 2, SIZE + 2), 0)
    pad.paste(fg, (1, 1))
    for seed in ((0, 0), (SIZE + 1, 0), (0, SIZE // 2), (SIZE + 1, SIZE // 2)):
        if pad.getpixel(seed) == 0:
            ImageDraw.floodfill(pad, seed, 128)
    outside = pad.crop((1, 1, SIZE + 1, SIZE + 1)).point(lambda x: 255 if x == 128 else 0)
    mask = ImageChops.invert(outside).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.0))
    src = ImageEnhance.Brightness(src).enhance(1.12)
    src = ImageEnhance.Color(src).enhance(1.10)
    face = src.convert("RGBA")
    face.putalpha(mask)
    return face, src


def hexagon(cx, cy, r):
    """Pointy-top hexagon (a vertex at the top and the bottom)."""
    return [(cx + r * math.cos(math.radians(-90 + 60 * i)), cy + r * math.sin(math.radians(-90 + 60 * i))) for i in range(6)]


def gradient_color(t):
    stops = [(0.0, VIOLET_DEEP), (0.5, GREEN), (1.0, ORANGE)]
    t = max(0.0, min(1.0, t))
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        if t <= b:
            f = (t - a) / (b - a)
            return tuple(round(ca[i] + (cb[i] - ca[i]) * f) for i in range(3))
    return stops[-1][1]


def main():
    face, src = silhouette()
    cx = cy = N / 2
    R = N * 0.485                       # outer border radius
    border = 7 * SS
    inner_r = R - border                # field radius

    # Field: dark Unit-01 violet, lighter at the centre.
    field = Image.radial_gradient("L").resize((N, N)).point(lambda v: clamp(v * 1.25))
    field_rgb = Image.composite(Image.new("RGB", (N, N), (6, 4, 11)), Image.new("RGB", (N, N), (30, 17, 50)), field)
    badge = field_rgb.convert("RGBA")

    # Faint MAGI hex grid in the field.
    grid = Image.new("L", (N, N), 0)
    g = ImageDraw.Draw(grid)
    r = 22 * SS
    dx, dy = r * 1.5, r * math.sqrt(3)
    col, x = 0, -r
    while x < N + r:
        y = -dy + (dy / 2 if col % 2 else 0)
        while y < N + dy:
            g.polygon([(x + r * math.cos(math.radians(60 * i)), y + r * math.sin(math.radians(60 * i))) for i in range(6)], outline=46, width=SS)
            y += dy
        x += dx
        col += 1
    badge = Image.composite(Image.new("RGBA", (N, N), (*VIOLET, 255)), badge, grid)

    # The face, a little smaller than the badge, head near the top vertex.
    fw = int(N * 0.80)
    f = face.resize((fw, fw), Image.LANCZOS)
    fx, fy = int((N - fw) / 2), int(N * 0.165)
    layer = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    layer.alpha_composite(f, (fx, fy))
    # Eye glow: the yellow lenses, blurred and added back.
    hsv = f.convert("RGB").convert("HSV")
    h, s, v = hsv.split()
    yellow = Image.merge("RGB", (h, s, v)).point(lambda p: p)
    eye = Image.eval(h, lambda x: 255 if 30 <= x <= 50 else 0)
    eye = ImageChops.multiply(eye, v.point(lambda x: 255 if x > 170 else 0))
    eye = ImageChops.multiply(eye, f.getchannel("A"))
    glow_mask = Image.new("L", (N, N), 0)
    glow_mask.paste(eye, (fx, fy))
    glow_mask = glow_mask.filter(ImageFilter.GaussianBlur(9 * SS)).point(lambda x: clamp(x * 2.2))
    glow = Image.new("RGBA", (N, N), (230, 240, 90, 0))
    glow.putalpha(glow_mask.point(lambda x: int(x * 0.55)))
    # Calm the chest: darken the field and the body toward the bottom vertex.
    shade = Image.new("L", (N, N), 0)
    sd = ImageDraw.Draw(shade)
    start = int(N * 0.70)
    for yy in range(start, N):
        sd.line([(0, yy), (N, yy)], fill=clamp(215 * ((yy - start) / (N - start)) ** 1.4))
    badge.alpha_composite(layer)
    badge.alpha_composite(glow)
    badge = Image.composite(Image.new("RGBA", (N, N), (6, 4, 11, 255)), badge, shade)

    # Clip everything to the hexagon field.
    clip = Image.new("L", (N, N), 0)
    ImageDraw.Draw(clip).polygon(hexagon(cx, cy, inner_r), fill=255)
    out = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    out.paste(badge, (0, 0), clip)

    # Inner hairline, then the frame: Unit-01 violet, EVA-green status bars on
    # the two upright edges and an orange chevron at the bottom point, like the
    # frames of NERV's own screens.
    hair = Image.new("L", (N, N), 0)
    ImageDraw.Draw(hair).polygon(hexagon(cx, cy, inner_r - 9 * SS), outline=150, width=int(1.5 * SS))
    out = Image.composite(Image.new("RGBA", (N, N), (*VIOLET, 255)), out, ImageChops.multiply(hair, clip))
    ring = Image.new("L", (N, N), 0)
    rd = ImageDraw.Draw(ring)
    rd.polygon(hexagon(cx, cy, R), fill=255)
    rd.polygon(hexagon(cx, cy, inner_r), fill=0)
    out = Image.composite(Image.new("RGBA", (N, N), (143, 107, 242, 255)), out, ring)
    bars = Image.new("L", (N, N), 0)
    bd = ImageDraw.Draw(bars)
    half = R * math.sqrt(3) / 2
    bd.rectangle([0, cy - 0.30 * R, cx - half + border * 2, cy + 0.30 * R], fill=255)
    bd.rectangle([cx + half - border * 2, cy - 0.30 * R, N, cy + 0.30 * R], fill=255)
    out = Image.composite(Image.new("RGBA", (N, N), (*GREEN, 255)), out, ImageChops.multiply(bars, ring))
    tip = Image.new("L", (N, N), 0)
    ImageDraw.Draw(tip).rectangle([0, cy + 0.80 * R, N, N], fill=255)
    out = Image.composite(Image.new("RGBA", (N, N), (*ORANGE, 255)), out, ImageChops.multiply(tip, ring))

    out = out.resize((SIZE, SIZE), Image.LANCZOS)
    # Hard zero outside the badge: no faint pixels for a terminal to show as a box.
    a = out.getchannel("A").point(lambda x: 0 if x < 6 else x)
    out.putalpha(a)
    out.save(OUT, optimize=True)

    if PREVIEW:
        bg = Image.new("RGBA", (SIZE * 2, SIZE), (9, 6, 15, 255))
        bg.alpha_composite(out, (0, 0))
        light = Image.new("RGBA", (SIZE, SIZE), (60, 40, 90, 255))
        light.alpha_composite(out)
        bg.alpha_composite(light, (SIZE, 0))
        bg.convert("RGB").save(PREVIEW)
    print("ok", OUT)


main()
