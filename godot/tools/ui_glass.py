# Glas-Look (Entwurf Runde 7, Akzent Eisblau): dunkle, halbdurchsichtige Flächen, feine helle Kante, eine Akzentfarbe.
# Gleiche Dateinamen, Größen und 9-Slice-Ränder wie ui_hall.py, damit ui_theme.gd unverändert passt.
# Aufruf: python3 tools/ui_glass.py   (ui_hall.py stellt den alten Braun-Gold-Look wieder her)
from PIL import Image, ImageDraw, ImageFilter
import os
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui")
S = 4
ICE = (143, 211, 255)
EDGE = (255, 255, 255)

def grad(w, h, top, bot, r, a=255):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    g = Image.new("RGBA", (w, h)); gd = ImageDraw.Draw(g)
    for y in range(h):
        t = y / max(1, h - 1)
        ca = top[3] + (bot[3] - top[3]) * t if len(top) == 4 else a
        gd.line([(0, y), (w, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)) + (int(ca),))
    m = Image.new("L", (w, h), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], r, fill=255)
    im.paste(g, (0, 0), m)
    return im

def line(im, inset, r, col, width):
    ImageDraw.Draw(im).rounded_rectangle([inset, inset, im.width - 1 - inset, im.height - 1 - inset], r, outline=col, width=width)

def save(im, name, w, h):
    im.resize((w, h), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))

def box(name, w, h, top, bot, r, border, bw=1.0, glow=None, hi=0, bar=None):
    W, H = w * S, h * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if glow:
        g = Image.new("RGBA", (W, H), (0, 0, 0, 0)); line(g, S, r * S, glow, 3 * S)
        im.alpha_composite(g.filter(ImageFilter.GaussianBlur(2 * S)))
    im.alpha_composite(grad(W - 2 * S, H - 2 * S, top, bot, r * S), (S, S))
    if hi: ImageDraw.Draw(im).line([(r * S + S, 2 * S), (W - r * S - S, 2 * S)], fill=(255, 255, 255, hi), width=S)
    line(im, S, r * S, border, max(1, int(bw * S)))
    if bar: ImageDraw.Draw(im).rounded_rectangle([W * 0.22, H - 5 * S, W * 0.78, H - 3 * S], S, fill=bar)
    save(im, name, w, h)

G0, G1 = (22, 28, 40, 205), (12, 16, 24, 215)          # Glas: oben etwas heller
box("panel", 128, 128, (20, 26, 38, 244), (11, 14, 21, 248), 14, EDGE + (40,), hi=30)
box("panel_light", 128, 128, (34, 42, 58, 232), (22, 28, 40, 240), 14, EDGE + (50,), hi=36)
box("card", 64, 64, (255, 255, 255, 16), (255, 255, 255, 8), 10, EDGE + (26,))
box("card_hover", 64, 64, (255, 255, 255, 30), (255, 255, 255, 18), 10, ICE + (150,))
box("btn", 96, 48, (255, 255, 255, 28), (255, 255, 255, 14), 10, EDGE + (55,), hi=30)
box("btn_hover", 96, 48, (255, 255, 255, 46), (255, 255, 255, 26), 10, ICE + (200,), hi=40)
box("btn_pressed", 96, 48, (143, 211, 255, 60), (143, 211, 255, 40), 10, ICE + (255,), 1.5)
box("btn_disabled", 96, 48, (255, 255, 255, 10), (255, 255, 255, 6), 10, EDGE + (22,))
box("btn_primary", 96, 48, (170, 224, 255, 255), (118, 190, 245, 255), 10, (80, 150, 210, 255), hi=120)
box("btn_primary_hover", 96, 48, (195, 236, 255, 255), (140, 205, 252, 255), 10, (90, 165, 225, 255), hi=150)
box("tab", 96, 48, (255, 255, 255, 0), (255, 255, 255, 0), 12, EDGE + (0,))
box("tab_hover", 96, 48, (255, 255, 255, 22), (255, 255, 255, 14), 12, EDGE + (30,))
box("tab_active", 96, 48, (143, 211, 255, 46), (143, 211, 255, 30), 12, ICE + (230,), 1.5, bar=ICE + (255,))
box("slot", 72, 72, (16, 21, 31, 190), (11, 15, 22, 200), 12, EDGE + (36,))
box("slot_hover", 72, 72, (40, 48, 64, 200), (26, 32, 44, 210), 12, ICE + (150,))
box("slot_sel", 72, 72, (80, 104, 128, 205), (46, 60, 78, 215), 12, ICE + (255,), 2.0, glow=ICE + (140,))
box("toast", 64, 40, G0, G1, 12, EDGE + (40,))
box("pill", 64, 40, G0, G1, 19, EDGE + (40,))
box("keycap", 40, 40, (170, 224, 255, 255), (120, 192, 246, 255), 8, (80, 150, 210, 255), hi=110)

def bar(name, a, b):
    W, H = 64 * S, 16 * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    im.alpha_composite(grad(W, H, a + (255,), b + (255,), H // 2))
    ImageDraw.Draw(im).rounded_rectangle([H // 4, S, W - H // 4, 4 * S], 2 * S, fill=(255, 255, 255, 70))
    save(im, name, 64, 16)
bar("bar_hp", (255, 120, 128), (222, 70, 86)); bar("bar_hun", (255, 200, 120), (240, 150, 70))
bar("bar_thr", (130, 210, 255), (70, 160, 240)); bar("bar_sta", (176, 238, 140), (110, 200, 100))
bar("bar_boss", (255, 96, 96), (170, 30, 40)); bar("bar_gold", (170, 224, 255), (110, 186, 245))

def simple(name, w, h, r, fill, outline=None, ow=1):
    im = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    ImageDraw.Draw(im).rounded_rectangle([0, 0, w * S - 1, h * S - 1], r * S, fill=fill, outline=outline, width=ow * S)
    save(im, name, w, h)
simple("bar_bg", 64, 20, 10, (255, 255, 255, 34), (255, 255, 255, 30))
simple("track", 32, 10, 5, (255, 255, 255, 40))

def knob():
    im = Image.new("RGBA", (28 * S, 28 * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse([2 * S, 2 * S, 26 * S, 26 * S], fill=(230, 245, 255, 255), outline=ICE + (255,), width=2 * S)
    save(im, "knob", 28, 28)
knob()

def check(name, on):
    im = Image.new("RGBA", (30 * S, 30 * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    if on:
        d.rounded_rectangle([2 * S, 2 * S, 28 * S, 28 * S], 7 * S, fill=ICE + (255,))
        d.line([(8 * S, 15 * S), (13 * S, 20 * S), (22 * S, 10 * S)], fill=(12, 20, 32, 255), width=3 * S, joint="curve")
    else:
        d.rounded_rectangle([2 * S, 2 * S, 28 * S, 28 * S], 7 * S, fill=(255, 255, 255, 20), outline=(255, 255, 255, 110), width=2 * S)
    save(im, name, 30, 30)
check("check_on", True); check("check_off", False)

def divider():
    W, H = 256 * S, 12 * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for x in range(W):
        t = 1 - abs(x / W - 0.5) * 2
        d.line([(x, H // 2), (x, H // 2 + S - 1)], fill=(255, 255, 255, int(70 * t ** 0.8)))
    save(im, "divider", 256, 12)
divider()
print("ok")
