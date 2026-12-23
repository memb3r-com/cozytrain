# Hapus gagang/tiang troli abu-abu yang menempel di pose dorong pramugari (troli digambar terpisah).
import os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for n in ["dorong", "dorongb"]:
	p = os.path.join(ROOT, "godot/assets/chars/pemain", n + ".png")
	a = np.asarray(Image.open(p).convert("RGBA")).copy()
	h, w = a.shape[:2]
	rgb = a[:, :, :3].astype(int)
	sat = rgb.max(2) - rgb.min(2)
	lum = rgb.mean(2)
	reg = np.zeros((h, w), bool)
	reg[160:h, 76:] = True
	# logam troli: abu-abu netral (stoking abu-abu kecokelatan & sepatu hitam tidak ikut)
	metal = (sat < 16) & (lum < 215) & (a[:, :, 3] > 0) & reg & ~((lum < 50) & (np.arange(h)[:, None] > 285))
	skin = (rgb[:, :, 0] > 200) & (rgb[:, :, 1] > 140) & (rgb[:, :, 0] - rgb[:, :, 2] > 35)
	near_skin = ndimage.binary_dilation(skin, iterations=2)
	# garis tepi gelap milik tangan tetap
	rm = metal & ~(near_skin & (lum < 90))
	# garis tepi gelap gagang/tiang (bersebelahan dengan logam yang dihapus), kecuali tepi tangan
	near_m = ndimage.binary_dilation(rm, iterations=3)
	navy = (rgb[:, :, 2] > rgb[:, :, 0] + 20)
	edge = near_m & reg & (lum < 110) & (sat < 45) & ~near_skin & ~navy & (a[:, :, 3] > 0)
	rm = rm | edge
	a[rm, 3] = 0
	# sisa potongan kecil yang terlepas
	al = a[:, :, 3] > 0
	lab, k = ndimage.label(al)
	sz = ndimage.sum(al, lab, range(1, k + 1))
	keep = np.isin(lab, np.where(sz >= 40)[0] + 1)
	a[~keep & al, 3] = 0
	Image.fromarray(a).save(p)
	print(n, int(rm.sum()))
