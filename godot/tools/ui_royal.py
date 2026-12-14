# Königsblau & Silber (Entwurf Runde 8, Variante A): dunkelblaue Flächen, doppelter Silberrahmen mit Filigran-Ecken,
# königsblaue Knöpfe mit Silberkante. Aufbauend auf ui_glass.py (Glas-Look Eisblau).
# Gleiche Dateinamen, Größen und 9-Slice-Ränder wie ui_hall.py, damit ui_theme.gd unverändert passt.
# Aufruf: python3 tools/ui_royal.py   (ui_glass.py = Glas Eisblau, ui_hall.py = alter Braun-Gold-Look)
from PIL import Image, ImageDraw, ImageFilter
import os
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui")
S = 4
ICE = (201, 211, 224)   # Silber (Name aus ui_glass übernommen)
ROY0, ROY1 = (52, 102, 168), (29, 63, 114)   # Königsblau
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

NAVY0, NAVY1 = (20, 28, 46, 242), (10, 15, 28, 248)
G0, G1 = (20, 28, 46, 228), (11, 16, 29, 236)

def filigree(im, m, col):   # Silber-Filigran in den vier Ecken (innerhalb des 9-Slice-Randes m)
    W, H = im.size; d = ImageDraw.Draw(im); k = m * S
    for fx in (0, 1):
        for fy in (0, 1):
            def P(x, y): return (W - 1 - x if fx else x, H - 1 - y if fy else y)
            pts = [P(5 * S, k - 2 * S), P(5 * S, 12 * S), P(12 * S, 5 * S), P(k - 2 * S, 5 * S)]
            d.line(pts, fill=col + (230,), width=int(1.3 * S), joint="curve")
            d.line([P(9 * S, k - 6 * S), P(9 * S, 14 * S), P(14 * S, 9 * S), P(k - 6 * S, 9 * S)], fill=col + (130,), width=int(0.8 * S))
            for (x, y) in [(5 * S, k - 2 * S), (k - 2 * S, 5 * S)]:
                cx, cy = P(x, y); r = int(1.8 * S); d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col + (255,))
            cx, cy = P(12 * S, 12 * S); r = int(2.2 * S)
            d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=col + (255,))

def panel(name, top, bot):
    W = H = 128 * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    im.alpha_composite(grad(W - 2 * S, H - 2 * S, top, bot, 14 * S), (S, S))
    line(im, S, 14 * S, ICE + (140,), int(1.2 * S))          # äußerer Silberrahmen
    line(im, 4 * S, 11 * S, (10, 15, 28, 255), 3 * S)          # dunkle Fuge
    line(im, 6 * S, 9 * S, ICE + (60,), S)                     # innerer feiner Rahmen
    filigree(im, 28, ICE)
    save(im, name, 128, 128)
panel("panel", NAVY0, NAVY1)
panel("panel_light", (32, 44, 68, 242), (20, 28, 46, 248))

SIL = ICE
box("card", 64, 64, (255, 255, 255, 12), (255, 255, 255, 6), 8, SIL + (40,))
box("card_hover", 64, 64, (255, 255, 255, 24), (255, 255, 255, 14), 8, SIL + (150,))
box("btn", 96, 48, (34, 46, 70, 235), (22, 31, 50, 240), 8, SIL + (110,), hi=30)
box("btn_hover", 96, 48, (44, 60, 90, 240), (28, 40, 64, 245), 8, SIL + (220,), hi=40)
box("btn_pressed", 96, 48, ROY1 + (255,), (22, 48, 90, 255), 8, SIL + (255,), 1.5)
box("btn_disabled", 96, 48, (255, 255, 255, 8), (255, 255, 255, 5), 8, SIL + (40,))
box("btn_primary", 96, 48, ROY0 + (255,), ROY1 + (255,), 8, SIL + (255,), 1.2, hi=90)
box("btn_primary_hover", 96, 48, (66, 122, 194, 255), (38, 80, 140, 255), 8, (235, 240, 248, 255), 1.4, hi=110)
box("tab", 96, 48, (255, 255, 255, 0), (255, 255, 255, 0), 8, SIL + (0,))
box("tab_hover", 96, 48, (255, 255, 255, 16), (255, 255, 255, 8), 8, SIL + (40,))
box("tab_active", 96, 48, ROY0 + (255,), ROY1 + (255,), 6, SIL + (255,), 1.2, hi=80)
box("slot", 72, 72, (14, 20, 34, 215), (9, 13, 24, 225), 10, SIL + (60,))
box("slot_hover", 72, 72, (30, 42, 66, 225), (18, 26, 44, 235), 10, SIL + (170,))
box("slot_sel", 72, 72, (44, 78, 128, 235), (26, 48, 86, 240), 10, SIL + (255,), 1.8, glow=(90, 150, 230, 170))
box("toast", 64, 40, G0, G1, 10, SIL + (90,))
box("pill", 64, 40, G0, G1, 19, SIL + (90,))
box("keycap", 40, 40, ROY0 + (255,), ROY1 + (255,), 7, SIL + (255,), 1.2, hi=90)

