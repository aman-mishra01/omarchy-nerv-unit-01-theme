#!/usr/bin/env python3
"""Generate NERV / Unit-01 HUD backgrounds from the user's grey NERV logo image.

usage: make_nerv_bg.py <logo.png> <out.png> <intensity>
intensity ~1.0 = terminal (dim, text-safe), ~1.9 = desktop.
"""
import math
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1920, 1080
logo_path, out_path, K = sys.argv[1], sys.argv[2], float(sys.argv[3])
HUD = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0  # extra HUD dimming

BG_CENTER = (14, 9, 22)
BG_EDGE = (4, 2, 8)
PURPLE = (106, 53, 184)
GREEN = (158, 240, 26)
ORANGE = (251, 140, 42)
RED = (226, 36, 62)

MONO_B = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Bold.ttf"
MONO = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Regular.ttf"
MINCHO = "/usr/share/fonts/noto-cjk/NotoSerifCJK-Black.ttc"


def clamp(v):
    return max(0, min(255, int(v)))


def a(x):
    """Scale an opacity (0-1) by intensity and convert to 0-255."""
    return clamp(255 * min(1.0, x * K))


def overlay(base, color, mask):
    layer = Image.new("RGB", base.size, color)
    return Image.composite(layer, base, mask)


# 1. Vignette gradient base -------------------------------------------------
radial = Image.radial_gradient("L").resize((W, W)).crop((0, (W - H) // 2, W, (W - H) // 2 + H))
radial = radial.point(lambda v: clamp(v * 1.15))
img = Image.composite(Image.new("RGB", (W, H), BG_EDGE), Image.new("RGB", (W, H), BG_CENTER), radial)

# 2. MAGI hex grid, strongest toward the edges --------------------------------
hexes = Image.new("L", (W, H), 0)
hd = ImageDraw.Draw(hexes)
r = 34
dx, dy = r * 1.5, r * math.sqrt(3)
col = 0
x = -r
while x < W + r:
    y0 = -dy + (dy / 2 if col % 2 else 0)
    y = y0
    while y < H + dy:
        pts = [(x + r * math.cos(math.radians(60 * i)), y + r * math.sin(math.radians(60 * i))) for i in range(6)]
        hd.polygon(pts, outline=255, width=1)
        y += dy
    x += dx
    col += 1
edge_fade = radial.point(lambda v: clamp((v - 70) * 1.6))
hex_mask = Image.composite(hexes.point(lambda v: a(0.16) if v else 0), Image.new("L", (W, H), 0), edge_fade)
img = overlay(img, PURPLE, hex_mask)

# 3. Recoloured NERV logo (red leaf + glow + drop shadow) --------------------
logo = Image.open(logo_path).convert("L").resize((W, H))
logo_mask = logo.point(lambda v: clamp((v - 40) * 255 / (122 - 40)))
shadow_mask = logo.point(lambda v: clamp((21 - v) * 255 / 6))

img = overlay(img, (0, 0, 0), shadow_mask.point(lambda v: v * 0.7))
glow = logo_mask.filter(ImageFilter.GaussianBlur(28)).point(lambda v: v * min(1.0, 0.22 * K))
img = overlay(img, RED, glow)
img = overlay(img, (150, 22, 40), logo_mask.point(lambda v: v * min(1.0, 0.46 * K)))

# 4. HUD readouts ---------------------------------------------------------------
hud = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(hud)
f_small = ImageFont.truetype(MONO, 17)
f_bold = ImageFont.truetype(MONO_B, 19)
f_head = ImageFont.truetype(MONO_B, 26)
f_kanji = ImageFont.truetype(MINCHO, 30, index=0)
f_big = ImageFont.truetype(MINCHO, 190, index=0)


def c(rgb, op):
    return (*rgb, a(op * HUD))


def bracket(x0, y0, x1, y1, rgb, op, arm=26, w=2):
    for (cx, cy, sx, sy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
        d.line([(cx, cy), (cx + sx * arm, cy)], fill=c(rgb, op), width=w)
        d.line([(cx, cy), (cx, cy + sy * arm)], fill=c(rgb, op), width=w)


# Huge faint title-card kanji, right side: "state of emergency".
d.text((W - 70, H - 150), "非常事態", font=f_big, fill=(235, 225, 245, a(0.045)), anchor="rs")

# Top-left: location.
bracket(36, 34, 470, 150, ORANGE, 0.55)
d.text((58, 50), "NERV HQ // CENTRAL DOGMA", font=f_head, fill=c(ORANGE, 0.62))
d.text((58, 88), "TOKYO-3", font=f_bold, fill=c(ORANGE, 0.45))
d.text((150, 80), "第3新東京市", font=f_kanji, fill=c(ORANGE, 0.45))
d.text((58, 120), "GEOFRONT  B-17  //  LEVEL EEE", font=f_small, fill=c(ORANGE, 0.32))

# Top-right: MAGI vote.
bx0 = W - 470
bracket(bx0, 34, W - 36, 186, GREEN, 0.5)
d.text((W - 58, 50), "MAGI SYSTEM", font=f_head, fill=c(GREEN, 0.6), anchor="ra")
for i, name in enumerate(("MELCHIOR-1", "BALTHASAR-2", "CASPER-3")):
    y = 90 + i * 30
    d.text((bx0 + 22, y), name, font=f_bold, fill=c(GREEN, 0.42))
    d.rectangle([W - 190, y + 3, W - 176, y + 17], fill=c(GREEN, 0.5))
    d.text((W - 58, y), "APPROVE", font=f_bold, fill=c(GREEN, 0.42), anchor="ra")

# Bottom-left: Unit-01 telemetry with sync-ratio bar.
by0 = H - 200
bracket(36, by0, 560, H - 46, PURPLE, 0.9)
d.text((58, by0 + 16), "EVANGELION  TEST TYPE-01", font=f_head, fill=c((178, 140, 255), 0.55))
rows = (("SYNCHRO RATIO", "41.3 %"), ("A.T. FIELD", "DEPLOYED"), ("UMBILICAL CABLE", "CONNECTED"))
for i, (k, v) in enumerate(rows):
    y = by0 + 56 + i * 28
    d.text((58, y), k, font=f_small, fill=c((178, 140, 255), 0.42))
    d.text((538, y), v, font=f_bold, fill=c(GREEN if i else ORANGE, 0.5), anchor="ra")
d.rectangle([58, by0 + 142, 538, by0 + 148], outline=c((178, 140, 255), 0.35))
d.rectangle([60, by0 + 144, 60 + int(476 * 0.413), by0 + 146], fill=c(ORANGE, 0.55))

# Top-right emergency tag under MAGI.
d.rectangle([W - 260, 204, W - 36, 236], outline=c(RED, 0.6), width=2)
d.text((W - 148, 220), "PATTERN BLUE", font=f_bold, fill=c(RED, 0.65), anchor="mm")

# Bottom hazard stripe.
stripe_h, sw = 12, 22
sy = H - stripe_h
for sx in range(-stripe_h, W + sw * 2, sw * 2):
    d.polygon([(sx, H), (sx + sw, H), (sx + sw + stripe_h, sy), (sx + stripe_h, sy)], fill=c(ORANGE, 0.28))
d.line([(0, sy - 3), (W, sy - 3)], fill=c(ORANGE, 0.25), width=1)

# Thin ticked rule along the left edge.
for ty in range(260, H - 260, 14):
    ln = 18 if (ty - 260) % 70 == 0 else 8
    d.line([(14, ty), (14 + ln, ty)], fill=c(PURPLE, 0.6), width=1)

img = Image.alpha_composite(img.convert("RGBA"), hud).convert("RGB")
img.save(out_path, optimize=True)
print("wrote", out_path)
