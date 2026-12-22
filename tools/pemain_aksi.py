# Pose aksi pramugari (pemain): loncat, pukul, tendang, siram, lari.
# Sumber: art/source/pemain/pose_aksi.jpg (latar biru polos, 5 pose berjajar).
import json, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art/source/pemain/pose_aksi.jpg")
CH = os.path.join(ROOT, "godot/assets/chars/pemain")
AP = os.path.join(ROOT, "godot/assets/chars/anchors.json")
A = json.load(open(AP))
img = np.asarray(Image.open(SRC).convert("RGB")).astype(int)
BG = np.array([75, 129, 192])
# kotak kasar tiap pose; di dalamnya diambil komponen terbesar (orangnya saja:
# percikan pukulan, tanaman, tetes air, debu lari & garis gerak dibuang)
CELLS = {"loncat": (30, 130, 292, 600), "pukul": (292, 150, 530, 600), "tendang": (530, 150, 815, 600),
	"siram": (815, 150, 995, 600), "lari": (1062, 150, 1320, 600)}
H_STAND = 398.0   # tinggi pose berdiri di sumber (pukul)
k = A["pemain"]["diam"]["h"] / H_STAND

for name, (x0, y0, x1, y1) in CELLS.items():
	a = img[y0:y1, x0:x1]
	fg = np.abs(a - BG).sum(2) > 70
	fg = ndimage.binary_opening(fg, iterations=1)
	lab, n = ndimage.label(fg)
	sz = ndimage.sum(fg, lab, range(1, n + 1))
	big = int(np.argmax(sz)) + 1
	m = lab == big
	m = ndimage.binary_fill_holes(m) & (m | (np.abs(a - BG).sum(2) > 40))
	alpha = ndimage.gaussian_filter(m.astype(float), 0.6)
	alpha = np.clip((alpha - 0.15) / 0.7, 0, 1)
	# tepi: buang semburat biru latar
	rgb = a.astype(float)
	edge = (alpha > 0) & (alpha < 1)
	rgb[edge] = np.clip((rgb[edge] - BG * (1 - alpha[edge, None])) / np.maximum(alpha[edge, None], 0.3), 0, 255)
	o = np.dstack([rgb.astype(np.uint8), (alpha * 255).astype(np.uint8)])
	ys, xs = np.where(o[:, :, 3] > 10)
	o = o[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1]
	im = Image.fromarray(o, "RGBA")
	im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
	aa = np.asarray(im)
	h, w = aa.shape[:2]
	# jangkar x = tengah badan (baris pinggang), y = telapak kaki terbawah
	band = aa[int(h * 0.35): int(h * 0.55), :, 3] > 120
	cols = np.where(band.any(0))[0]
	ax = float((cols.min() + cols.max()) / 2)
	im.save(os.path.join(CH, name + ".png"))
	A["pemain"][name] = {"ax": ax, "ay": float(h - 2), "w": int(w), "h": int(h)}
	print(name, A["pemain"][name])
json.dump(A, open(AP, "w"), indent=1)

# celana biru di bawah rok (lari & tendang) -> stoking abu-abu seperti pose lain.
# Biru dipisah oleh garis luar gelap: komponen terbesar = rok, komponen di atas = topi; sisanya = kaki.
ST = np.array([113.0, 93.0, 83.0])
def stocking(name):
	p = os.path.join(CH, name + ".png")
	o = np.asarray(Image.open(p).convert("RGBA")).copy()
	h, w = o.shape[:2]
	rgb = o[:, :, :3].astype(float)
	al = o[:, :, 3] > 100
	lum = (rgb[:, :, 0] * 0.3 + rgb[:, :, 1] * 0.59 + rgb[:, :, 2] * 0.11) / 255
	blue = (rgb[:, :, 2] > rgb[:, :, 0] + 25) & (rgb[:, :, 2] > rgb[:, :, 1] + 8) & al & (lum > 0.2)
	lab, n = ndimage.label(blue)
	sz = ndimage.sum(blue, lab, range(1, n + 1))
	cy = ndimage.center_of_mass(blue, lab, range(1, n + 1))
	skirt = int(np.argmax(sz)) + 1
	legs = np.zeros_like(blue)
	for i in range(1, n + 1):
		if i == skirt or cy[i - 1][0] < h * 0.35 or sz[i - 1] < 6: continue
		legs |= lab == i
	# ikut warnai piksel garis tipis di antara potongan kaki
	legs = ndimage.binary_closing(legs, iterations=2) & (rgb[:, :, 2] > rgb[:, :, 0] + 10) & al & ~(lab == skirt)
	ref = np.median(lum[legs])
	new = ST[None, None, :] * np.clip(lum / max(ref, 1e-3), 0.55, 1.35)[:, :, None]
	o[legs, :3] = np.clip(new[legs], 0, 255).astype(np.uint8)
	Image.fromarray(o).save(p)
	print(name, "komponen", n, "kaki px", int(legs.sum()))

stocking("lari")
stocking("tendang")
