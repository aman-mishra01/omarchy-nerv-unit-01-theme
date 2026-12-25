#!/usr/bin/env python3
"""NERV HUD wallpaper intro: a 'system boot' that settles on 1-nerv-hud.png.

usage: /usr/bin/python3 make_nerv_intro.py <grey-nerv-logo.png> <out.mp4> [--frames-dir DIR] [--still-out PNG]

Rebuilds the wallpaper exactly as make_nerv_bg.py does (intensity 1.9), but
keeps every element as its own layer so it can be timed:
  0.0s  void          1.0s  NERV logo flickers on with a red bloom
  0.2s  CRT power-on line opens the MAGI hex grid
  1.8s  HUD panels type in, MAGI votes APPROVE, sync ratio fills to 41.3 %
  3.4s  PATTERN BLUE blinks     4.3s  scan sweep     5.3s-6.0s  exact still
Omarchy plays it from <theme>/backgrounds/intros/1-nerv-hud.mp4 at login and
when switching to the theme (omarchy theme bg intro enable|disable).
The logo source is generators/nerv-logo-grey.png.
"""
import math
import subprocess
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

LOGO, OUT = sys.argv[1], sys.argv[2]
FRAMES_DIR = sys.argv[sys.argv.index("--frames-dir") + 1] if "--frames-dir" in sys.argv else None

W, H = 1920, 1080
FPS, SECONDS = 30, 6.0
K, HUDK = 1.9, 1.0

BG_CENTER = (14, 9, 22)
BG_EDGE = (4, 2, 8)
PURPLE = (106, 53, 184)
LILAC = (178, 140, 255)
GREEN = (158, 240, 26)
ORANGE = (251, 140, 42)
RED = (226, 36, 62)

MONO_B = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Bold.ttf"
MONO = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Regular.ttf"
MINCHO = "/usr/share/fonts/noto-cjk/NotoSerifCJK-Black.ttc"


def clamp(v):
    return max(0, min(255, int(v)))


def a(x):
    return clamp(255 * min(1.0, x * K))


def ease(t):
    t = max(0.0, min(1.0, t))
    return 1 - (1 - t) ** 3


def prog(t, start, dur):
    return max(0.0, min(1.0, (t - start) / dur)) if dur > 0 else float(t >= start)


def overlay(base, color, mask):
    return Image.composite(Image.new("RGB", base.size, color), base, mask)


def scale_mask(mask, f):
    if f >= 1:
        return mask
    if f <= 0:
        return Image.new("L", mask.size, 0)
    return mask.point(lambda v: int(v * f))


