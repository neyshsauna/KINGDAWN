"""Dorf-Bausatz (Quaternius) auf Fototexturen umstellen – gleiche Dateinamen und Aufteilung, damit die UVs passen.
python3 tools/retex_village.py <ph_dir>   (ph_dir: Poly-Haven-Texturen <name>_diff.jpg / <name>_nor_gl.jpg, 1k, CC0)
Ersetzt in assets/village: RoundTiles (Dach), Plaster (Putz), Brick, UnevenBrick, WoodTrim (Holz-Trimmblatt), RockTrim.
"""
import sys, os
import numpy as np
from PIL import Image, ImageEnhance, ImageOps

src = sys.argv[1]
V = os.path.join(os.path.dirname(__file__), "..", "assets", "village")
import io, subprocess
ORIG = "3f0ab5b"   # letzter Stand mit den gemalten Original-Texturen → Skript ist beliebig oft ausführbar
def orig(path):
    rel = os.path.relpath(os.path.abspath(path), os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")))
    return Image.open(io.BytesIO(subprocess.run(["git", "show", f"{ORIG}:{rel}"], capture_output=True, check=True, cwd=os.path.join(os.path.dirname(__file__), "..")).stdout))
S = 2048

def ld(n, k="diff", rot=0, size=None):
    im = Image.open(f"{src}/{n}_{k}.jpg").convert("RGB")
    if rot: im = im.rotate(rot, expand=True)
    return im.resize(size or (S, S), Image.LANCZOS)

def tile(n, k, w, h, reps=1.0, rot=0):
    """Fototextur in ein Band w×h kacheln (Höhe des Bandes = reps Kacheln)"""
    base = ld(n, k, rot, (int(h / reps), int(h / reps)))
    out = Image.new("RGB", (w, h))
    for x in range(0, w, base.width):
        for y in range(0, h, base.height): out.paste(base, (x, y))
    return out

def grade(im, sat=0.9, bright=1.0, tint=(1, 1, 1)):
    im = ImageEnhance.Color(im).enhance(sat); im = ImageEnhance.Brightness(im).enhance(bright)
    a = np.array(im).astype(np.float32) * np.array(tint, dtype=np.float32)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))

OUT = 1024   # gespeichert in 1024² (2048² Fotos blähen den Export um ~90 MB auf)
def save(name, diff, nor):
    diff.resize((OUT, OUT), Image.LANCZOS).save(f"{V}/T_{name}_BaseColor.png"); print("ok", name)
    if nor is not None and os.path.exists(f"{V}/T_{name}_Normal.png"): nor.resize((OUT, OUT), Image.LANCZOS).save(f"{V}/T_{name}_Normal.png")

# Dach: Tonziegel
d = grade(ld("clay_roof_tiles"), 0.85, 0.95); n = ld("clay_roof_tiles", "nor_gl")
orig_rt = orig(f"{V}/T_RoundTiles_BaseColor.png")
if orig_rt.mode == "RGBA": d = d.convert("RGBA"); d.putalpha(orig_rt.getchannel("A").resize((S, S)))
save("RoundTiles", d, n)
# Putz: heller Kalkputz mit leichtem Schmutz
p = np.array(ld("plastered_wall_02")).astype(np.float32); r = np.array(ImageOps.grayscale(ld("white_plaster_rough_01"))).astype(np.float32)
p = p * (0.82 + 0.3 * (r[..., None] / max(r.mean(), 1)) * 0.6)
save("Plaster", grade(Image.fromarray(np.clip(p, 0, 255).astype(np.uint8)), 0.9, 1.0, (1.0, 0.97, 0.9)), ld("plastered_wall_02", "nor_gl"))
# Mauersteine
save("Brick", grade(ld("rustic_stone_wall"), 0.85), ld("rustic_stone_wall", "nor_gl"))
save("UnevenBrick", grade(ld("stone_wall"), 0.85), ld("stone_wall", "nor_gl"))
# Holz-Trimmblatt: helle Bretter | dunkle Bretter | Balkenköpfe | Eisenband | Rest unverändert
bands = [(0, 634, "weathered_planks", 90, 1.0, (1.05, 1.0, 0.92)), (634, 1292, "dark_wooden_planks", 0, 1.0, (1, 1, 1)),
         (1292, 1622, "wood_trunk_wall", 0, 0.85, (1, 1, 1)), (1622, 1948, "rusty_metal_02", 0, 0.55, (0.8, 0.8, 0.82))]
