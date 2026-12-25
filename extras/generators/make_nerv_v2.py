#!/usr/bin/env python3
"""NERV v2 assets.

usage: make_nerv_v2.py <grey-nerv-logo.png> <unit01-wallpaper.png> <outdir>
Writes: kitty-nerv.png, 3-magi-vote.png, ff-unit01.png, ff-nerv.png
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

LOGO_SRC, UNIT01_SRC, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
W, H = 1920, 1080

PURPLE = (106, 53, 184)
LILAC = (178, 140, 255)
GREEN = (158, 240, 26)
ORANGE = (251, 140, 42)
RED = (240, 56, 79)
INK = (9, 6, 15)

MONO = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Regular.ttf"
MONO_B = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Bold.ttf"
MINCHO = "/usr/share/fonts/noto-cjk/NotoSerifCJK-Black.ttc"
SERIF_B = "/usr/share/fonts/noto/NotoSerif-Bold.ttf"


def font(path, size):
    return ImageFont.truetype(path, size, index=0) if path.endswith(".ttc") else ImageFont.truetype(path, size)


def clamp(v):
    return max(0, min(255, int(v)))


def rgba(rgb, op):
    return (*rgb, clamp(255 * op))


def base_canvas(center=(14, 9, 22), edge=(4, 2, 8)):
    radial = Image.radial_gradient("L").resize((W, W)).crop((0, (W - H) // 2, W, (W - H) // 2 + H))
    radial = radial.point(lambda v: clamp(v * 1.15))
    img = Image.composite(Image.new("RGB", (W, H), edge), Image.new("RGB", (W, H), center), radial)
    return img.convert("RGBA"), radial


def hex_grid(radial, op, r=34):
    hexes = Image.new("L", (W, H), 0)
    hd = ImageDraw.Draw(hexes)
    dx, dy = r * 1.5, r * math.sqrt(3)
    col, x = 0, -r
    while x < W + r:
        y = -dy + (dy / 2 if col % 2 else 0)
        while y < H + dy:
            pts = [(x + r * math.cos(math.radians(60 * i)), y + r * math.sin(math.radians(60 * i))) for i in range(6)]
            hd.polygon(pts, outline=255, width=1)
            y += dy
        x += dx
        col += 1
    fade = radial.point(lambda v: clamp((v - 60) * 1.6))
    mask = Image.composite(hexes.point(lambda v: clamp(255 * op) if v else 0), Image.new("L", (W, H), 0), fade)
    layer = Image.new("RGBA", (W, H), (*PURPLE, 0))
    layer.putalpha(mask)
    return layer


def scanlines(op, step=4):
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for y in range(0, H, step):
        d.line([(0, y), (W, y)], fill=(0, 0, 0, clamp(255 * op)))
    return layer


def nerv_logo_layers(scale, logo_op, glow_op, center=(W // 2, H // 2)):
    """Red NERV logo (with glow + shadow) from the grey source, as an RGBA layer."""
    grey = Image.open(LOGO_SRC).convert("L").resize((W, H))
    logo_mask = grey.point(lambda v: clamp((v - 40) * 255 / (122 - 40)))
    shadow_mask = grey.point(lambda v: clamp((21 - v) * 255 / 6))
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    glow = Image.new("RGBA", (W, H), (*RED, 0))
    glow.putalpha(logo_mask.filter(ImageFilter.GaussianBlur(30)).point(lambda v: v * glow_op))
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    shadow.putalpha(shadow_mask.point(lambda v: v * 0.7))
    body = Image.new("RGBA", (W, H), (160, 24, 44, 0))
    body.putalpha(logo_mask.point(lambda v: v * logo_op))
    for layer in (shadow, glow, body):
        out = Image.alpha_composite(out, layer)
    if scale != 1.0:
        sw, sh = int(W * scale), int(H * scale)
        small = out.resize((sw, sh), Image.LANCZOS)
        out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        out.paste(small, (center[0] - sw // 2, center[1] - sh // 2), small)
    return out


def hazard(d, op, h=12, sw=22):
    sy = H - h
    for sx in range(-h, W + sw * 2, sw * 2):
        d.polygon([(sx, H), (sx + sw, H), (sx + sw + h, sy), (sx + h, sy)], fill=rgba(ORANGE, op))
    d.line([(0, sy - 3), (W, sy - 3)], fill=rgba(ORANGE, op * 0.9), width=1)


def brackets(d, x0, y0, x1, y1, rgb, op, arm=28, w=2):
    for (cx, cy, sx, sy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
        d.line([(cx, cy), (cx + sx * arm, cy)], fill=rgba(rgb, op), width=w)
        d.line([(cx, cy), (cx, cy + sy * arm)], fill=rgba(rgb, op), width=w)


def vertical_text(d, x, y, text, fnt, fill, gap=4):
    for ch in text:
        d.text((x, y), ch, font=fnt, fill=fill, anchor="mt")
        bb = d.textbbox((x, y), ch, font=fnt, anchor="mt")
        y = bb[3] + gap


# ---------------------------------------------------------------------------
# 1. Kitty backdrop v2: everything important sits in the centre column so a
#    half-width tiled window still shows the full composition.
# ---------------------------------------------------------------------------
def kitty_backdrop():
    img, radial = base_canvas()
    img = Image.alpha_composite(img, hex_grid(radial, 0.15))
    img = Image.alpha_composite(img, nerv_logo_layers(0.86, 0.58, 0.30, center=(W // 2, H // 2 - 20)))
    hud = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(hud)

    # Centre-bottom MAGI strip (visible from ~900px wide windows upward).
    f_lbl, f_b = font(MONO, 15), font(MONO_B, 15)
    names = ("MELCHIOR·1", "BALTHASAR·2", "CASPER·3")
    x = 600
    y = H - 92
    for n in names:
        d.rectangle([x, y + 4, x + 10, y + 14], fill=rgba(GREEN, 0.42))
        d.text((x + 18, y), n, font=f_b, fill=rgba(GREEN, 0.30))
        x += 250
    d.line([(560, y - 14), (1360, y - 14)], fill=rgba(PURPLE, 0.45), width=1)
    d.text((600, y + 28), "SYNCHRO RATIO", font=f_lbl, fill=rgba(LILAC, 0.26))
    d.rectangle([760, y + 33, 1100, y + 39], outline=rgba(LILAC, 0.22))
    d.rectangle([762, y + 35, 762 + int(336 * 0.413), y + 37], fill=rgba(ORANGE, 0.42))
    d.text((1112, y + 28), "41.3%", font=f_b, fill=rgba(ORANGE, 0.34))
    d.text((1320, y + 28), "PATTERN BLUE", font=f_b, fill=rgba(RED, 0.40), anchor="ra")

    # Edge ornaments (fine to crop): corner brackets, tick rules, vertical kanji.
    brackets(d, 22, 20, W - 22, H - 30, PURPLE, 0.55)
    for ty in range(220, H - 220, 14):
        ln = 16 if (ty - 220) % 70 == 0 else 7
        d.line([(W - 14 - ln, ty), (W - 14, ty)], fill=rgba(PURPLE, 0.5), width=1)
    vertical_text(d, W - 70, 200, "特務機関ネルフ", font(MINCHO, 40), (235, 225, 245, 22))
    hazard(d, 0.22)

    img = Image.alpha_composite(img, hud)
    img = Image.alpha_composite(img, scanlines(0.10))
    img.convert("RGB").save(os.path.join(OUT, "kitty-nerv.png"), optimize=True)


# ---------------------------------------------------------------------------
# 2. MAGI vote desktop wallpaper.
# ---------------------------------------------------------------------------
def magi_wallpaper():
    img, radial = base_canvas(center=(16, 10, 26))
    img = Image.alpha_composite(img, hex_grid(radial, 0.22))
    lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)

    cx = W // 2
    panels = {
        "BALTHASAR·2": ([(cx - 270, 200), (cx + 270, 200), (cx + 270, 410), (cx + 160, 480), (cx - 160, 480), (cx - 270, 410)], GREEN, "承認", (cx, 320)),
        "CASPER·3": ([(cx - 560, 540), (cx - 180, 540), (cx - 90, 620), (cx - 90, 860), (cx - 560, 860)], RED, "否決", (cx - 330, 715)),
        "MELCHIOR·1": ([(cx + 560, 540), (cx + 180, 540), (cx + 90, 620), (cx + 90, 860), (cx + 560, 860)], GREEN, "承認", (cx + 330, 715)),
    }
    f_name = font(MONO_B, 30)
    f_status = font(MINCHO, 92)
    # connectors to the core
    core = (cx, 560)
    for _, (pts, rgb, _, c) in panels.items():
        d.line([core, c], fill=rgba(rgb, 0.35), width=2)
    for name, (pts, rgb, status, c) in panels.items():
        glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(glow).polygon(pts, fill=rgba(rgb, 0.55))
        lay.alpha_composite(glow.filter(ImageFilter.GaussianBlur(24)))
        d.polygon(pts, fill=(*[int(v * 0.32) for v in rgb], 235), outline=rgba(rgb, 1.0), width=3)
        d.text((c[0], c[1] - 70), name, font=f_name, fill=rgba(rgb, 0.95), anchor="mm")
        d.text((c[0], c[1] + 20), status, font=f_status, fill=rgba(rgb, 1.0), anchor="mm")

    d.text(core, "MAGI", font=font(SERIF_B, 52), fill=rgba(ORANGE, 0.95), anchor="mm")

    # Header blocks.
    f_s, f_b, f_k = font(MONO, 20), font(MONO_B, 22), font(MINCHO, 46)
    brackets(d, 60, 56, 470, 250, ORANGE, 0.8)
    rows = ("CODE      : 601", "FILE      : MAGI_SYS", "ACCESS    : LEVEL AAA", "EX MODE   : ON", "PRIORITY  : AAA")
    for i, r in enumerate(rows):
        d.text((88, 78 + i * 32), r, font=f_s if i else f_b, fill=rgba(ORANGE, 0.85 if i == 0 else 0.6))
    for (x0, label, val, rgb) in ((W - 480, "提訴", "審議中", ORANGE), (W - 250, "決議", "可決", GREEN)):
        d.rectangle([x0, 60, x0 + 200, 250], outline=rgba(rgb, 0.85), width=2)
        d.text((x0 + 100, 108), label, font=f_k, fill=rgba(rgb, 0.95), anchor="mm")
        d.line([(x0 + 20, 150), (x0 + 180, 150)], fill=rgba(rgb, 0.5), width=1)
        d.text((x0 + 100, 200), val, font=font(MINCHO, 40), fill=rgba(rgb, 0.85), anchor="mm")

    # Resolution footer.
    d.text((cx, 950), "RESOLUTION  2 : 1  —  APPROVED", font=font(MONO_B, 26), fill=rgba(GREEN, 0.75), anchor="mm")
    d.text((cx, 990), "NERV  //  特務機関ネルフ  //  GOD'S IN HIS HEAVEN, ALL'S RIGHT WITH THE WORLD",
           font=font("/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc", 17), fill=rgba(LILAC, 0.5), anchor="mm")
    hazard(d, 0.5)

    img = Image.alpha_composite(img, lay)
    small_logo = nerv_logo_layers(0.22, 0.9, 0.4, center=(W - 150, H - 150))
    img = Image.alpha_composite(img, small_logo)
    img = Image.alpha_composite(img, scanlines(0.12))
    img.convert("RGB").save(os.path.join(OUT, "3-magi-vote.png"), optimize=True)


# ---------------------------------------------------------------------------
# 3. Fastfetch logos (transparent PNGs for kitty graphics).
# ---------------------------------------------------------------------------
def radial_alpha(size, inner=0.55):
    a = Image.radial_gradient("L").resize((size, size))  # 0 centre -> 255 edge
    return a.point(lambda v: clamp(255 - max(0, (v - 255 * inner)) * 255 / (255 * (1 - inner) * 0.75)))


def ff_logos():
    src = Image.open(UNIT01_SRC).convert("RGB")
    head = src.crop((1470, 160, 2170, 860)).resize((600, 600), Image.LANCZOS)
    sat = head.convert("HSV").split()[1].point(lambda v: clamp((v - 45) * 5)).filter(ImageFilter.GaussianBlur(1.2))
    fade = radial_alpha(600, 0.42)
    head = head.convert("RGBA")
    head.putalpha(Image.composite(sat, Image.new("L", (600, 600), 0), fade))
    head.save(os.path.join(OUT, "ff-unit01.png"))

    grey = Image.open(LOGO_SRC).convert("L")
    bbox = (680, 210, 1240, 890)
    g = grey.crop(bbox)
    mask = g.point(lambda v: clamp((v - 40) * 255 / (122 - 40)))
    logo = Image.new("RGBA", g.size, (*RED, 0))
    logo.putalpha(mask)
    glow = Image.new("RGBA", g.size, (*RED, 0))
    glow.putalpha(mask.filter(ImageFilter.GaussianBlur(10)).point(lambda v: v * 0.5))
    out = Image.alpha_composite(glow, logo)
    side = max(out.size)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.paste(out, ((side - out.size[0]) // 2, (side - out.size[1]) // 2), out)
    sq.resize((600, 600), Image.LANCZOS).save(os.path.join(OUT, "ff-nerv.png"))


kitty_backdrop()
magi_wallpaper()
ff_logos()
print("ok")