# ---- static layers (identical maths to make_nerv_bg.py) ---------------------------
radial = Image.radial_gradient("L").resize((W, W)).crop((0, (W - H) // 2, W, (W - H) // 2 + H))
radial = radial.point(lambda v: clamp(v * 1.15))
base = Image.composite(Image.new("RGB", (W, H), BG_EDGE), Image.new("RGB", (W, H), BG_CENTER), radial)

hexes = Image.new("L", (W, H), 0)
hd = ImageDraw.Draw(hexes)
r = 34
dx, dy = r * 1.5, r * math.sqrt(3)
col, x = 0, -r
while x < W + r:
    y = -dy + (dy / 2 if col % 2 else 0)
    while y < H + dy:
        hd.polygon([(x + r * math.cos(math.radians(60 * i)), y + r * math.sin(math.radians(60 * i))) for i in range(6)], outline=255, width=1)
        y += dy
    x += dx
    col += 1
edge_fade = radial.point(lambda v: clamp((v - 70) * 1.6))
hex_mask = Image.composite(hexes.point(lambda v: a(0.16) if v else 0), Image.new("L", (W, H), 0), edge_fade)

logo = Image.open(LOGO).convert("L").resize((W, H))
logo_mask = logo.point(lambda v: clamp((v - 40) * 255 / (122 - 40)))
shadow_mask = logo.point(lambda v: clamp((21 - v) * 255 / 6)).point(lambda v: v * 0.7)
glow_full = logo_mask.filter(ImageFilter.GaussianBlur(28))
glow_mask = glow_full.point(lambda v: v * min(1.0, 0.22 * K))
body_mask = logo_mask.point(lambda v: v * min(1.0, 0.46 * K))

# ---- HUD elements, each on its own layer with a timing ------------------------------
f_small = ImageFont.truetype(MONO, 17)
f_bold = ImageFont.truetype(MONO_B, 19)
f_head = ImageFont.truetype(MONO_B, 26)
f_kanji = ImageFont.truetype(MINCHO, 30, index=0)
f_big = ImageFont.truetype(MINCHO, 190, index=0)


def c(rgb, op):
    return (*rgb, a(op * HUDK))


elements = []  # (layer RGBA, bbox, start, dur, mode)


def element(start, dur, mode="type"):
    """Decorator-ish helper: returns a fresh draw surface; call done() to register."""
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    return layer, ImageDraw.Draw(layer), (start, dur, mode)


def done(layer, timing):
    bbox = layer.getbbox()
    if bbox:
        elements.append((layer.crop(bbox), bbox, *timing))


def bracket_on(d, x0, y0, x1, y1, rgb, op, arm=26, w=2):
    for (cx, cy, sx, sy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
        d.line([(cx, cy), (cx + sx * arm, cy)], fill=c(rgb, op), width=w)
        d.line([(cx, cy), (cx, cy + sy * arm)], fill=c(rgb, op), width=w)


# Huge faint kanji: slow fade.
L, d, t = element(2.6, 1.6, "fade")
d.text((W - 70, H - 150), "非常事態", font=f_big, fill=(235, 225, 245, a(0.045)), anchor="rs")
done(L, t)

# Top-left: location.
L, d, t = element(1.8, 0.25, "fade"); bracket_on(d, 36, 34, 470, 150, ORANGE, 0.55); done(L, t)
L, d, t = element(1.95, 0.45); d.text((58, 50), "NERV HQ // CENTRAL DOGMA", font=f_head, fill=c(ORANGE, 0.62)); done(L, t)
L, d, t = element(2.30, 0.30); d.text((58, 88), "TOKYO-3", font=f_bold, fill=c(ORANGE, 0.45)); d.text((150, 80), "第3新東京市", font=f_kanji, fill=c(ORANGE, 0.45)); done(L, t)
L, d, t = element(2.55, 0.40); d.text((58, 120), "GEOFRONT  B-17  //  LEVEL EEE", font=f_small, fill=c(ORANGE, 0.32)); done(L, t)

# Top-right: MAGI vote, one member at a time.
bx0 = W - 470
L, d, t = element(2.0, 0.25, "fade"); bracket_on(d, bx0, 34, W - 36, 186, GREEN, 0.5); done(L, t)
L, d, t = element(2.1, 0.35); d.text((W - 58, 50), "MAGI SYSTEM", font=f_head, fill=c(GREEN, 0.6), anchor="ra"); done(L, t)
for i, name in enumerate(("MELCHIOR-1", "BALTHASAR-2", "CASPER-3")):
    y = 90 + i * 30
    s = 2.45 + i * 0.32
    L, d, t = element(s, 0.25); d.text((bx0 + 22, y), name, font=f_bold, fill=c(GREEN, 0.42)); done(L, t)
    L, d, t = element(s + 0.30, 0.0, "blink"); d.rectangle([W - 190, y + 3, W - 176, y + 17], fill=c(GREEN, 0.5)); done(L, t)
    L, d, t = element(s + 0.40, 0.0, "fade"); d.text((W - 58, y), "APPROVE", font=f_bold, fill=c(GREEN, 0.42), anchor="ra"); done(L, t)

# Bottom-left: Unit-01 telemetry, sync ratio filling.
by0 = H - 200
L, d, t = element(2.2, 0.25, "fade"); bracket_on(d, 36, by0, 560, H - 46, PURPLE, 0.9); done(L, t)
L, d, t = element(2.3, 0.45); d.text((58, by0 + 16), "EVANGELION  TEST TYPE-01", font=f_head, fill=c(LILAC, 0.55)); done(L, t)
rows = (("SYNCHRO RATIO", "41.3 %"), ("A.T. FIELD", "DEPLOYED"), ("UMBILICAL CABLE", "CONNECTED"))
for i, (k_, v) in enumerate(rows):
    y = by0 + 56 + i * 28
    s = 2.6 + i * 0.22
    L, d, t = element(s, 0.25); d.text((58, y), k_, font=f_small, fill=c(LILAC, 0.42)); done(L, t)
    L, d, t = element(s + 0.35 + (0.6 if i == 0 else 0), 0.0, "fade"); d.text((538, y), v, font=f_bold, fill=c(GREEN if i else ORANGE, 0.5), anchor="ra"); done(L, t)
L, d, t = element(2.6, 0.2, "fade"); d.rectangle([58, by0 + 142, 538, by0 + 148], outline=c(LILAC, 0.35)); done(L, t)
L, d, t = element(2.75, 0.85); d.rectangle([60, by0 + 144, 60 + int(476 * 0.413), by0 + 146], fill=c(ORANGE, 0.55)); done(L, t)

# PATTERN BLUE tag: blinks three times, then holds.
L, d, t = element(3.4, 0.9, "alarm")
d.rectangle([W - 260, 204, W - 36, 236], outline=c(RED, 0.6), width=2)
d.text((W - 148, 220), "PATTERN BLUE", font=f_bold, fill=c(RED, 0.65), anchor="mm")
done(L, t)

# Hazard stripe slides in from the left; the ruler draws downward.
stripe_h, sw = 12, 22
sy = H - stripe_h
L, d, t = element(1.5, 0.8, "type")
for sx in range(-stripe_h, W + sw * 2, sw * 2):
    d.polygon([(sx, H), (sx + sw, H), (sx + sw + stripe_h, sy), (sx + stripe_h, sy)], fill=c(ORANGE, 0.28))
d.line([(0, sy - 3), (W, sy - 3)], fill=c(ORANGE, 0.25), width=1)
done(L, t)
L, d, t = element(1.7, 0.9, "down")
for ty in range(260, H - 260, 14):
    ln = 18 if (ty - 260) % 70 == 0 else 8
    d.line([(14, ty), (14 + ln, ty)], fill=c(PURPLE, 0.6), width=1)
done(L, t)


def paste_element(canvas, piece, bbox, start, dur, mode, t):
    if t < start:
        return
    p = prog(t, start, dur)
    w, h = piece.size
    if mode == "fade":
        if p < 1:
            alpha = piece.getchannel("A").point(lambda v: int(v * ease(p)))
            piece = piece.copy()
            piece.putalpha(alpha)
    elif mode == "type":
        cut = int(w * p)
        if cut <= 0:
            return
        piece = piece.crop((0, 0, cut, h))
    elif mode == "down":
        cut = int(h * ease(p))
        if cut <= 0:
            return
        piece = piece.crop((0, 0, w, cut))
    elif mode == "blink":
        # On, off, on: a status lamp catching.
        if 0.06 <= t - start < 0.12:
            return
    elif mode == "alarm":
        if p < 1 and int((t - start) / 0.15) % 2 == 1:
            return
    canvas.alpha_composite(piece, (bbox[0], bbox[1]))


# Scan-sweep tail: fades in over 90px, with a bright 2px leading edge.
SWEEP_TAIL = Image.new("L", (W, 92), 0)
for _y in range(90):
    ImageDraw.Draw(SWEEP_TAIL).line([(0, _y), (W, _y)], fill=int(38 * (_y / 90) ** 2))
ImageDraw.Draw(SWEEP_TAIL).rectangle([0, 90, W, 91], fill=110)


def frame(t):
    # 1. void -> vignette base
    f = Image.blend(Image.new("RGB", (W, H), BG_EDGE), base, ease(prog(t, 0.0, 0.5)))

    # 2. CRT power-on: a bright band opens from the centre line, revealing the grid
    open_p = ease(prog(t, 0.2, 0.9))
    if open_p > 0:
        half = int(H / 2 * open_p)
        band = Image.new("L", (W, H), 0)
        ImageDraw.Draw(band).rectangle([0, H // 2 - half, W, H // 2 + half], fill=255)
        f = overlay(f, PURPLE, ImageChops.multiply(hex_mask, band))
        if open_p < 1:
            line = Image.new("L", (W, H), 0)
            ld = ImageDraw.Draw(line)
            for yy in (H // 2 - half, H // 2 + half):
                ld.rectangle([0, yy - 2, W, yy + 2], fill=150)
            f = overlay(f, LILAC, line.filter(ImageFilter.GaussianBlur(3)))

    # 3. NERV logo: flicker on, bloom, settle
    lp = prog(t, 1.0, 1.4)
    if lp > 0:
        flick = 0.0 if (1.06 <= t < 1.12 or 1.20 <= t < 1.24) else 1.0
        body = ease(prog(t, 1.0, 0.5)) * flick
        bloom = 1.0 + 1.3 * math.sin(math.pi * min(1.0, prog(t, 1.1, 1.3)))
        f = overlay(f, (0, 0, 0), scale_mask(shadow_mask, body))
        f = overlay(f, RED, scale_mask(glow_full, min(1.0, 0.22 * K * bloom) * body))
        f = overlay(f, (150, 22, 40), scale_mask(body_mask, body))

    # 4. HUD
    canvas = f.convert("RGBA")
    for piece, bbox, start, dur, mode in elements:
        paste_element(canvas, piece, bbox, start, dur, mode, t)

    # 5. one scan sweep before settling
    sp = prog(t, 4.3, 0.8)
    if 0 < sp < 1:
        yy = int(H * ease(sp))
        sweep = Image.new("L", (W, H), 0)
        sweep.paste(SWEEP_TAIL, (0, yy - SWEEP_TAIL.size[1]))
        canvas = Image.alpha_composite(canvas, Image.merge("RGBA", (*Image.new("RGB", (W, H), GREEN).split(), sweep)))
    return canvas.convert("RGB")


def still():
    f = overlay(base, PURPLE, hex_mask)
    f = overlay(f, (0, 0, 0), shadow_mask)
    f = overlay(f, RED, glow_mask)
    f = overlay(f, (150, 22, 40), body_mask)
    canvas = f.convert("RGBA")
    for piece, bbox, *_ in elements:
        canvas.alpha_composite(piece, (bbox[0], bbox[1]))
    return canvas.convert("RGB")


n = int(FPS * SECONDS)
final = still()
if "--still-out" in sys.argv:
    final.save(sys.argv[sys.argv.index("--still-out") + 1])
enc = subprocess.Popen(
    ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
     "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-crf", "16", "-preset", "slow",
     "-movflags", "+faststart", OUT],
    stdin=subprocess.PIPE,
)
for i in range(n):
    t = i / FPS
    img = final if t >= 5.3 else frame(t)
    enc.stdin.write(img.tobytes())
    if FRAMES_DIR and i % 15 == 0:
        img.resize((W // 3, H // 3)).save(f"{FRAMES_DIR}/f{i:03d}.png")
enc.stdin.close()
sys.exit(enc.wait())
