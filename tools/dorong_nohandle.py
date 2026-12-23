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

# rapikan: buang serpihan tipis di sisi kanan (sisa garis gagang/tiang) & tambal celah baris di keliman rok
for n in ["dorong", "dorongb"]:
	p = os.path.join(ROOT, "godot/assets/chars/pemain", n + ".png")
	a = np.asarray(Image.open(p).convert("RGBA")).copy()
	h, w = a.shape[:2]
	al = a[:, :, 3] > 40
	op = ndimage.binary_opening(al, structure=np.ones((3, 3)), iterations=1)
	lab, k = ndimage.label(op)
	sz = ndimage.sum(op, lab, range(1, k + 1))
	body = lab == (int(np.argmax(sz)) + 1)
	body = ndimage.binary_dilation(body, iterations=1)
	xs = np.arange(w)[None, :]
	ys = np.arange(h)[:, None]
	rm = (a[:, :, 3] > 0) & ~body & (xs >= 88) & (ys > 150)
	a[rm, 3] = 0
	# celah 1-3 baris transparan di tengah badan (sambungan frame tengah): isi dari baris di atasnya
	al = a[:, :, 3] > 200
	for y in range(1, h - 3):
		for x in range(w):
			if not al[y, x] and al[y - 1, x]:
				for dy in (1, 2, 3):
					if y + dy < h and al[y + dy, x]:
						for yy in range(y, y + dy):
							a[yy, x] = a[y - 1, x]
						break
	Image.fromarray(a).save(p)
	print("rapi", n, int(rm.sum()))
