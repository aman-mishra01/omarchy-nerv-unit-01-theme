#!/usr/bin/env python3
"""SEELE (Rebuild) unlock assets, modelled on the 3.0 'looking up from the
centre of the seven monoliths' shot: purple void, red-lit monoliths radiating
out, white light ring. Uses the real SEELE logo (white line art on black).

usage: make_seele2.py <SEELE_Logo(webp/png)> <outdir>
Writes: lock-logo.png, lock-hud.png, unlock.png
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

LOGO, OUT = sys.argv[1], sys.argv[2]
W, H = 1920, 1080
CX, CY = W // 2, H // 2
RED = (255, 46, 76)
DEEPRED = (120, 10, 28)
PURPLE = (110, 52, 200)
WHITE = (242, 230, 232)

MONO_B = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Bold.ttf"
SERIF_BL = "/usr/share/fonts/noto/NotoSerif-Black.ttf"


def font(path, size):
    return ImageFont.truetype(path, size)


def clamp(v):
    return max(0, min(255, int(v)))


def logo_mask():
    """Luminance of the white-on-black logo as an alpha mask."""
    m = Image.open(LOGO).convert("L")
    return m.point(lambda v: clamp((v - 30) * 255 / 200))


def tinted(mask, rgb, size=None, op=1.0):
    if size:
        mask = mask.resize(size, Image.LANCZOS)
    im = Image.new("RGBA", mask.size, (*rgb, 0))
    im.putalpha(mask.point(lambda v: v * op))
    return im


def glowing_logo(height, rgb=RED, glow=14, glow_op=0.85):
    m = logo_mask()
    w = int(m.size[0] * height / m.size[1])
    m = m.resize((w, height), Image.LANCZOS)
    pad = glow * 3
    canvas = Image.new("L", (w + pad * 2, height + pad * 2), 0)
    canvas.paste(m, (pad, pad))
    g = Image.new("RGBA", canvas.size, (*rgb, 0))
    g.putalpha(canvas.filter(ImageFilter.GaussianBlur(glow)).point(lambda v: min(255, v * glow_op * 1.6)))
    core = Image.new("RGBA", canvas.size, (255, 200, 210, 0))
    core.putalpha(canvas.point(lambda v: v * 0.55))
    body = Image.new("RGBA", canvas.size, (*rgb, 0))
    body.putalpha(canvas)
    return Image.alpha_composite(Image.alpha_composite(g, body), core)


def radial(size, inner_rgb, op, radius):
    """Soft radial glow layer centred on the screen."""
    g = Image.radial_gradient("L").resize((radius * 2, radius * 2))
    a = g.point(lambda v: clamp(max(0.0, 181 - v) / 181 * 255 * op))
    lay = Image.new("RGBA", size, (*inner_rgb, 0))
    alpha = Image.new("L", size, 0)
    alpha.paste(a, (size[0] // 2 - radius, size[1] // 2 - radius))
    lay.putalpha(alpha)
    return lay


# ---------------------------------------------------------------------------
# One monolith, seen from below: a trapezoid pointing from the centre outward.
# Drawn pointing along +x on a big square canvas, then rotated into place.
# ---------------------------------------------------------------------------
def monolith_layer(angle_deg, num, r0=440, r1=1250, w0=104, w1=340, mask=None):
    S = 2600
    c = S // 2
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    poly = [(c + r0, c - w0 / 2), (c + r1, c - w1 / 2), (c + r1, c + w1 / 2), (c + r0, c + w0 / 2)]

    # face: dark red, brighter toward the outer (closer) end
    face = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    fd = ImageDraw.Draw(face)
    steps = 60
    for i in range(steps):
        t0, t1 = i / steps, (i + 1) / steps
        ra, rb = r0 + (r1 - r0) * t0, r0 + (r1 - r0) * t1
        wa, wb = w0 + (w1 - w0) * t0, w0 + (w1 - w0) * t1
        f = 0.35 + 0.65 * t0
        col = (int(16 + 70 * f), int(2 + 8 * f), int(10 + 18 * f), 255)
        fd.polygon([(c + ra, c - wa / 2), (c + rb, c - wb / 2), (c + rb, c + wb / 2), (c + ra, c + wa / 2)], fill=col)
    lay.alpha_composite(face)

    # markings: inset frame, panel lines, emblem, lettering
    def at(t, frac):  # point along the slab: t in [0,1] radial, frac in [-.5,.5] across
        r = r0 + (r1 - r0) * t
        w = w0 + (w1 - w0) * t
        return (c + r, c + frac * w)

    inset = [at(0.04, -0.40), at(0.96, -0.40), at(0.96, 0.40), at(0.04, 0.40)]
    d.line(inset + [inset[0]], fill=(*RED, 120), width=2)
    for t in (0.18, 0.62):
        d.line([at(t, -0.40), at(t, 0.40)], fill=(*RED, 90), width=2)
    # lettering, rotated so it reads outward; flipped on the left half
    txt = Image.new("RGBA", (900, 200), (0, 0, 0, 0))
    td = ImageDraw.Draw(txt)
    td.text((0, 10), f"SEELE {num:02d}", font=font(SERIF_BL, 92), fill=(*RED, 235))
    td.text((6, 128), "SOUND ONLY", font=font(MONO_B, 40), fill=(*RED, 190))
    txt = txt.crop(txt.getbbox())
    flip = 90 < (angle_deg % 360) < 270
    if flip:
        txt = txt.rotate(180, expand=True)
    # how much of the slab is on screen along its axis
    ca, sa = math.cos(math.radians(angle_deg)), math.sin(math.radians(angle_deg))
    r_vis = min((CX / abs(ca)) if abs(ca) > 1e-6 else 1e9, (CY / abs(sa)) if abs(sa) > 1e-6 else 1e9)
    avail = r_vis - r0 - 44
    L = min(290, avail * 0.86)
    used = 0
    if L > 70:
        sc = L / txt.size[0]
        tt = txt.resize((int(txt.size[0] * sc), max(1, int(txt.size[1] * sc))), Image.LANCZOS)
        lay.alpha_composite(tt, (int(c + r0 + 26), c - tt.size[1] // 2))
        used = 26 + tt.size[0]
    # emblem in red line art, top toward the centre, if there is room after the text
    room = avail - used - 30
    if mask is not None and room > 150:
        size = int(min(190, room * 0.9, (w0 + (w1 - w0) * 0.6) * 0.55))
        em = tinted(mask, RED, (size, size), op=0.8).rotate(90, expand=True)
        lay.alpha_composite(em, (int(c + r0 + used + 30 + (room - size) / 2), c - size // 2))

    # edges: red rim + white light strip at the inner (base) end
    d.line([poly[0], poly[1]], fill=(*RED, 200), width=3)
    d.line([poly[3], poly[2]], fill=(*RED, 200), width=3)
    strip = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(strip).line([poly[0], poly[3]], fill=(255, 255, 255, 255), width=8)
    lay.alpha_composite(strip.filter(ImageFilter.GaussianBlur(6)))
    lay.alpha_composite(strip)

    rot = lay.rotate(-angle_deg, resample=Image.BICUBIC, center=(c, c))
    return rot.crop((c - CX, c - CY, c - CX + W, c - CY + H))


def lock_hud():
    img = Image.new("RGBA", (W, H), (6, 3, 10, 255))
    img.alpha_composite(radial((W, H), (40, 14, 80), 0.9, 1100))
    img.alpha_composite(radial((W, H), PURPLE, 0.85, 520))
    mask = logo_mask()

    # seven monoliths, SEELE 01 up-left, numbered clockwise
    start = -115.7
    for i in range(7):
        a = start + i * (360 / 7)
        img.alpha_composite(monolith_layer(a, i + 1, mask=mask))

    # white light ring around the centre (where you stand)
    ring = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    rr = 418
    rd.ellipse([CX - rr, CY - rr, CX + rr, CY + rr], outline=(255, 255, 255, 255), width=4)
    img.alpha_composite(ring.filter(ImageFilter.GaussianBlur(10)))
    img.alpha_composite(ring.filter(ImageFilter.GaussianBlur(3)))
    ring2 = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(ring2).ellipse([CX - rr, CY - rr, CX + rr, CY + rr], outline=(255, 255, 255, 200), width=1)
    img.alpha_composite(ring2)
    # dial ticks around the ring, long ones aligned with the seven monoliths
    tk = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    td = ImageDraw.Draw(tk)
    for k in range(84):
        a = math.radians(start + k * 360 / 84)
        long = k % 12 == 0
        r_in, r_out = (rr - 26, rr - 6) if long else (rr - 14, rr - 6)
        td.line([(CX + r_in * math.cos(a), CY + r_in * math.sin(a)), (CX + r_out * math.cos(a), CY + r_out * math.sin(a))],
                fill=(255, 255, 255, 200 if long else 90), width=2 if long else 1)
    img.alpha_composite(tk)

    # dark scrim inside the ring so the UI stays readable
    img.alpha_composite(radial((W, H), (6, 3, 10), 0.55, 400))

    # corner vignette + scanlines
    rad = Image.radial_gradient("L").resize((W, W)).crop((0, (W - H) // 2, W, (W - H) // 2 + H))
    vig = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    vig.putalpha(rad.point(lambda v: clamp((v - 150) * 2.2)))
    img.alpha_composite(vig)
    sl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sl)
    for y in range(0, H, 3):
        sd.line([(0, y), (W, y)], fill=(0, 0, 0, 26))
    img.alpha_composite(sl)
    img.convert("RGB").save(os.path.join(OUT, "lock-hud.png"), optimize=True)


def lock_logo():
    glowing_logo(300).save(os.path.join(OUT, "lock-logo.png"), optimize=True)


def sound_only_panel(w, h, num):
    """Classic SEELE monolith panel: black slab, red rim, SEELE / number / SOUND ONLY."""
    pad = 24
    im = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    rim = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ImageDraw.Draw(rim).rectangle([pad, pad, pad + w, pad + h], outline=(*RED, 255), width=3)
    im.alpha_composite(rim.filter(ImageFilter.GaussianBlur(9)))
    d = ImageDraw.Draw(im)
    d.rectangle([pad, pad, pad + w, pad + h], fill=(4, 2, 6, 255), outline=(*RED, 255), width=2)
    d.line([(pad + 6, pad + 6), (pad + w - 6, pad + 6)], fill=(*RED, 120), width=1)
    cx = pad + w // 2
    d.text((cx, pad + int(h * 0.12)), "SEELE", font=font(SERIF_BL, int(w * 0.24)), fill=(*RED, 255), anchor="mt")
    d.text((cx, pad + int(h * 0.27)), f"{num:02d}", font=font(SERIF_BL, int(w * 0.62)), fill=(*RED, 255), anchor="mt")
    d.text((cx, pad + h - int(h * 0.09)), "SOUND ONLY", font=font(MONO_B, int(w * 0.115)), fill=(*WHITE, 230), anchor="mb")
    return im


def ring_slab(size, angle_deg, num, r0, r1, w0, w1, mask):
    """A SOUND ONLY monolith radiating from the centre of a size x size canvas."""
    c = size // 2
    lay = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    steps = 40
    for i in range(steps):
        t0, t1 = i / steps, (i + 1) / steps
        ra, rb = r0 + (r1 - r0) * t0, r0 + (r1 - r0) * t1
        wa, wb = w0 + (w1 - w0) * t0, w0 + (w1 - w0) * t1
        f = 0.35 + 0.65 * t0
        d.polygon([(c + ra, c - wa / 2), (c + rb, c - wb / 2), (c + rb, c + wb / 2), (c + ra, c + wa / 2)],
                  fill=(int(16 + 70 * f), int(2 + 8 * f), int(10 + 18 * f), 255))
    poly = [(c + r0, c - w0 / 2), (c + r1, c - w1 / 2), (c + r1, c + w1 / 2), (c + r0, c + w0 / 2)]
    d.line([poly[0], poly[1]], fill=(*RED, 220), width=3)
    d.line([poly[3], poly[2]], fill=(*RED, 220), width=3)
    d.line([poly[1], poly[2]], fill=(*RED, 160), width=2)
    txt = Image.new("RGBA", (900, 200), (0, 0, 0, 0))
    td = ImageDraw.Draw(txt)
    td.text((0, 10), f"SEELE {num:02d}", font=font(SERIF_BL, 92), fill=(*RED, 255))
    td.text((6, 128), "SOUND ONLY", font=font(MONO_B, 40), fill=(*WHITE, 220))
    txt = txt.crop(txt.getbbox())
    if 90 < (angle_deg % 360) < 270:
        txt = txt.rotate(180, expand=True)
    L = (r1 - r0) * 0.84
    sc = L / txt.size[0]
    tt = txt.resize((int(txt.size[0] * sc), max(1, int(txt.size[1] * sc))), Image.LANCZOS)
    lay.alpha_composite(tt, (int(c + r0 + (r1 - r0 - tt.size[0]) / 2), c - tt.size[1] // 2))
    strip = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(strip).line([poly[0], poly[3]], fill=(255, 255, 255, 255), width=6)
    lay.alpha_composite(strip.filter(ImageFilter.GaussianBlur(5)))
    lay.alpha_composite(strip)
    return lay.rotate(-angle_deg, resample=Image.BICUBIC, center=(c, c))


def unlock_logo():
    """Boot unlock: emblem in the middle, light ring, seven SOUND ONLY monoliths in a round."""
    size = 860
    c = size // 2
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    img.alpha_composite(radial((size, size), PURPLE, 0.75, 400))
    mask = logo_mask()
    start = -115.7
    for i in range(7):
        img.alpha_composite(ring_slab(size, start + i * 360 / 7, i + 1, 262, 414, 92, 170, mask))
    rr = 246
    ring = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(ring).ellipse([c - rr, c - rr, c + rr, c + rr], outline=(255, 255, 255, 255), width=4)
    img.alpha_composite(ring.filter(ImageFilter.GaussianBlur(8)))
    img.alpha_composite(ring.filter(ImageFilter.GaussianBlur(2)))
    tk = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    tdr = ImageDraw.Draw(tk)
    for k in range(84):
        a = math.radians(start + k * 360 / 84)
        long = k % 12 == 0
        r_in, r_out = (rr - 22, rr - 6) if long else (rr - 12, rr - 6)
        tdr.line([(c + r_in * math.cos(a), c + r_in * math.sin(a)), (c + r_out * math.cos(a), c + r_out * math.sin(a))],
                 fill=(255, 255, 255, 200 if long else 90), width=2 if long else 1)
    img.alpha_composite(tk)
    lg = glowing_logo(300, glow=14)
    img.alpha_composite(lg, (c - lg.size[0] // 2, c - lg.size[1] // 2 - 22))
    d = ImageDraw.Draw(img)
    d.text((c, c + 150), "SEELE 01  //  SOUND ONLY", font=font(MONO_B, 20), fill=(*RED, 255), anchor="mt")
    img.save(os.path.join(OUT, "unlock.png"), optimize=True)


lock_logo()
lock_hud()
unlock_logo()
print("ok")