def bar(name, a, b):
    W, H = 64 * S, 16 * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    im.alpha_composite(grad(W, H, a + (255,), b + (255,), H // 2))
    ImageDraw.Draw(im).rounded_rectangle([H // 4, S, W - H // 4, 4 * S], 2 * S, fill=(255, 255, 255, 70))
    save(im, name, 64, 16)
bar("bar_hp", (255, 120, 128), (222, 70, 86)); bar("bar_hun", (255, 200, 120), (240, 150, 70))
bar("bar_thr", (130, 210, 255), (70, 160, 240)); bar("bar_sta", (176, 238, 140), (110, 200, 100))
bar("bar_boss", (255, 96, 96), (170, 30, 40)); bar("bar_gold", (230, 236, 244), (170, 182, 198))

def simple(name, w, h, r, fill, outline=None, ow=1):
    im = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    ImageDraw.Draw(im).rounded_rectangle([0, 0, w * S - 1, h * S - 1], r * S, fill=fill, outline=outline, width=ow * S)
    save(im, name, w, h)
simple("bar_bg", 64, 20, 10, (255, 255, 255, 34), (255, 255, 255, 30))
simple("track", 32, 10, 5, (255, 255, 255, 40))

def knob():
    im = Image.new("RGBA", (28 * S, 28 * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse([2 * S, 2 * S, 26 * S, 26 * S], fill=ROY0 + (255,), outline=ICE + (255,), width=2 * S)
    save(im, "knob", 28, 28)
knob()

def check(name, on):
    im = Image.new("RGBA", (30 * S, 30 * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    if on:
        d.rounded_rectangle([2 * S, 2 * S, 28 * S, 28 * S], 6 * S, fill=ROY0 + (255,), outline=ICE + (255,), width=int(1.5 * S))
        d.line([(8 * S, 15 * S), (13 * S, 20 * S), (22 * S, 10 * S)], fill=(240, 244, 250, 255), width=3 * S, joint="curve")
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

def divider_royal():   # Silberlinie mit Raute in der Mitte
    W, H = 256 * S, 12 * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for x in range(W):
        t = 1 - abs(x / W - 0.5) * 2
        d.line([(x, H // 2), (x, H // 2 + S - 1)], fill=ICE + (int(150 * t ** 0.9),))
    cx, cy, r = W // 2, H // 2, 4 * S
    d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=ICE + (255,))
    save(im, "divider", 256, 12)
divider_royal()

def banner():   # großes Ereignis-Band: Navy-Mitte, nach außen ausgeblendet, Silberlinien mit Rauten
    W, H = 1024 * S // 2, 160 * S // 2; s2 = S // 2
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for x in range(W):
        t = 1 - abs(x / W - 0.5) * 2; e = min(1.0, t * 2.2) ** 1.2
        for y in range(0, H, s2):
            v = 1 - abs(y / H - 0.5) * 2
            d.line([(x, y), (x, y + s2 - 1)], fill=(14, 22, 40, int(215 * e * (0.75 + 0.25 * v))))
    for y in (6 * s2, H - 7 * s2):
        for x in range(W):
            t = 1 - abs(x / W - 0.5) * 2
            d.line([(x, y), (x, y + s2)], fill=ICE + (int(220 * min(1, t * 1.6)),))
        for cx in (W // 2,):
            r = 5 * s2; d.polygon([(cx, y - r), (cx + r, y), (cx, y + r), (cx - r, y)], fill=ICE + (255,))
    # Königsblauer Schimmer in der Mitte
    g = Image.new("RGBA", (W, H), (0, 0, 0, 0)); ImageDraw.Draw(g).ellipse([W * 0.3, H * 0.25, W * 0.7, H * 0.75], fill=ROY0 + (70,))
    im.alpha_composite(g.filter(ImageFilter.GaussianBlur(30 * s2)))
    save(im, "banner", 1024, 160)
banner()

def side():   # Titel/Pause: linke Abdunklung in Navy
    W, H = 512, 8
    im = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(im)
    for x in range(W):
        t = x / (W - 1); a = int(235 * (1 - t) ** 1.6)
        d.line([(x, 0), (x, H)], fill=(9, 14, 26, a))
    im.save(os.path.join(OUT, "side.png"))
side()

def vignette():
    W = 256; im = Image.new("RGBA", (W, W)); px = im.load()
    for y in range(W):
        for x in range(W):
            dx, dy = x / (W - 1) * 2 - 1, y / (W - 1) * 2 - 1
            r = min(1.0, (dx * dx + dy * dy) ** 0.5 / 1.414)
            px[x, y] = (6, 10, 20, int(255 * max(0.0, r - 0.45) / 0.55 * 0.85))
    im.save(os.path.join(OUT, "vignette.png"))
vignette()
print("ok")
