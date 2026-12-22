# Potong sheet pose pengacau (8 sel: diam, jalan1, jalan2, duduk, bekerja/aksi, lari, datar, marah/tertangkap).
# Sumber: art/source/kacau/sheet_<id>.jpg  → godot/assets/chars/kacau_<id>/<pose>.png  (+ anchors.json)
import json, glob, os, re
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "godot/assets/chars")
# fungsi cutout() sama dengan tools/crop_art.py
src = open(os.path.join(ROOT, "tools/crop_art.py")).read()
exec(src[: src.index("\ndef main")])
POSES = ["diam", "jalan1", "jalan2", "duduk", "bekerja", "lari", "datar", "marah"]


def _runs(row):
	runs, st = [], None
	for x in range(1, len(row)):
		if row[x] and not row[x - 1]: st = x
		if not row[x] and row[x - 1] and st is not None:
			if x - st > 120: runs.append((st, x))
			st = None
	return runs


def cells(a):
	h, w, _ = a.shape
	page = a[5, 5]
	diff = np.abs(a - page).sum(2) > 9
	# atas-bawah sel: garis tegak di margin kiri sel pertama (belum ada gambar karakter)
	ym = h // 2
	r0 = _runs(ndimage.binary_closing(diff[ym - 3: ym + 3].all(0), iterations=3))
	x = r0[0][0] + 6
	col = ndimage.binary_closing(diff[:, x - 2: x + 2].all(1), iterations=3)
	lab, n = ndimage.label(col)
	ys = np.where(lab == lab[ym])[0]
	y0, y1 = int(ys.min()), int(ys.max()) + 1
	# kiri-kanan tiap sel: baris dekat tepi atas sel (di atas kepala karakter)
	runs = _runs(diff[y0 + 8: y0 + 14].all(0))
	return runs, y0, y1


A = json.load(open(os.path.join(OUT, "anchors.json")))
for f in sorted(glob.glob(os.path.join(ROOT, "art/source/kacau/sheet_*.jpg"))):
	kid = os.path.basename(f)[6:-4]
	role = "kacau_" + kid
	img = Image.open(f).convert("RGB")
	a = np.asarray(img).astype(int)
	runs, y0, y1 = cells(a)
	assert len(runs) == 8, (kid, runs, y0, y1)
	os.makedirs(os.path.join(OUT, role), exist_ok=True)
	info = {}
	anchor_x = None
	for j, (x0, x1) in enumerate(runs):
		cell = img.crop((x0 + 4, y0 + 4, x1 - 4, y1 - 4))
		spr, fg = cutout(cell)
		ys, xs = np.nonzero(fg)
		bx0, bx1, by0, by1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
		low = fg[int(by0 + (by1 - by0) * 0.7):by1]
		lx = np.nonzero(low)[1]
		ax = float((lx.min() + lx.max()) / 2)
		if j == 0: anchor_x = ax
		# pose jalan/lari: jangkar = tengah badan (pinggang), bukan rata-rata kaki
		if POSES[j] in ("jalan1", "jalan2", "lari", "bekerja", "duduk"):
			band = fg[int(by0 + (by1 - by0) * 0.35): int(by0 + (by1 - by0) * 0.5)]
			bx = np.nonzero(band)[1]
			ax = float(np.median(bx))
		pad = 2
		box = (max(bx0 - pad, 0), max(by0 - pad, 0), min(bx1 + pad, fg.shape[1]), min(by1 + pad, fg.shape[0]))
		out = spr.crop(box)
		out.save(os.path.join(OUT, role, POSES[j] + ".png"))
		info[POSES[j]] = {"ax": round(ax - box[0], 1), "ay": round(float(by1 - box[1]), 1), "w": int(out.width), "h": int(out.height)}
	A[role] = info
	print(role, runs[0], y0, y1, info["diam"])
json.dump(A, open(os.path.join(OUT, "anchors.json"), "w"), indent=1)
