"""Erzeugt Material-Masken je Outfit und kachelbare Detailtexturen.
Masken (RGBA, 1024): R = Stoff 1 (Hauptstoff), G = Stoff 2 (Zweitstoff), B = Leder, A = Metall. Rest = Haut/unverändert.
Detailtexturen (512, kachelbar): Gewebe-, Leder-, Metall-Normalen + Metall-Kratzer (Rauheit).
Aufruf: python3 make_materials.py <characters-dir> <out-dir> <tmp-dir mit *_labels.npy>
"""
import sys, json, numpy as np
from PIL import Image, ImageFilter

cdir, out, tmp = sys.argv[1], sys.argv[2], sys.argv[3]
rng = np.random.default_rng(7)

# --- Masken aus den Farbgruppen (Zuordnung anhand der 3D-Signalfarben-Prüfung) -------------------
MAP = {
    "Peasant": {"stoff1": [1, 6], "stoff2": [0, 8], "leder": [3, 9, 4, 5], "metall": [2, 7]},
    "Ranger":  {"stoff1": [0, 8], "stoff2": [3], "leder": [2, 5, 6, 7], "metall": [1, 9, 4]},
}
stats = {}
for name, m in MAP.items():
    lab = np.load(f"{tmp}/{name.lower()}_labels.npy")
    base = np.asarray(Image.open(f"{cdir}/T_{name}_BaseColor.png").convert("RGB").resize((512, 512), Image.LANCZOS)).astype(np.float32) / 255
    lum = base @ np.array([0.299, 0.587, 0.114])
    chans = []
    st = {}
    for key in ["stoff1", "stoff2", "leder", "metall"]:
        mk = np.isin(lab, m[key])
        st[key] = float(np.median(lum[mk])) if mk.any() else 0.5     # typische Helligkeit → Schattierung beim Umfärben erhalten
        img = Image.fromarray((mk * 255).astype(np.uint8)).resize((1024, 1024), Image.NEAREST).filter(ImageFilter.GaussianBlur(1.2))
        chans.append(np.asarray(img))
    Image.fromarray(np.stack(chans, -1).astype(np.uint8), "RGBA").save(f"{out}/M_{name}_Mask.png")
    stats[name] = st
json.dump(stats, open(f"{out}/mask_stats.json", "w"), indent=1)

# --- Hilfen: kachelbares Rauschen, Höhe → Normal-Map ---------------------------------------------
N = 512
def tile_noise(scale, octaves=4, seed=0):
    r = np.random.default_rng(seed); acc = np.zeros((N, N)); amp = 1.0; tot = 0
    fy = np.fft.fftfreq(N)[:, None]; fx = np.fft.fftfreq(N)[None, :]; f = np.sqrt(fx ** 2 + fy ** 2)
    for o in range(octaves):
        band = np.exp(-((f * N / scale - 1.0) ** 2) * 2.5)
        z = np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * band).real
        acc += amp * z / (z.std() + 1e-6); tot += amp; amp *= 0.5; scale *= 2
    return acc / tot

def to_normal(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    n = np.stack([-dx, dy, np.ones_like(h)], -1)        # OpenGL-Normalen (Godot)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)

yy, xx = np.mgrid[0:N, 0:N] / N

# Gewebe (Leinwandbindung): Fäden in beide Richtungen, abwechselnd oben/unten, dazu Faserrauschen
T = 32
u, v = xx * T, yy * T
warp = np.abs(np.sin(np.pi * u)) * (0.55 + 0.45 * np.sin(np.pi * v + np.pi * np.floor(u)))
weft = np.abs(np.sin(np.pi * v)) * (0.55 + 0.45 * np.sin(np.pi * u + np.pi * np.floor(v) + np.pi))
weave = np.maximum(warp, weft) + 0.12 * tile_noise(160, 2, 1) + 0.25 * tile_noise(6, 2, 2)
Image.fromarray(to_normal(weave, 6.0)).save(f"{out}/D_Stoff_Normal.png")

# Leder: genarbte Oberfläche (Zellen) + feine Poren + weiche Falten
cells = tile_noise(70, 2, 3); cells = -np.abs(cells)                         # Rillen zwischen den Zellen
pores = tile_noise(220, 1, 4)
wrinkle = tile_noise(8, 2, 5)
leather = cells * 0.7 + pores * 0.12 + wrinkle * 0.5
Image.fromarray(to_normal(leather, 9.0)).save(f"{out}/D_Leder_Normal.png")

# Metall: gehämmerte Dellen + Kratzer (Normal + Rauheit)
dents = tile_noise(10, 3, 6)
scr = np.zeros((N, N))
for _ in range(70):
    x0, y0 = rng.uniform(0, N, 2); ang = rng.uniform(0, np.pi); L = rng.uniform(15, 120); w = rng.uniform(0.15, 0.55)
    t = np.linspace(0, 1, int(L * 2))
    px = (x0 + np.cos(ang) * L * t).astype(int) % N; py = (y0 + np.sin(ang) * L * t).astype(int) % N
    scr[py, px] = np.maximum(scr[py, px], w)
scr = np.asarray(Image.fromarray((scr * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6))).astype(np.float32) / 255
metal_h = dents * 0.6 - scr * 1.2
Image.fromarray(to_normal(metal_h, 5.0)).save(f"{out}/D_Metall_Normal.png")
# Rauheit-Detail: Kratzer glänzender/matter, Dellen leicht variiert (0,5 = neutral)
rough = np.clip(0.5 + scr * 0.35 + dents * 0.08, 0, 1)
Image.fromarray((rough * 255).astype(np.uint8)).save(f"{out}/D_Metall_Rauheit.png")
print("OK", stats)
