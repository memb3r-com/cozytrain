# Gerbong kosong ("cangkang") untuk fitur Decor: semua kursi, meja, lampu, tanaman, karpet & pajangan
# dihapus dari ilustrasi asli (art/source/gerbong/*.jpg), dinding & lantainya dibangun ulang.
# Hasil: godot/assets/wagons/<jenis>.png (alpha badan gerbong tetap). Item terpisah: tools/decor_items.py
import json, os, sys
import cv2
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W = os.path.join(ROOT, "godot/assets/wagons")
META = json.load(open(os.path.join(W, "wagons.json")))
rng = np.random.default_rng(7)


def src(k):
	a = META[k]
	im = np.asarray(Image.open(os.path.join(ROOT, "art/source/gerbong", k + ".jpg")).convert("RGB")).astype(np.float32)
	return im[a["oy"]:a["oy"] + a["h"], a["ox"]:a["ox"] + a["w"]].copy()


def grain(h, w, s=2.2):
	"""tekstur kertas cat air: butiran halus + bercak lembut"""
	n = cv2.GaussianBlur(rng.normal(0, 1, (h, w)).astype(np.float32), (0, 0), 0.8) * s * 1.6
	b = cv2.resize(rng.normal(0, 1, (max(h // 14, 2), max(w // 22, 2))).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC)
	return (n + b * s * 0.8)[:, :, None]


def ri(a, box, side="lr", n=6, soft=True):
	"""isi kotak baris per baris: peralihan dari warna di kiri ke warna di kanan kotak"""
	x0, y0, x1, y1 = box
	L = np.median(a[y0:y1, max(x0 - n, 0):x0], 1) if "l" in side else None
	R = np.median(a[y0:y1, x1:x1 + n], 1) if "r" in side else None
	if L is None: L = R
	if R is None: R = L
	t = np.linspace(0, 1, x1 - x0, dtype=np.float32)
	t = (t * t * (3 - 2 * t))[None, :, None]
	a[y0:y1, x0:x1] = L[:, None] * (1 - t) + R[:, None] * t + grain(y1 - y0, x1 - x0, 1.6)


def vi(a, box, n=6, mode="t"):
	"""isi kotak kolom per kolom dari atas ("t"), bawah ("b") atau keduanya: serat kayu tegak tetap menyambung"""
	x0, y0, x1, y1 = box
	T = np.median(a[y0 - n:y0, x0:x1], 0) if "t" in mode else None
	B = np.median(a[y1:y1 + n, x0:x1], 0) if "b" in mode else None
	if T is None: T = B
	if B is None: B = T
	t = np.linspace(0, 1, y1 - y0, dtype=np.float32)[:, None, None]
	a[y0:y1, x0:x1] = T[None] * (1 - t) + B[None] * t + grain(y1 - y0, x1 - x0, 1.6)


def cpf(a, dst, sx, fl=14, fr=0):
	"""salin kotak dari kolom sx dengan tepi kiri/kanan yang melebur"""
	x0, y0, x1, y1 = dst
	s = a[y0:y1, sx:sx + x1 - x0].copy()
	m = np.ones(x1 - x0, np.float32)
	if fl: m[:fl] = np.linspace(0, 1, fl)
	if fr: m[-fr:] = np.minimum(m[-fr:], np.linspace(1, 0, fr))
	m = m[None, :, None]
	a[y0:y1, x0:x1] = a[y0:y1, x0:x1] * (1 - m) + s * m


def sc(a, box, sx, side="lr"):
	"""tambal pemandangan jendela dengan potongan lain di baris yang sama; warna tiap baris disamakan dengan tepinya"""
	x0, y0, x1, y1 = box
	w = x1 - x0
	p = a[y0:y1, sx:sx + w].copy()
	g = lambda v: cv2.GaussianBlur(v[:, None], (1, 0) if False else (1, 9), 2.5)[:, 0] if v.ndim == 1 else np.stack([cv2.GaussianBlur(v[:, c:c + 1], (1, 9), 2.5)[:, 0] for c in range(3)], 1)
	L = g(np.median(a[y0:y1, x0 - 4:x0], 1) - p[:, :4].mean(1)) if "l" in side else None
	R = g(np.median(a[y0:y1, x1:x1 + 4], 1) - p[:, -4:].mean(1)) if "r" in side else None
	if L is None: L = np.zeros_like(R)
	if R is None: R = np.zeros_like(L)
	t = np.linspace(0, 1, w, dtype=np.float32)[None, :, None]
	a[y0:y1, x0:x1] = p + L[:, None] * np.clip(1 - t * 2, 0, 1) + R[:, None] * np.clip(t * 2 - 1, 0, 1)


def boards(a, segs, y0=117, y1=127):
	"""papan rak bersih: baris papan diambil dari ujung tiap papan yang tidak tertutup koper"""
	for x0, x1 in segs:
		ri(a, (x0 + 5, y0, x1 - 5, y1), "l", n=3)


def cp(a, dst, sxy, flip=False, b=None):
	"""salin kotak (tujuan dst, titik kiri-atas sumber sxy) dari gambar b (bawaan: a sendiri)"""
	x0, y0, x1, y1 = dst
	s = (a if b is None else b)[sxy[1]:sxy[1] + y1 - y0, sxy[0]:sxy[0] + x1 - x0].copy()
	a[y0:y1, x0:x1] = s[:, ::-1] if flip else s


def tint(p, target):
	m = np.median(p.reshape(-1, 3), 0)
	return p * (np.asarray(target, np.float32) / m)


REST = src("restorasi")
SLP = src("sleeper")
LUX = src("luxury")


def floor(a, x0, x1, y0, y1, col):
	"""lantai papan kayu bersih (dari Gerbong Restorasi), diwarnai sesuai gerbongnya"""
	h = y1 - y0
	base = REST[377:426, 775:1186]                      # baris bersih (di bawah konter)
	need = h - base.shape[0]
	if need > 0:
		up = cv2.resize(REST[377:402, 775:1186][:, ::-1], (411, need), interpolation=cv2.INTER_AREA if need < 30 else cv2.INTER_CUBIC)
		p = np.concatenate([up, base], 0)
	else:
		p = base[-h:]
	p = np.concatenate([p, p[:, ::-1]], 1)
	p = np.tile(p, (1, 3, 1))[:, 120:120 + x1 - x0]
	# cahaya di lantai diratakan sedikit supaya tidak terlihat berulang
	low = cv2.GaussianBlur(p, (0, 0), 40)
	p = p - low * 0.75 + np.median(low.reshape(-1, 3), 0) * 0.75
	p = tint(p, col)
	sh = np.clip(np.arange(h) / 9.0, 0, 1)[:, None, None]
	a[y0:y1, x0:x1] = p * (0.72 + 0.28 * sh)


def wall(a, x0, x1, y0, y1, cols, planks=0, line=0.80):
	"""dinding bawah: warna tiap baris diambil dari kolom bersih, opsional garis papan tegak"""
	prof = np.mean([np.median(a[y0:y1, c0:c1], 1) for c0, c1 in cols], 0)
	w = x1 - x0
	p = np.repeat(prof[:, None], w, 1) + grain(y1 - y0, w, 2.4)
	if planks:
		x = 0
		sk = int(planks[1])            # baris tempat papan berhenti (lis bawah)
		top = int(planks[2]) if len(planks) > 2 else 0
		while x < w:
			f = 1 + rng.normal(0, 0.018)
			p[top:sk, x:x + int(planks[0])] *= f
			p[top:sk, x:x + 1] *= line
			if x + 1 < w: p[top:sk, x + 1:x + 2] *= 1.03
			x += int(planks[0])
	a[y0:y1, x0:x1] = p


def door_l(a, k, col=None):
	"""pintu kayu kiri dari Sleeper (yang tidak terhalang apa pun)"""
	dx = META[k]["ox"] - META["sleeper"]["ox"]
	x0, x1 = 40 - dx, 98 - dx
	y0, y1 = 112, 350
	p = SLP[y0:y1, 40:98].copy()
	if col is not None:
		ref = np.median(SLP[205:300, 55:85].reshape(-1, 3), 0)
		wood = p[:, :, 0] - p[:, :, 2] > 30
		q = p * (np.asarray(col, np.float32) / ref)
		wood[14:86, 12:48] = False
		p[wood] = q[wood]
	a[y0:y1, x0:x1] = p


def door_r(a, k):
	"""pintu putih kanan dari Luxury"""
	dx = META[k]["ox"] - META["luxury"]["ox"]
	x0, x1 = 1289, 1343
	a[113:352, x0 - dx:x1 - dx] = LUX[113:352, x0:x1]


def molding(a, boxes):
	"""lis emas berlekuk di dinding Luxury"""
	S = 4
	h, w = a.shape[:2]
	for (x0, y0, x1, y1) in boxes:
		pad = 4
		im = Image.new("L", ((x1 - x0 + 2 * pad) * S, (y1 - y0 + 2 * pad) * S), 0)
		im2 = im.copy()
		c = 8
		def path(e):
			X0, Y0, X1, Y1 = pad + e, pad + e, x1 - x0 + pad - e, y1 - y0 + pad - e
			return [((X0 + c) * S, Y0 * S), ((X1 - c) * S, Y0 * S), ((X1 - c) * S, (Y0 + c * .55) * S), (X1 * S, (Y0 + c) * S), (X1 * S, (Y1 - c) * S), ((X1 - c) * S, (Y1 - c * .55) * S), ((X1 - c) * S, Y1 * S), ((X0 + c) * S, Y1 * S), ((X0 + c) * S, (Y1 - c * .55) * S), (X0 * S, (Y1 - c) * S), (X0 * S, (Y0 + c) * S), ((X0 + c) * S, (Y0 + c * .55) * S), ((X0 + c) * S, Y0 * S)]
		ImageDraw.Draw(im).line(path(0), fill=255, width=int(3.4 * S), joint="curve")
		ImageDraw.Draw(im2).line(path(0), fill=255, width=int(1.6 * S), joint="curve")
		sz = (x1 - x0 + 2 * pad, y1 - y0 + 2 * pad)
		dark = np.asarray(im.resize(sz, Image.LANCZOS)).astype(np.float32)[:, :, None] / 255
		gold = np.asarray(im2.resize(sz, Image.LANCZOS)).astype(np.float32)[:, :, None] / 255
		r = a[y0 - pad:y1 + pad, x0 - pad:x1 + pad]
		r[:] = r * (1 - dark * .75) + np.array([112, 66, 32]) * dark * .75
		r[:] = r * (1 - gold) + np.array([214, 160, 84]) * gold


def rack_clear(a, k, clusters, y0=70, y1=122):
	for c in clusters:
		x0, x1 = c[0], c[1]
		side = c[2] if len(c) > 2 else "lr"
		ri(a, (x0, y0, x1, y1), side)


def eko():
	k = "eko"; a = src(k)
	rack_clear(a, k, [(154, 257), (304, 464), (511, 672), (716, 873), (923, 1080), (1127, 1281)], 76, 118)
	boards(a, [(100, 264), (299, 470), (505, 676), (711, 881), (917, 1088), (1123, 1288)])
	cp(a, (424, 118, 470, 146), (424 + 412, 118))          # kain menjuntai di rak
	cp(a, (1212, 118, 1262, 146), (1212 - 412, 118))
	for x in (281, 487, 693, 899, 1105): ri(a, (x - 20, 147, x + 20, 258), n=3)
	for x in (178, 384, 590, 1002, 1208): ri(a, (x - 26, 234, x + 26, 258), n=4)
	sc(a, (130, 200, 164, 246), 168, "r"); sc(a, (334, 212, 368, 246), 376, "r"); sc(a, (540, 204, 568, 246), 576, "r"); sc(a, (1018, 204, 1054, 246), 972, "l")
	for b in ((130, 164), (334, 368), (540, 568)): ri(a, (b[0], 245, b[1], 257), "r", n=3)
	ri(a, (1018, 245, 1054, 257), "l", n=3)
	floor(a, 41, 1346, 350, 418, (205, 155, 105))
	door_l(a, k, (184, 126, 84)); door_r(a, k)
	wall(a, 99, 1289, 257, 358, [(346, 351), (213, 217)])
	return a


def bisnis():
	k = "bisnis"; a = src(k)
	rack_clear(a, k, [(96, 290), (340, 534), (588, 788), (832, 1039)], 76, 118)
	rack_clear(a, k, [(1080, 1283, "l")], 84, 118)
	boards(a, [(94, 296), (337, 543), (584, 791), (831, 1039), (1079, 1282)])
	for x in (192, 440, 687, 934, 1181):
		ri(a, (x - 9, 48, x + 9, 122), n=4)
		ri(a, (x - 26, 122, x + 26, 174), n=5)
		ri(a, (x - 28, 234, x + 28, 260), n=4)
	for x in (316, 563, 811, 1058): ri(a, (x - 26, 148, x + 26, 258), n=3)
	cpf(a, (1196, 124, 1266, 234), 1196 - 247); vi(a, (30, 296, 37, 420), mode="tb")
	ri(a, (1276, 78, 1292, 113), n=3)
	floor(a, 36, 1338, 350, 418, (188, 134, 88))
	door_l(a, k, (176, 118, 76)); door_r(a, k)
	wall(a, 94, 1282, 257, 361, [(480, 492)], (12, 88, 4))
	return a


def eksekutif():
	k = "eksekutif"; a = src(k)
	rack_clear(a, k, [(100, 352), (408, 662), (722, 972), (1028, 1272)], 72, 118)
	boards(a, [(97, 355), (405, 664), (715, 975), (1025, 1282)], 116, 125)
	cp(a, (786, 116, 838, 146), (786 - 309, 116))
	for x in (380, 689, 998): vi(a, (x - 38, 146, x + 38, 256))
	for x in (225, 535, 844, 1153): ri(a, (x - 28, 232, x + 28, 264), n=4)
	sc(a, (143, 186, 184, 244), 192, "r"); sc(a, (262, 214, 309, 244), 205, "l"); sc(a, (463, 222, 492, 244), 504); sc(a, (578, 196, 616, 244), 535, "l")
	sc(a, (762, 212, 808, 244), 818, "r"); sc(a, (884, 196, 926, 244), 838, "l"); sc(a, (1066, 212, 1118, 244), 1124, "r"); sc(a, (1178, 146, 1229, 226), 1122, "l")
	ri(a, (1196, 128, 1216, 146), n=3)
	for b in ((142, 184), (262, 308), (463, 492), (580, 617), (762, 808), (886, 925), (1068, 1116)): ri(a, (b[0], 243, b[1], 257), n=3)
	vi(a, (28, 296, 37, 420), mode="tb")
	floor(a, 36, 1342, 341, 432, (190, 136, 90))
	door_l(a, k, (160, 102, 62)); door_r(a, k)
	vi(a, (95, 150, 116, 256)); vi(a, (1262, 150, 1285, 256))
	wall(a, 95, 1285, 256, 349, [(468, 482)], (13, 74, 11))
	return a


def luxury():
	k = "luxury"; a = src(k); o = a.copy()
	rack_clear(a, k, [(114, 450), (526, 862), (938, 1274)], 72, 118)
	boards(a, [(110, 452), (524, 866), (936, 1279)], 116, 125)
	cp(a, (806, 116, 870, 146), (806 - 411, 116))
	sc(a, (294, 214, 338, 240), 342); ri(a, (296, 239, 336, 262), "r", n=4)
	for x in (283, 694, 1106): ri(a, (x - 30, 230, x + 30, 262), n=4)
	vi(a, (36, 262, 45, 432), mode="tb")
	for x in (489, 900):
		vi(a, (x - 62, 148, x + 62, 246))
		vi(a, (x - 62, 148, x - 28, 246)); vi(a, (x + 28, 148, x + 62, 246))
		a[132:228, x - 27:x - 14] = o[132:228, x - 27:x - 14]; a[132:228, x + 14:x + 27] = o[132:228, x + 14:x + 27]
		ri(a, (x - 14, 148, x + 14, 210), n=3); vi(a, (x - 14, 206, x + 14, 228))
		a[226:242, x - 28:x + 28] = o[114:130, x - 28:x + 28][::-1]
	vi(a, (98, 140, 143, 246)); vi(a, (1250, 140, 1290, 246))
	floor(a, 44, 1346, 341, 434, (186, 132, 86))
	door_l(a, k); door_r(a, k)
	prof = np.median(o[246:258, 204:212], 1)
	for x0, x1 in ((98, 146), (424, 556), (835, 967), (1246, 1290)): a[246:258, x0:x1] = prof[:, None] + grain(12, x1 - x0, 1.6)
	wall(a, 98, 1290, 258, 349, [(204, 212)])
	n = 6
	xs = np.linspace(112, 1276, n * 2 + 1)
	molding(a, [(int(xs[i]) + 6, 270, int(xs[i + 1]) - 6, 324) for i in range(n * 2)])
	return a


def makan():
	k = "makan"; a = src(k); o = a.copy(); w = a.shape[1]
	EKO = src("eko")
	# rak kawat berisi koper → papan rak kayu kosong
	for x0, x1 in ((412, 648), (1032, 1262)):
		ri(a, (x0, 68, x1, 122), "l" if x0 > 1000 else "lr")
	ri(a, (440, 54, 494, 70), n=4); ri(a, (1070, 54, 1122, 70), n=4); ri(a, (1262, 68, 1292, 146), "l")
	bd = EKO[122:131, 711:881].copy(); bd[:, 10:-10] = bd[:, 6:7]; bd[0] = bd[1] * .6
	for x0, x1 in ((415, 645), (1040, 1274)):
		m = np.repeat(bd[:, 40:41], x1 - x0 - 20, 1) + grain(9, x1 - x0 - 20, 1.6)
		a[99:108, x0:x1] = np.concatenate([bd[:, :10], m, bd[:, -10:]], 1)
	for x in (526, 858, 1155):
		ri(a, (x - 9, 40, x + 9, 99 if x != 858 else 122), n=4)
		ri(a, (x - 28, 112 if x != 858 else 118, x + 28, 178), n=4)
	for x in (569, 864, 1158): ri(a, (x - 28, 230, x + 28, 262), n=4)
	sc(a, (462, 200, 520, 244), 530, "r"); ri(a, (464, 243, 520, 257), "r")
	sc(a, (763, 196, 826, 244), 832, "r"); ri(a, (766, 243, 826, 257), "r")
	sc(a, (1186, 200, 1232, 244), 1134, "l"); ri(a, (1186, 243, 1232, 257), "l")
	# tirai yang tertutup sandaran bangku: salin dari jendela ketiga
	for x0 in (424, 734): a[196:258, x0:x0 + 36] = a[196:258, x0 + (620 if x0 == 424 else 310):][:, :36]
	cap = np.median(o[246:258, 641:646], 1)
	for x0, x1 in ((649, 734), (959, 1044), (364, 424), (1257, 1292)):
		vi(a, (x0, 146, x1, 247))
		a[246:258, x0:x1] = cap[:, None] + grain(12, x1 - x0, 1.6)
	a[206:258, 342:377] = o[206:258, 342:377]          # uap kopi
	vi(a, (24, 290, 37, 432), mode="tb")
	a[38:114, 1281:1340] = a[38:114, w - 1340:w - 1281][:, ::-1]
	floor(a, 36, 1338, 350, 434, (214, 163, 110))
	door_l(a, k, (184, 124, 80)); door_r(a, k)
	wall(a, 384, 1284, 257, 361, [(628, 636)], (13, 88, 5))
	wall(a, 78, 100, 252, 361, [(628, 636)])
	# konter bar: panel kiri yang tertutup papan menu & tanaman disalin dari panel kedua
	c = o.copy()
	c[278:383, 97:178] = o[278:383, 178:259]
	c[292:368, 86:97] = np.median(o[282:290, 86:97], 0)[None] + grain(76, 11, 1.5)
	ri(c, (86, 368, 100, 383), "r")
	poly = Image.new("L", (w, a.shape[0]), 0)
	ImageDraw.Draw(poly).polygon([(82, 266), (102, 257), (102, 180), (182, 180), (182, 250), (200, 250), (200, 214), (236, 214), (240, 250), (246, 222), (290, 222), (296, 236), (300, 222), (336, 226), (344, 240), (346, 208), (376, 210), (376, 256), (390, 258), (391, 268), (386, 276), (386, 366), (382, 372), (360, 379), (88, 379), (88, 279), (82, 276)], fill=255)
	m = (cv2.GaussianBlur(np.asarray(poly), (3, 3), 0).astype(np.float32) / 255)[:, :, None]
	m[:252] = 0                                    # barang di atas konter sudah ada di gambar dinding
	a[:] = a * (1 - m) + c * m
	return a


def sleeper():
	"""ranjang & tirainya tetap (tempat tidur penumpang); karpet, tanaman, lampu dinding & tempat sampah dilepas"""
	k = "sleeper"; a = src(k)
	for x0, x1 in ((464, 503), (879, 914)):
		vi(a, (x0, 261, x1, 346)); ri(a, (x0, 345, x1, 352), n=2) if False else None
		a[345:350, x0:x1] = np.array([110, 66, 40]) + grain(5, x1 - x0, 2)
		a[350:388, x0:x1] = np.median(a[372:386, 1296:1340].reshape(-1, 3), 0) * np.linspace(.8, 1, 38)[:, None, None] + grain(38, x1 - x0, 2)
	for x in (484, 897): ri(a, (x - 14, 150, x + 14, 205), n=3)
	ri(a, (1258, 356, 1292, 398), "r")
	floor(a, 41, 1341, 389, 432, (203, 149, 99))
	return a


def restorasi():
	"""dapur, konter & isinya tetap; tanaman lantai, tanaman gantung, keset & lampu dinding dilepas"""
	k = "restorasi"; a = src(k); o = a.copy()
	ri(a, (102, 304, 158, 389)); ri(a, (40, 389, 156, 421), "r")
	ri(a, (1104, 80, 1134, 137)); sc(a, (1090, 144, 1150, 214), 1158, "r"); ri(a, (1092, 134, 1150, 147), n=4)
	ri(a, (1066, 230, 1110, 258), "r")
	wall(a, 1064, 1285, 258, 345, [(1150, 1180)], (13, 74, 3))
	vi(a, (1285, 270, 1303, 312))
	for b in ((1064, 344, 1114, 360), (1228, 344, 1288, 358)): ri(a, b)
	ri(a, (374, 150, 404, 207), "r", n=3)
	for x in (688, 1000): ri(a, (x - 14, 150, x + 14, 200), n=3)
	return a


# garis tepi konter dapur & peralatan di atasnya (Gerbong Restorasi)
KITCHEN = [
	[(79, 283), (79, 274), (102, 262), (755, 262), (762, 268), (765, 282), (761, 284), (761, 360), (757, 362), (757, 371), (90, 372), (89, 361), (84, 360), (84, 284)],
	[(106, 270), (105, 248), (98, 240), (97, 232), (110, 212), (125, 210), (138, 222), (140, 240), (131, 246), (133, 262), (130, 270)],
	[(137, 252), (150, 246), (155, 236), (160, 228), (170, 228), (176, 236), (186, 232), (184, 248), (187, 252), (180, 270), (146, 270)],
	[(193, 248), (234, 248), (232, 262), (220, 271), (206, 271), (195, 260)],
	[(247, 248), (264, 248), (272, 254), (270, 262), (265, 270), (249, 270)], [(274, 248), (292, 248), (296, 254), (295, 262), (291, 270), (276, 270)],
	[(333, 260), (332, 234), (325, 216), (332, 210), (339, 209), (346, 209), (356, 211), (357, 218), (353, 234), (353, 260)],
	[(356, 238), (371, 236), (373, 258), (357, 260)], [(374, 236), (376, 218), (396, 217), (401, 222), (397, 236), (396, 260), (376, 260)],
	[(391, 252), (405, 243), (592, 242), (594, 246), (586, 271), (391, 271)],
	[(412, 246), (412, 218), (405, 214), (406, 210), (413, 210), (416, 202), (428, 199), (430, 195), (439, 195), (441, 199), (453, 204), (456, 214), (466, 207), (470, 210), (464, 228), (456, 234), (455, 246)],
	[(523, 246), (521, 234), (509, 216), (511, 212), (518, 214), (524, 224), (528, 216), (524, 200), (530, 190), (560, 188), (567, 200), (563, 214), (568, 226), (566, 246)],
	[(599, 267), (604, 262), (606, 256), (614, 254), (624, 256), (631, 262), (637, 266), (630, 271), (604, 271)],
	[(643, 262), (643, 234), (648, 231), (668, 231), (671, 236), (671, 262), (668, 267), (646, 267)],
	[(665, 248), (668, 242), (684, 242), (686, 250), (686, 268), (682, 271), (668, 271), (665, 266)],
	[(691, 238), (692, 226), (700, 212), (707, 206), (724, 206), (732, 214), (739, 228), (740, 268), (691, 268)],
	[(855, 266), (905, 264), (960, 262), (1040, 258), (1064, 273), (1064, 283), (1060, 285), (1060, 357), (1062, 358), (1062, 368), (868, 369), (856, 352), (859, 345), (858, 283), (855, 274)],
	[(875, 270), (880, 238), (901, 237), (903, 245), (906, 269), (884, 273)],
	[(909, 264), (917, 256), (930, 252), (942, 254), (958, 258), (964, 272), (918, 273)],
	[(956, 206), (981, 205), (980, 218), (976, 230), (981, 236), (981, 262), (985, 266), (980, 271), (962, 269), (957, 264), (958, 236), (963, 230), (957, 218)],
	[(986, 214), (996, 208), (1034, 208), (1043, 216), (1045, 230), (1041, 238), (1045, 250), (1042, 258), (1045, 262), (1044, 270), (998, 271), (986, 262)],
]


if __name__ == "__main__":
	fn = {"eko": eko, "bisnis": bisnis, "eksekutif": eksekutif, "luxury": luxury, "makan": makan, "sleeper": sleeper, "restorasi": restorasi}
	for k in (sys.argv[1:] or fn):
		a = np.clip(fn[k](), 0, 255).astype(np.uint8)
		p = os.path.join(W, k + ".png")
		alpha = np.asarray(Image.open(p).convert("RGBA"))[:, :, 3]
		Image.fromarray(np.dstack([a, alpha])).save(p)
		if k == "makan":
			# lapisan depan: konter + barang di atasnya, digambar di depan barista & koki
			q = os.path.join(W, "makan_konter.png")
			oa = np.asarray(Image.open(q).convert("RGBA"))[:, :, 3].copy()
			m = Image.new("L", (a.shape[1], a.shape[0]), 0)
			ImageDraw.Draw(m).polygon([(82, 266), (102, 254), (380, 254), (390, 258), (391, 268), (386, 276), (386, 366), (382, 372), (360, 379), (88, 379), (88, 279), (82, 276)], fill=255)
			oa[254:] = np.asarray(m)[254:]
			Image.fromarray(np.dstack([a, oa])).save(q)
		if k == "restorasi":
			# lapisan depan: konter + peralatan di atasnya, digambar di depan koki & barista
			m = Image.new("L", (a.shape[1], a.shape[0]), 0)
			for poly in KITCHEN: ImageDraw.Draw(m).polygon(poly, fill=255)
			m = cv2.GaussianBlur(np.asarray(m), (3, 3), 0)
			Image.fromarray(np.dstack([a, np.minimum(m, alpha)])).save(os.path.join(W, "restorasi_konter.png"))
		print("kosong", k)
