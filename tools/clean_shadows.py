# Hapus sisa bayangan lantai (krem) di sekitar kaki sprite karakter berdiri/jalan.
import glob, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SH = np.array([224, 196, 166])
POSES = ["diam", "jalan1", "jalan2", "jalan1b", "jalan2b", "bekerja", "datar", "marah"]
n = 0
for d in sorted(glob.glob(os.path.join(ROOT, "godot/assets/chars/*/"))):
    for p in POSES:
        f = os.path.join(d, p + ".png")
        if not os.path.exists(f):
            continue
        a = np.asarray(Image.open(f).convert("RGBA")).copy()
        h = a.shape[0]
        rgb = a[:, :, :3].astype(int)
        dist = np.abs(rgb - SH).sum(2)
        zone = np.zeros(a.shape[:2], bool)
        zone[int(h * 0.68):] = True
        bgd = np.abs(rgb - np.array([247, 235, 211])).sum(2)
        warm = (rgb[:, :, 0] - rgb[:, :, 2]) > 20
        m = zone & (a[:, :, 3] > 0) & ((dist < 62) | ((bgd < 40) & warm))
        # hanya bercak yang menyentuh tepi transparan (bukan bagian baju/kulit di tengah badan)
        lab, k = ndimage.label(m)
        if k:
            edge = ndimage.binary_dilation(a[:, :, 3] < 30, iterations=5)
            keep = []
            for i in range(1, k + 1):
                ci = lab == i
                ys = np.where(ci.any(1))[0]
                # bercak lantai selalu sampai ke dekat telapak kaki (bukan tas / celemek)
                if (edge & ci).any() and ys.max() > h * 0.9:
                    keep.append(i)
            m = np.isin(lab, keep)
            m = ndimage.binary_dilation(m, iterations=1) & zone & ((dist < 90) | ((bgd < 50) & warm))
            if m.any():
                a[m, 3] = 0
                Image.fromarray(a).save(f)
                n += 1
print("dibersihkan", n)
