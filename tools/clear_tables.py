# Hapus barang bawaan gambar (cangkir, piring, kue) dari atas meja gerbong, lampu meja tetap.
# Barang di meja sekarang digambar game sesuai pesanan penumpang.
import os, re, cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W = os.path.join(ROOT, "godot/assets/wagons")
SRC = open(os.path.join(ROOT, "godot/scripts/train.gd")).read()


def tables(k):
	m = re.search(r'"%s": \{"tables": \[([0-9, ]+)\]' % k, SRC)
	return [int(v) for v in m.group(1).split(",")]


def wood(a):
	r, g, b = a[..., 2].astype(int), a[..., 1].astype(int), a[..., 0].astype(int)
	lum = (r + g + b) / 3
	return (r > g) & (g > b) & (r - b > 55) & (lum > 60) & (lum < 165)


def process(k):
	p = os.path.join(W, k + ".png")
	im = cv2.imread(p, cv2.IMREAD_UNCHANGED)
	rgb = im[:, :, :3].copy()
	mask = np.zeros(im.shape[:2], np.uint8)
	h, w = im.shape[:2]
	# pusat meja: cari kaki meja abu-abu di bawah permukaan dekat x perkiraan
	lum = rgb.astype(int).mean(2)
	for tx in tables(k):
		# garis tepi bawah meja: deretan piksel cokelat sangat gelap (lebar >= 70 px)
		found = None
		for y in range(270, 330):
			dark = lum[y, max(tx - 80, 0): min(tx + 30, w)] < 80
			# sambungkan celah kecil (garis tepi kadang putus-putus)
			dark = np.convolve(dark.astype(int), np.ones(5, int), "same") > 0
			# run terpanjang
			best, cur, st, bst = 0, 0, 0, 0
			for i2, v in enumerate(dark):
				cur = cur + 1 if v else 0
				if cur > best: best, bst = cur, i2 - cur + 1
			if best >= 45:
				found = (y, max(tx - 80, 0) + bst, max(tx - 80, 0) + bst + best)
				break
		if not found:
			print(k, tx, "meja tidak ketemu"); continue
		ey, x0, x1 = found
		# lebar meja tetap per gerbong; pusat dari lampu (kolom paling terang di atas meja)
		if k == "eko": TW = 0
		else: TW = {"bisnis": 78, "eksekutif": 96, "luxury": 122, "makan": 98}[k]
		reg = rgb[ey - 48: ey - 34, max(tx - 80, 0): min(tx + 30, w)].astype(int)
		br = (reg[:, :, 2] - reg[:, :, 0]).clip(0) * (reg[:, :, 2] > 215)
		cs = br.sum(0)
		if TW == 0:
			lc = (x0 + x1) // 2
		elif cs.max() > 0:
			lc = max(tx - 80, 0) + int(np.argmax(np.convolve(cs, np.ones(9), "same")))
		else:
			lc = (x0 + x1) // 2
		if TW: x0, x1 = lc - TW // 2, lc + TW // 2
		ys = ey - 2          # alas barang (permukaan meja) sedikit di atas tepi gelap
		mc = (x0 + x1) // 2
		lx0, lx1 = mc - 8, mc + 8
		sh = rgb[ys - 46: ys - 30, mc - 6: mc + 6].astype(int)   # BGR
		if not (sh[:, :, 2].mean() > 205 and sh[:, :, 2].mean() - sh[:, :, 0].mean() > 35):
			lx0 = lx1 = mc            # meja tanpa lampu: bersihkan semuanya
		top = ys - 34
		ref = rgb[top - 3: top, x0 - 4: x1 + 4].astype(int).mean(0)
		box = rgb[top: ys + 1, x0 - 4: x1 + 4].astype(int)
		d = np.abs(box - ref[None]).sum(2)
		mk = (d > 45).astype(np.uint8)
		mk[:, (lx0 - (x0 - 4)): (lx1 - (x0 - 4))] = 0
		pass
		mask[top: ys + 1, x0 - 4: x1 + 4] |= mk
		TABLES.setdefault(k, []).append([int((x0 + x1) // 2), int(ys), int(x1 - x0)])
		print(k, "meja", tx, "-> x", x0, x1, "y", ys, "lampu", lx0, lx1)
	mask = cv2.dilate(mask, np.ones((3, 3), np.uint8), iterations=1)
	# isi per baris: interpolasi lurus antara piksel kiri & kanan yang bersih (dinding/permukaan meja
	# hampir rata per baris), ditambah sedikit tekstur kertas supaya tidak terlihat licin
	out = rgb.astype(float)
	rng = np.random.default_rng(1)
	for y in np.where(mask.any(1))[0]:
		row = mask[y] > 0
		x = 0
		while x < w:
			if row[x]:
				x2 = x
				while x2 < w and row[x2]: x2 += 1
				a0 = out[y, max(x - 1, 0)]
				a1 = out[y, min(x2, w - 1)]
				n = x2 - x
				t = (np.arange(n) + 1) / (n + 1)
				out[y, x:x2] = a0[None] * (1 - t[:, None]) + a1[None] * t[:, None] + rng.normal(0, 2.5, (n, 1))
				x = x2
			else:
				x += 1
	out = np.clip(out, 0, 255).astype(np.uint8)
	# haluskan sambungan antar baris sedikit
	bl = cv2.GaussianBlur(out, (3, 3), 0)
	m3 = mask[:, :, None] > 0
	out = np.where(m3, bl, out)
	# kembalikan lampu meja (badan & leher lampu) dari gambar asli, kecuali sisa cangkir putih
	for cx, ys, tw in TABLES.get(k, []):
		x0, x1, y0, y1 = cx - 13, cx + 14, ys - 36, ys + 1
		o = rgb[y0:y1, x0:x1].astype(int)
		lum = o.mean(2)
		sat = o.max(2) - o.min(2)
		cup = (lum > 205) & (sat < 45)
		diff = np.abs(o - out[y0:y1, x0:x1].astype(int)).sum(2) > 12
		m = diff & ~cup
		out[y0:y1, x0:x1][m] = rgb[y0:y1, x0:x1][m]
	im[:, :, :3] = out
	cv2.imwrite(p, im)
	cv2.imwrite("/tmp/mask_%s.png" % k, mask * 255)


import sys, json
TABLES = {}
for k in (sys.argv[1:] or ["eko", "bisnis", "eksekutif", "luxury", "makan"]):
	process(k)

# posisi meja (koordinat PNG gerbong): [tengah x, permukaan y, lebar] untuk menaruh barang pesanan
tp = os.path.join(W, "tables.json")
old = json.load(open(tp)) if os.path.exists(tp) else {}
old.update(TABLES)
json.dump(old, open(tp, "w"), indent=1)