od = orig(f"{V}/T_WoodTrim_BaseColor.png").convert("RGB"); on = orig(f"{V}/T_WoodTrim_Normal.png").convert("RGB")
for y0, y1, nm, rot, br, tn in bands:
    h = y1 - y0
    od.paste(grade(tile(nm, "diff", S, h, 1.0 if h > 400 else 0.5, rot), 0.6 if "metal" in nm else 0.9, br, tn), (0, y0))
    on.paste(tile(nm, "nor_gl", S, h, 1.0 if h > 400 else 0.5, rot), (0, y0))
save("WoodTrim", od, on)
# Fels-Trimmblatt: Bruchsteinmauer oben, Steinplatten-Band darunter
od = orig(f"{V}/T_RockTrim_BaseColor.png").convert("RGB"); on = orig(f"{V}/T_RockTrim_Normal.png").convert("RGB")
od.paste(grade(tile("old_stone_wall", "diff", S, 1196, 1.0), 0.85), (0, 0)); on.paste(tile("old_stone_wall", "nor_gl", S, 1196, 1.0), (0, 0))
od.paste(grade(tile("castle_wall_slates", "diff", S, S - 1196, 1.0), 0.8, 0.9), (0, 1196)); on.paste(tile("castle_wall_slates", "nor_gl", S, S - 1196, 1.0), (0, 1196))
save("RockTrim", od, on)

# --- Requisiten (assets/props): gemalte Holzflächen durch Fotoholz ersetzen, Rest entsättigen + Fotokorn ---
from scipy import ndimage
P = os.path.join(os.path.dirname(__file__), "..", "assets", "props")
wood = np.array(tile("weathered_planks", "diff", S, S, 6.0, 90)).astype(np.float32)
wood_dark = np.array(tile("dark_wooden_planks", "diff", S, S, 6.0)).astype(np.float32)
grain = np.array(ImageOps.grayscale(tile("rusty_metal_02", "diff", S, S, 4.0))).astype(np.float32)
grain = grain / grain.mean()
for nm in ["T_Trim_Furniture_BaseColor", "T_Trim_Props_BaseColor", "T_Trim_Metal_BaseColor"]:
    im = orig(f"{P}/{nm}.png"); mode = im.mode
    a = np.array(im.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = a.max(-1); mn = a.min(-1); sat = (mx - mn) / np.maximum(mx, 1)
    lum = a.mean(-1)
    is_wood = (r > g) & (g > b) & (sat > 0.28) & (lum < 200)
    is_wood = ndimage.binary_opening(is_wood, iterations=2)
    # Holz: Fotomaserung, Helligkeit folgt dem Original (Kanten/Rillen bleiben), Farbe gedämpft braun
    shade = lum / np.maximum(ndimage.uniform_filter(lum, 25), 1)
    wsel = np.where((lum < 110)[..., None], wood_dark, wood)
    wl = wsel.mean(-1, keepdims=True)
    target = (lum[..., None] / np.maximum(wl, 1)) * wsel * 0.85
    target *= np.clip(shade, 0.6, 1.3)[..., None]
    out = a.copy()
    out[is_wood] = target[is_wood]
    # alles andere: etwas entsättigen, feines Fotokorn
    gray = out.mean(-1, keepdims=True)
    rest = ~is_wood
    out[rest] = (gray + (out - gray) * 0.7)[rest] * np.clip(grain, 0.93, 1.07)[rest][..., None]
    res = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))
    if mode == "RGBA": res = res.convert("RGBA"); res.putalpha(im.getchannel("A"))
    res.resize((OUT, OUT), Image.LANCZOS).save(f"{P}/{nm}.png"); print("ok", nm)
