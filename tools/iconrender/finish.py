# Zuschneiden + Kontur/Schatten; Übersichtsbogen alt/neu
import cv2, numpy as np, glob, os, sys, json
R = '/home/claude/iconrender/'
SRC = R + 'all/'; FIN = R + 'final/'
os.makedirs(FIN, exist_ok=True)
for f in glob.glob(SRC + '*.png'):
    im = cv2.imread(f, -1); a = im[:, :, 3]
    ys, xs = np.where(a > 8)
    if len(ys) == 0: print('LEER', f); continue
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    s = int(max(y1 - y0, x1 - x0) * 1.12) + 2; cy, cx = (y0 + y1) // 2, (x0 + x1) // 2
    pad = np.zeros((256 + 2 * s, 256 + 2 * s, 4), np.uint8); pad[s:s + 256, s:s + 256] = im
    c = pad[cy + s - s // 2:cy + s - s // 2 + s, cx + s - s // 2:cx + s - s // 2 + s]
    im = cv2.resize(c, (256, 256), interpolation=cv2.INTER_AREA).astype(np.float32) / 255; a = im[:, :, 3]
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)); ol = cv2.dilate(a, k)
    sh = cv2.GaussianBlur(ol, (0, 0), 5); sh = np.roll(np.roll(sh, 5, 0), 3, 1) * 0.5
    ba = np.maximum(sh, ol * 0.8); base = np.zeros_like(im[:, :, :3]) + np.array([0.05, 0.04, 0.04], np.float32)
    rgb = im[:, :, :3] * a[..., None] + base * (1 - a[..., None]); oa = a + ba * (1 - a)
    cv2.imwrite(FIN + os.path.basename(f), (np.dstack([rgb, oa]) * 255).clip(0, 255).astype(np.uint8))
NM = {}
import re
src = open('/home/claude/kingdawn/godot/scripts/survival.gd').read()
for k, v in re.findall(r'"(\w+)": "([^"]+)"', src[src.index('const NM'):src.index('## Tragkraft')]): NM[k] = v
NM.update({'food': 'Essen', 'scar': 'Dampfwagen', 'tmap': 'Schatzkarte'})
order = [e['out'] for e in json.load(open(R + 'list.json'))]
O = '/home/claude/kingdawn/godot/assets/ui/icons/'
cell = 104; cols = 10
rows = (len(order) + cols - 1) // cols
sheet = np.zeros((rows * (cell * 2 + 34) + 10, cols * (cell + 12) + 10, 3), np.uint8); sheet[:] = (34, 28, 22)
def blend(p, sz):
    im = cv2.imread(p, -1)
    if im is None: return np.zeros((sz, sz, 3), np.uint8)
    im = cv2.resize(im, (sz, sz), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
    bg = np.full((sz, sz, 3), (0.13, 0.10, 0.08), np.float32); a = im[:, :, 3:4]
    return ((im[:, :, :3] * a + bg * (1 - a)) * 255).astype(np.uint8)
for i, k in enumerate(order):
    r, c = divmod(i, cols); x = 10 + c * (cell + 12); y = 10 + r * (cell * 2 + 34)
    sheet[y:y + cell, x:x + cell] = blend(O + k + '.png', cell)
    sheet[y + cell + 4:y + 2 * cell + 4, x:x + cell] = blend(FIN + k + '.png', cell)
    cv2.putText(sheet, NM.get(k, k)[:15], (x, y + 2 * cell + 22), cv2.FONT_HERSHEY_SIMPLEX, 0.4, (230, 225, 215), 1, cv2.LINE_AA)
cv2.imwrite(R + 'alle_icons.jpg', sheet, [cv2.IMWRITE_JPEG_QUALITY, 88])
h = sheet.shape[0] // 2
cv2.imwrite(R + 'alle_a.jpg', sheet[:5 * (cell * 2 + 34) + 10]); cv2.imwrite(R + 'alle_b.jpg', sheet[5 * (cell * 2 + 34):])
print(len(order), sheet.shape)
