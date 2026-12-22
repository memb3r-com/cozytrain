# Pose angkat tanpa koper bawaan → angkat_kosong.png. Game menggambar tas milik penumpang
# di belakang tangan pramugari (posisi BAG_HOLD di npc.gd).
import json, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CH = os.path.join(ROOT, "godot/assets/chars")
A = json.load(open(os.path.join(CH, "anchors.json")))
p = os.path.join(CH, "pemain", "angkat.png")
a = np.asarray(Image.open(p).convert("RGBA")).copy()
h, w = a.shape[:2]
rgb = a[:, :, :3].astype(int)
r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
lum = rgb.mean(2)
skin = (r > 205) & (g > 145) & (b > 105) & (r - b > 35)
cream = (lum > 215) & (rgb.max(2) - rgb.min(2) < 40)
keep = ndimage.binary_dilation(skin | cream, iterations=2)
reg = np.zeros((h, w), bool)
reg[0:140, 95:] = True
# lengan baju krem di bawah tangan (y > 125) tetap; hanya tangan & lengan yang terhubung ke badan
lab, n = ndimage.label(keep & reg)
body = np.zeros_like(keep)
for i in range(1, n + 1):
	m = lab == i
	if m.sum() > 60 and np.where(m)[0].max() > 95:   # potongan tangan (bawah), bukan kilap koper
		body |= m
erase = reg & ~body
a[erase, 3] = 0
# sisa kecil
al = a[:, :, 3] > 0
lab, n = ndimage.label(al)
sz = ndimage.sum(al, lab, range(1, n + 1))
big = np.argmax(sz) + 1
a[(lab != big) & al, 3] = 0
Image.fromarray(a).save(os.path.join(CH, "pemain", "angkat_kosong.png"))
A["pemain"]["angkat_kosong"] = dict(A["pemain"]["angkat"])
json.dump(A, open(os.path.join(CH, "anchors.json"), "w"), indent=1)
