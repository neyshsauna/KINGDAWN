"""Farbgruppen einer Outfit-Textur finden und als Übersichtsbild ausgeben (zur Zuordnung von Hand).
Aufruf: python3 cluster_tex.py <BaseColor.png> <ORM.png> <out_prefix> [k=10]"""
import sys, numpy as np
from PIL import Image, ImageDraw
from sklearn.cluster import KMeans
bc, orm, out = sys.argv[1], sys.argv[2], sys.argv[3]
K = int(sys.argv[4]) if len(sys.argv) > 4 else 10
S = 512
a = np.asarray(Image.open(bc).convert('RGB').resize((S, S), Image.LANCZOS)).astype(np.float32) / 255
o = np.asarray(Image.open(orm).convert('RGB').resize((S, S), Image.LANCZOS)).astype(np.float32) / 255
# Merkmale: Farbe (gewichtet), Helligkeit, Rauheit, Metall
lum = a @ np.array([0.299, 0.587, 0.114])
mx = a.max(-1); mn = a.min(-1); sat = (mx - mn) / (mx + 1e-5)
feat = np.concatenate([a * 1.5, sat[..., None], o[..., 1:2] * 0.8, o[..., 2:3] * 2.0], -1).reshape(-1, 6)
alpha_ok = np.asarray(Image.open(bc).convert('RGBA').resize((S, S)))[..., 3].reshape(-1) > 10
km = KMeans(n_clusters=K, n_init=4, random_state=1).fit(feat[alpha_ok][::3])
lab = km.predict(feat).reshape(S, S)
np.save(out + "_labels.npy", lab)
# Übersicht: jede Gruppe weiß auf dunkel + mittlere Farbe
tiles = []
for k in range(K):
    m = lab == k
    img = (a * 0.25).copy(); img[m] = a[m]
    t = Image.fromarray((img * 255).astype(np.uint8)).resize((256, 256))
    d = ImageDraw.Draw(t); c = tuple(int(x * 255) for x in a[m].mean(0)) if m.any() else (0, 0, 0)
    d.rectangle([0, 0, 60, 28], fill=c); d.text((4, 6), f"{k}: {m.mean()*100:.0f}%", fill=(255, 0, 255))
    d.text((4, 236), f"met {o[...,2][m].mean():.2f} r {o[...,1][m].mean():.2f}", fill=(255, 255, 0))
    tiles.append(t)
sheet = Image.new('RGB', (256 * 5, 256 * ((K + 4) // 5)))
for i, t in enumerate(tiles): sheet.paste(t, ((i % 5) * 256, (i // 5) * 256))
sheet.save(out + "_gruppen.png")
print("OK", out)
