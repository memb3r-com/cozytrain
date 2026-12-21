# Potong ikon menu makanan & minuman (art/source/menu/menu.jpg) -> godot/assets/items/<id>.png
import os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
img = np.asarray(Image.open(os.path.join(ROOT, "art/source/menu/menu.jpg")).convert("RGB")).astype(int)
BG = np.array([76, 132, 194])
COLS = [(40, 320), (320, 570), (570, 800), (800, 1060), (1060, 1300)]
ROWS = [(30, 258), (290, 482), (505, 695)]
IDS = [["nasi", "geprek", "sup", "rendang", "cuanki"],
       ["roti", "snack", "gorengan", "miecup", "kue"],
       ["teh", "kopi", "air", "tehkotak", "es"]]
OUT = os.path.join(ROOT, "godot/assets/items")
os.makedirs(OUT, exist_ok=True)
for r, (y0, y1) in enumerate(ROWS):
    for c, (x0, x1) in enumerate(COLS):
        a = img[y0:y1, x0:x1]
        dist = np.abs(a - BG).sum(2)
        near = dist < 70
        lab, _ = ndimage.label(near)
        border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
        bg = np.isin(lab, list(border)) | (dist < 32)
        fg = ndimage.binary_opening(~bg, iterations=1)
        lab2, n2 = ndimage.label(fg)
        if n2:
            sizes = ndimage.sum(fg, lab2, range(1, n2 + 1))
            fg = np.isin(lab2, [i + 1 for i, s in enumerate(sizes) if s > 60])
        # pinggiran lembut
        alpha = ndimage.gaussian_filter(fg.astype(float), 0.6)
        rgba = np.dstack([a.astype(np.uint8), (np.clip(alpha * 1.15, 0, 1) * 255).astype(np.uint8)])
        ys, xs = np.where(alpha > 0.1)
        rgba = rgba[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1]
        im = Image.fromarray(rgba, "RGBA")
        k = 160 / max(im.width, im.height)
        im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
        im.save(os.path.join(OUT, IDS[r][c] + ".png"))
print("ok")
