# Potong aset tas/koper penumpang (art/source/tas/tas.jpg) -> godot/assets/bags/<id>.png
import os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
img = np.asarray(Image.open(os.path.join(ROOT, "art/source/tas/tas.jpg")).convert("RGB")).astype(int)
BG = np.array([74, 129, 193])
BOX = {
    "koper_besar": (310, 25, 470, 282), "koper_sedang": (540, 45, 685, 282), "koper_kabin": (765, 70, 892, 282),
    "koper_kain": (970, 55, 1110, 282), "ransel_besar": (315, 340, 458, 495), "ransel_harian": (515, 343, 650, 497),
    "duffel": (682, 350, 878, 495), "selempang": (925, 352, 1062, 494), "tote": (1117, 340, 1236, 494),
    "kardus": (312, 555, 452, 686), "belanja": (518, 546, 642, 686), "kanvas": (707, 559, 856, 686),
    "pinggang": (913, 590, 1054, 678), "ransel_anak": (1121, 566, 1232, 685),
}
OUT = os.path.join(ROOT, "godot/assets/bags")
os.makedirs(OUT, exist_ok=True)
for name, (x0, y0, x1, y1) in BOX.items():
    a = img[y0:y1, x0:x1]
    dist = np.abs(a - BG).sum(2)
    lab, _ = ndimage.label(dist < 70)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border)) | (dist < 30)
    fg = ndimage.binary_opening(~bg, iterations=1)
    lab2, n2 = ndimage.label(fg)
    if n2:
        sizes = ndimage.sum(fg, lab2, range(1, n2 + 1))
        fg = np.isin(lab2, [i + 1 for i, s in enumerate(sizes) if s > 80])
    alpha = ndimage.gaussian_filter(fg.astype(float), 0.6)
    rgba = np.dstack([a.astype(np.uint8), (np.clip(alpha * 1.15, 0, 1) * 255).astype(np.uint8)])
    ys, xs = np.where(alpha > 0.1)
    rgba = rgba[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1]
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, name + ".png"))
print("ok")
