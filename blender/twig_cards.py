"""Zweig-Karten für Bäume aus Foto-Blättern (Poly Haven, CC0) zusammensetzen.
python3 twig_cards.py <blätter_diff.png> <blätter_alpha.png> <out_dir>
Ergibt twig_leaf.png (2×2 Varianten Laubzweige, RGBA 1024²) und twig_pine.png (2×2 Nadelzweige, gezeichnet).
"""
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance
from scipy import ndimage

diff, alpha, out = sys.argv[1], sys.argv[2], sys.argv[3]
D = Image.open(diff).convert("RGB"); A = Image.open(alpha).convert("L")
lab, n = ndimage.label(np.array(A) > 128)
leaves = []
for i, s in enumerate(ndimage.find_objects(lab)):
    h, w = s[0].stop - s[0].start, s[1].stop - s[1].start
    if h < 300: continue
    rgba = D.crop((s[1].start, s[0].start, s[1].stop, s[0].stop)).convert("RGBA")
    m = (lab[s] == i + 1).astype(np.uint8) * 255
    rgba.putalpha(Image.fromarray(m))
    leaves.append(rgba)   # Spitze oben, Stiel unten
print(len(leaves), "Blätter")

S = 512
def bezier(p0, p1, p2, t):
    return ((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1])

def leaf_twig(seed):
    random.seed(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    p0 = (S * 0.5, S * 0.98); p2 = (S * random.uniform(0.4, 0.6), S * 0.12); p1 = (S * random.uniform(0.3, 0.7), S * 0.55)
    dr = ImageDraw.Draw(img)
    pts = [bezier(p0, p1, p2, t / 20) for t in range(21)]
    for k in range(20):
        dr.line([pts[k], pts[k + 1]], fill=(70, 52, 34, 255), width=max(2, int(7 - k * 0.3)))
    order = []
    for k in range(34):
        t = 0.12 + 0.88 * k / 33
        side = 1 if k % 2 else -1
        order.append((t, side))
    order.sort(key=lambda x: -x[0])   # hintere (obere) zuerst, vordere überdecken
    for t, side in order:
        x, y = bezier(p0, p1, p2, t)
        lf = random.choice(leaves)
        sc = random.uniform(0.28, 0.4) * (0.75 + 0.35 * t)
        lw, lh = int(lf.width * sc), int(lf.height * sc)
        l2 = lf.resize((max(lw, 2), max(lh, 2)), Image.LANCZOS)
        l2 = ImageEnhance.Brightness(l2).enhance(random.uniform(0.78, 1.12))
        ang = side * random.uniform(25, 70) if t < 0.95 else random.uniform(-10, 10)
        rot = l2.rotate(-ang, expand=True, resample=Image.BICUBIC)
        # Stiel (unten an der Blattmitte) an den Zweig setzen
        cx, cy = rot.width / 2, rot.height / 2
        dx = math.sin(math.radians(ang)) * lh / 2; dy = -math.cos(math.radians(ang)) * lh / 2
        img.alpha_composite(rot, (int(x + dx - cx), int(y + dy - cy)))
    return img

def pine_twig(seed):
    random.seed(seed)
    big = Image.new("RGBA", (S * 2, S * 2), (0, 0, 0, 0)); dr = ImageDraw.Draw(big)
    p0 = (S, S * 1.96); p2 = (S * random.uniform(0.85, 1.15), S * 0.15); p1 = (S * random.uniform(0.7, 1.3), S * 1.1)
    pts = [bezier(p0, p1, p2, t / 40) for t in range(41)]
    for k in range(40):
        dr.line([pts[k], pts[k + 1]], fill=(68, 50, 34, 255), width=10)
    for k in range(40):
        x, y = pts[k]
        for j in range(26):
            side = 1 if j % 2 else -1
            ln = random.uniform(150, 250) * (1.0 - 0.45 * k / 40)
            ang = math.radians(side * random.uniform(35, 80) - 15)
            ex, ey = x + math.sin(ang) * ln, y - math.cos(ang) * ln
            g = random.randint(55, 95)
            col = (int(g * 0.42), g, int(g * 0.38), 255)
            if random.random() < 0.15: col = (int(g * 0.6), int(g * 1.1), int(g * 0.45), 255)
            dr.line([(x, y), (ex, ey)], fill=col, width=5)
    return big.resize((S, S), Image.LANCZOS)

for name, fn in [("twig_leaf", leaf_twig), ("twig_pine", pine_twig)]:
    atlas = Image.new("RGBA", (S * 2, S * 2), (0, 0, 0, 0))
    for i in range(4):
        atlas.paste(fn(i * 7 + 3), ((i % 2) * S, (i // 2) * S))
    # Farbe in transparente Ränder ausdehnen (keine dunklen Säume beim Mipmapping)
    arr = np.array(atlas).astype(np.float32)
    a = arr[..., 3] > 0
    idx = ndimage.distance_transform_edt(~a, return_distances=False, return_indices=True)
    arr[..., :3] = arr[idx[0], idx[1], :3]
    Image.fromarray(arr.astype(np.uint8)).save(f"{out}/{name}.png")
    print("ok", name)
