# Königshalle-Look: scharfe UI-Texturen (dunkel, feine Goldlinien), 4x gerechnet und verkleinert.
# Gleiche Größen und Ränder wie vorher, damit ui_theme.gd unverändert passt. Aufruf: python3 tools/ui_hall.py
from PIL import Image, ImageDraw
import os
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui")
S = 4
GOLD = (216, 169, 74)

def grad(w, h, top, bot, r, a=255):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    g = Image.new("RGBA", (w, h))
    gd = ImageDraw.Draw(g)
    for y in range(h):
        t = y / max(1, h - 1)
        gd.line([(0, y), (w, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)) + (a,))
    m = Image.new("L", (w, h), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], r, fill=255)
    im.paste(g, (0, 0), m)
    return im

def line(im, inset, r, col, width):
    ImageDraw.Draw(im).rounded_rectangle([inset, inset, im.width - 1 - inset, im.height - 1 - inset], r, outline=col, width=width)

def save(im, name, w, h):
    im.resize((w, h), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))

def corners(im, off, size, width):
    d = ImageDraw.Draw(im)
    W, H = im.size
    for sx, sy in [(1, 1), (-1, 1), (1, -1), (-1, -1)]:
        x0 = off if sx > 0 else W - 1 - off
        y0 = off if sy > 0 else H - 1 - off
        d.line([(x0, y0 + sy * size), (x0, y0), (x0 + sx * size, y0)], fill=GOLD + (255,), width=width, joint="curve")
        r = width * 1.3
        d.ellipse([x0 + sx * width * 2.2 - r, y0 + sy * width * 2.2 - r, x0 + sx * width * 2.2 + r, y0 + sy * width * 2.2 + r], fill=GOLD + (255,))

def panel(name, top, bot, a):
    w = h = 128 * S
    im = grad(w, h, top, bot, 8 * S, a)
    line(im, 3 * S, 6 * S, GOLD + (200,), int(1.5 * S))
    line(im, 7 * S, 3 * S, GOLD + (60,), S)
    corners(im, 3 * S, 18 * S, int(2 * S))
    save(im, name, 128, 128)

def box(name, w, h, top, bot, r, border, bw=1.0, a=245, glow=None, hi=0, bar=None):
    W, H = w * S, h * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if glow:
        g = Image.new("RGBA", (W, H), (0, 0, 0, 0)); line(g, 0, r * S, glow, 3 * S); im.alpha_composite(g)
    im.alpha_composite(grad(W - 2 * S, H - 2 * S, top, bot, r * S, a), (S, S))
    if hi: ImageDraw.Draw(im).line([(r * S + S, 2 * S), (W - r * S - S, 2 * S)], fill=(255, 255, 255, hi), width=S)
    line(im, S, r * S, border, max(1, int(bw * S)))
    if bar: ImageDraw.Draw(im).rounded_rectangle([W * 0.18, H - 5 * S, W * 0.82, H - 3 * S], S, fill=bar)
    save(im, name, w, h)

D0, D1 = (34, 26, 19), (22, 16, 12)
panel("panel", (30, 23, 17), (16, 12, 9), 247)
panel("panel_light", (52, 40, 29), (34, 26, 19), 247)
box("card", 64, 64, (31, 24, 18), (21, 16, 12), 6, GOLD + (70,))
box("card_hover", 64, 64, (42, 32, 23), (28, 21, 15), 6, GOLD + (170,))
box("btn", 96, 48, (44, 34, 25), (26, 20, 15), 6, GOLD + (130,), hi=28)
box("btn_hover", 96, 48, (58, 45, 32), (34, 26, 19), 6, GOLD + (230,), hi=40)
box("btn_pressed", 96, 48, (18, 13, 10), (26, 20, 15), 6, GOLD + (255,), 1.5)
box("btn_disabled", 96, 48, (34, 31, 28), (26, 24, 22), 6, (150, 140, 125, 60))
box("btn_primary", 96, 48, (246, 210, 122), (201, 138, 44), 6, (122, 79, 20, 255), hi=140, a=255)
box("btn_primary_hover", 96, 48, (255, 226, 150), (222, 160, 60), 6, (122, 79, 20, 255), hi=170, a=255)
box("tab", 96, 48, (26, 20, 15), (18, 14, 10), 6, GOLD + (64,), a=200)
box("tab_hover", 96, 48, (36, 28, 20), (24, 18, 13), 6, GOLD + (150,), a=220)
box("tab_active", 96, 48, (70, 52, 28), (40, 30, 18), 6, GOLD + (255,), 1.5, a=235, bar=GOLD + (255,))
box("slot", 72, 72, (12, 9, 7), (20, 15, 11), 8, GOLD + (80,), a=215)
box("slot_hover", 72, 72, (20, 15, 11), (28, 21, 15), 8, GOLD + (180,), a=225)
box("slot_sel", 72, 72, (52, 39, 22), (30, 22, 14), 8, GOLD + (255,), 2.0, a=235, glow=GOLD + (90,))
box("toast", 64, 40, (26, 20, 15), (16, 12, 9), 10, GOLD + (150,), a=235)
box("pill", 64, 40, (26, 20, 15), (16, 12, 9), 19, GOLD + (120,), a=225)
box("keycap", 40, 40, (54, 42, 30), (30, 23, 17), 7, GOLD + (200,), hi=50, a=255)
print("ok")
