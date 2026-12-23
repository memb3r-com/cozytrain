# Item dekorasi terpisah (kursi, meja, lampu, tanaman, karpet, pajangan) dipotong dari ilustrasi gerbong
# → godot/assets/decor/atlas.png + atlas.json {id: [x, y, w, h]}. Harga, nama & zona ada di scripts/decor.gd
import json, os, sys
import cv2
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from decor_shell import src, ROOT

OUT = os.path.join(ROOT, "godot/assets/decor")
os.makedirs(OUT, exist_ok=True)
SRC = {k: src(k) for k in ("eko", "bisnis", "eksekutif", "luxury", "makan", "sleeper", "restorasi")}
rng = np.random.default_rng(5)
ITEMS = {}


def cut(k, box, t=118, poly=None, img=None, gc=False, keep=1, open_=0, sat=None, solid=None, wood=False, thin=0, nosky=False):
	"""ambil satu benda: banjiri latar dari tepi kotak sampai garis tepi gelap (t = batas terang garis)"""
	x0, y0, x1, y1 = box
	a = (SRC[k] if img is None else img)[y0:y1, x0:x1].copy()
	h, w = a.shape[:2]
	lum = a.mean(2)
	allow = np.ones((h, w), bool)
	if poly:
		m = Image.new("L", (w, h), 0)
		ImageDraw.Draw(m).polygon([(px - x0, py - y0) for px, py in poly], fill=255)
		allow = np.asarray(m) > 0
	if gc:
		mk = np.where(allow, cv2.GC_PR_FGD, cv2.GC_BGD).astype(np.uint8)
		mk[:2] = mk[-1:] = cv2.GC_BGD; mk[:, :2] = mk[:, -2:] = cv2.GC_BGD
		if sat: mk[sat(a) & allow] = cv2.GC_FGD
		cv2.grabCut(np.clip(a, 0, 255).astype(np.uint8)[:, :, ::-1].copy(), mk, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
		fg = (mk == cv2.GC_FGD) | (mk == cv2.GC_PR_FGD)
	else:
		free = (lum > t) | ~allow
		if wood:                       # latar kayu/lantai: cokelat hangat; daun, pot & benda lain bukan
			free = ((a[:, :, 0] - a[:, :, 1] > 13) & (a[:, :, 0] - a[:, :, 2] > 40) & (lum > 78)) | ~allow
		sm = np.zeros((h, w), bool)
		for sp in (solid or []):
			q = Image.new("L", (w, h), 0); ImageDraw.Draw(q).polygon([(px - x0, py - y0) for px, py in sp], fill=255)
			sm |= np.asarray(q) > 0
		free &= ~sm
		seed = np.zeros((h, w), bool); seed[0] = seed[-1] = True; seed[:, 0] = seed[:, -1] = True
		seed |= ~allow
		fg = ~ndimage.binary_propagation(seed & free, mask=free) & allow
	if nosky: fg &= ~(lum > 196)
	if thin:                           # buang sisa garis latar yang tipis (kusen, papan), daun & batang tetap
		core = ndimage.binary_opening(fg, np.ones((thin, thin)))
		fg = ndimage.binary_dilation(core, iterations=1) & fg
	if open_: fg = ndimage.binary_opening(fg, iterations=open_)
	lab, n = ndimage.label(fg, np.ones((3, 3)))
	sz = ndimage.sum(fg, lab, range(1, n + 1))
	fg = np.isin(lab, np.argsort(-sz)[:keep] + 1)
	if not gc: fg = ndimage.binary_fill_holes(fg)
	if poly and t >= 900: fg = cv2.GaussianBlur(fg.astype(np.float32), (0, 0), 1.3) > .5
	al = np.clip(cv2.GaussianBlur(fg.astype(np.float32), (0, 0), 0.7) * 1.7 - 0.35, 0, 1)
	return np.dstack([np.clip(a, 0, 255), al * 255]).astype(np.uint8)


def trim(r):
	ys, xs = np.nonzero(r[:, :, 3] > 20)
	return r[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def add(n, r, tr=True):
	ITEMS[n] = trim(r) if tr else r


def hue(r, dh, ds=1.0, dv=1.0, reds=True):
	"""ganti warna kain (bagian merah saja), garis & kayu tetap"""
	hsv = cv2.cvtColor(r[:, :, :3], cv2.COLOR_RGB2HSV).astype(np.float32)
	m = ((hsv[:, :, 0] < 9) | (hsv[:, :, 0] > 170)) & (hsv[:, :, 1] > 105)
	m = cv2.GaussianBlur(ndimage.binary_opening(m, iterations=1).astype(np.float32), (0, 0), 0.8)[:, :, None]
	h2 = hsv.copy(); h2[:, :, 0] = (hsv[:, :, 0] * 0.35 + dh) % 180 if dh is not None else hsv[:, :, 0]
	h2[:, :, 1] = np.clip(hsv[:, :, 1] * ds, 0, 255); h2[:, :, 2] = np.clip(hsv[:, :, 2] * dv, 0, 255)
	c = cv2.cvtColor(h2.astype(np.uint8), cv2.COLOR_HSV2RGB).astype(np.float32)
	o = r.copy(); o[:, :, :3] = np.clip(r[:, :, :3] * (1 - m) + c * m, 0, 255)
	return o


def base_fill(a, box):
	"""hapus tas di depan kotak bangku"""
	x0, y0, x1, y1 = box
	L = np.median(a[y0:y1, x0 - 4:x0], 1); R = np.median(a[y0:y1, x1:x1 + 4], 1)
	t = np.linspace(0, 1, x1 - x0)[None, :, None]
	a[y0:y1, x0:x1] = L[:, None] * (1 - t) + R[:, None] * t + rng.normal(0, 3, (y1 - y0, x1 - x0, 1))


# ---------------------------------------------------------------- kursi (setengah unit, menghadap kanan; tepi kiri = punggung)
e = SRC["eko"].copy(); base_fill(e, (251, 331, 309, 378))
g = lambda n, r: add(n, r, False)
SEAT_EKO = [(281, 206), (292, 207), (299, 216), (300, 306), (338, 306), (347, 313), (347, 330), (344, 335), (344, 374), (281, 374)]
g("kursi_merah", cut("eko", (281, 204, 350, 376), 150, SEAT_EKO, e, solid=[[(281, 209), (290, 210), (298, 217), (299, 311), (336, 311), (343, 316), (342, 372), (281, 372)]]))
g("kursi_oranye", cut("bisnis", (316, 204, 392, 376), 999, [(316, 209), (330, 209), (339, 217), (342, 240), (341, 262), (344, 300), (345, 307), (380, 307), (388, 315), (388, 328), (384, 333), (385, 373), (316, 373)]))
# kursi ungu: bantal di atasnya dihapus (sandaran & dudukan dicat ulang)
ex = SRC["eksekutif"].copy()
for y in range(262, 320):
	xe = int(416 + (y - 262) * .16)
	ex[y, 402:xe] = np.median(ex[y, 390:399], 0) + rng.normal(0, 3, (xe - 402, 1))
	ex[y, xe - 1:xe + 1] = (66, 34, 62)
for y in range(308, 320):
	xe = int(416 + (y - 262) * .16)
	ex[y, xe + 1:452] = np.median(ex[max(y, 312), 453:459], 0) + rng.normal(0, 3, (451 - xe, 1))
ex[307:309, 424:453] = (66, 34, 62)
g("kursi_ungu", cut("eksekutif", (380, 224, 470, 368), 999, [(380, 231), (396, 231), (408, 235), (415, 244), (416, 262), (424, 307), (454, 307), (464, 316), (465, 328), (461, 334), (462, 354), (456, 364), (380, 364)], ex))
g("kursi_emas", cut("luxury", (504, 220, 612, 376), 999, [(508, 236), (514, 230), (530, 226), (547, 230), (553, 236), (560, 301), (599, 300), (608, 309), (608, 322), (604, 335), (605, 357), (586, 371), (508, 371)]))
g("kursi_diner", cut("makan", (426, 204, 508, 378), 999, [(430, 216), (435, 211), (446, 211), (455, 219), (457, 250), (461, 306), (497, 306), (505, 314), (505, 331), (502, 335), (503, 374), (430, 374)]))
def recolor(r, dh, ds, dv, ymax):
	hsv = cv2.cvtColor(r[:, :, :3], cv2.COLOR_RGB2HSV).astype(np.float32)
	red = ((hsv[:, :, 0] < 13) | (hsv[:, :, 0] > 165)) & (hsv[:, :, 1] > 95) & (hsv[:, :, 2] > 95)
	red[ymax:] = False
	m = cv2.GaussianBlur(ndimage.binary_closing(red, iterations=2).astype(np.float32), (0, 0), 0.8)[:, :, None]
	h2 = hsv.copy(); h2[:, :, 0] = dh; h2[:, :, 1] = np.clip(hsv[:, :, 1] * ds, 0, 255); h2[:, :, 2] = np.clip(hsv[:, :, 2] * dv, 0, 255)
	c = cv2.cvtColor(h2.astype(np.uint8), cv2.COLOR_HSV2RGB).astype(np.float32)
	o = r.copy(); o[:, :, :3] = np.clip(r[:, :, :3] * (1 - m) + c * m, 0, 255); return o
ITEMS["kursi_hijau"] = recolor(ITEMS["kursi_merah"], 62, 0.55, 0.80, 128)
ITEMS["kursi_biru"] = recolor(ITEMS["kursi_merah"], 104, 0.68, 0.88, 128)

# ---------------------------------------------------------------- meja: daun meja (bisa dilebarkan) & kaki
def tabletop(top, side, line, r=5, w=140):
	S = 4
	im = Image.new("RGBA", (w * S, 16 * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
	d.rounded_rectangle((0, 1 * S, w * S - 1, 14 * S), r * S, fill=line)
	d.rounded_rectangle((1.4 * S, 2.4 * S, w * S - 1 - 1.4 * S, 12.6 * S), (r - 1) * S, fill=side)
	d.rounded_rectangle((1.4 * S, 2.4 * S, w * S - 1 - 1.4 * S, 8.2 * S), (r - 1.5) * S, fill=top)
	o = np.asarray(im.resize((w, 16), Image.LANCZOS)).astype(np.float32)
	n = cv2.GaussianBlur(rng.normal(0, 1, (16, w)).astype(np.float32), (0, 0), sigmaX=6, sigmaY=.6) * 26
	o[:, :, :3] = np.clip(o[:, :, :3] + n[:, :, None], 0, 255)
	return o.astype(np.uint8)
g("daun_kayu", tabletop((214, 160, 108), (166, 108, 66), (92, 54, 30)))
g("daun_tua", tabletop((184, 122, 78), (138, 82, 48), (80, 44, 24)))
g("daun_putih", tabletop((246, 238, 222), (214, 200, 178), (96, 70, 50)))
g("daun_marmer", tabletop((222, 228, 230), (178, 186, 190), (78, 72, 70)))
g("kaki_besi", trim(cut("eko", (150, 290, 206, 379), 999, [(173, 293), (183, 293), (183, 363), (195, 365), (199, 370), (195, 374), (179, 376), (163, 374), (158, 370), (162, 365), (173, 363)])))
g("kaki_elegan", trim(cut("luxury", (255, 296, 312, 370), 999, [(276, 297), (291, 297), (288, 340), (292, 351), (303, 354), (307, 360), (300, 365), (283, 367), (267, 365), (260, 360), (263, 354), (275, 351), (279, 340)])))

# ---------------------------------------------------------------- lampu
add("lampu_dinding", cut("eko", (266, 152, 296, 199), 172, [(272, 154), (290, 154), (294, 180), (285, 181), (291, 190), (288, 198), (275, 198), (272, 189), (279, 181), (269, 180)]))
add("lampu_emas", cut("luxury", (474, 151, 504, 206), 999, [(488, 154), (490, 154), (496, 158), (500, 178), (491, 181), (490, 185), (495, 189), (493, 197), (489, 200), (485, 197), (483, 189), (488, 185), (487, 181), (479, 178), (483, 158)]))
add("lampu_meja", cut("eko", (162, 236, 194, 284), 172, [(170, 239), (187, 239), (192, 262), (183, 264), (182, 272), (187, 282), (170, 282), (175, 272), (174, 264), (165, 262)]))
add("lampu_meja_emas", cut("luxury", (264, 231, 302, 285), 170, [(273, 234), (293, 234), (299, 259), (287, 262), (292, 283), (274, 283), (279, 262), (267, 259)]))
bz = SRC["bisnis"].copy(); bz[56:136, 184:202] = np.median(bz[124:134, 184:202], 0)[None]
add("lampu_gantung", cut("bisnis", (164, 44, 222, 173), 999, [(184, 47), (201, 47), (201, 53), (195, 55), (195, 139), (200, 143), (202, 148), (212, 160), (211, 163), (201, 165), (193, 169), (185, 165), (175, 163), (174, 160), (184, 148), (183, 144), (189, 139), (189, 55), (184, 53)], bz))
add("lentera", cut("restorasi", (336, 40, 377, 165), 999, [(347, 43), (366, 43), (363, 50), (359, 52), (359, 106), (364, 111), (370, 121), (369, 136), (366, 153), (369, 160), (344, 160), (347, 153), (344, 136), (343, 121), (350, 111), (354, 106), (354, 52), (350, 50)]))
add("lampu_plafon", cut("sleeper", (236, 47, 280, 96), 999, [(246, 51), (269, 51), (267, 56), (261, 59), (261, 66), (266, 71), (274, 86), (273, 90), (258, 92), (243, 90), (242, 86), (250, 71), (255, 66), (255, 59), (248, 56)]))

# ---------------------------------------------------------------- tanaman lantai (latar kayu)
pot = lambda x0, x1, y0, y1, i=4: [(x0, y0), (x1, y0), (x1 - 1, y0 + 8), (x1 - i, y1 - 2), (x1 - i - 3, y1), (x0 + i + 3, y1), (x0 + i, y1 - 2), (x0 + 1, y0 + 8)]
add("monstera", cut("bisnis", (34, 294, 98, 414), 0, [(38, 312), (46, 296), (88, 296), (96, 318), (99, 352), (88, 373), (84, 412), (48, 414), (46, 372), (38, 362)], wood=True, thin=4, solid=[pot(48, 87, 376, 412)]))
add("rumput_pot", cut("bisnis", (102, 330, 150, 389), 0, [(104, 331), (149, 331), (149, 362), (140, 366), (138, 388), (112, 388), (110, 366), (104, 362)], wood=True, thin=4, solid=[pot(111, 139, 364, 387, 3)]))
add("sansevieria", cut("eko", (108, 323, 154, 391), 0, [(110, 325), (150, 325), (152, 362), (147, 364), (146, 390), (117, 390), (116, 364), (110, 362)], wood=True, thin=4, solid=[pot(118, 146, 363, 388, 3)]))
add("palem_mini", cut("makan", (1276, 298, 1340, 430), 0, wood=True, thin=4, solid=[pot(1290, 1331, 389, 427)]))
add("karet", cut("restorasi", (1062, 228, 1122, 356), 168, [(1066, 240), (1078, 240), (1086, 252), (1090, 240), (1104, 230), (1109, 234), (1108, 250), (1118, 256), (1121, 294), (1108, 316), (1108, 355), (1066, 355), (1064, 300)], solid=[pot(1069, 1106, 318, 353)], wood=True, thin=2))
add("pakis", cut("restorasi", (1200, 260, 1306, 356), 0, [(1201, 261), (1305, 261), (1305, 312), (1278, 322), (1274, 355), (1236, 355), (1232, 326), (1201, 322)], wood=True, thin=4, solid=[[(1234, 318), (1276, 318), (1273, 340), (1267, 351), (1260, 353), (1248, 353), (1241, 350), (1236, 338)]]))
add("daun_tinggi", cut("sleeper", (464, 258, 504, 370), 0, [(467, 260), (502, 260), (502, 332), (500, 368), (470, 368), (467, 332)], wood=True, thin=4, solid=[pot(470, 500, 334, 366, 4)]))
add("cemara_mini", cut("sleeper", (879, 272, 915, 370), 0, wood=True, thin=4, solid=[pot(884, 911, 336, 366, 3)]))
add("bunga_buku", cut("luxury", (98, 326, 164, 430), 0, [(116, 330), (152, 328), (154, 382), (163, 388), (163, 428), (100, 428), (102, 408), (106, 386), (118, 382)], wood=True, thin=4,
	solid=[pot(121, 146, 366, 390, 2), [(106, 390), (120, 384), (160, 390), (161, 400), (163, 404), (162, 414), (163, 424), (155, 429), (104, 424), (102, 414), (107, 408), (105, 402)], [(124, 340), (146, 336), (148, 366), (122, 366)]]))
# ---------------------------------------------------------------- tanaman jendela & gantung (latar pemandangan pucat)
add("pot_sansi", cut("eko", (127, 198, 158, 251), 146, [(128, 199), (157, 199), (157, 230), (153, 232), (151, 250), (134, 250), (132, 232), (128, 230)], thin=4))
add("pot_basil", cut("eko", (331, 212, 366, 252), 146, [(332, 213), (365, 213), (365, 236), (360, 238), (358, 251), (339, 251), (337, 238), (332, 236)], thin=4))
add("pot_bunga", cut("eko", (1020, 204, 1058, 252), 146, [(1021, 205), (1057, 205), (1057, 231), (1052, 233), (1050, 251), (1032, 251), (1030, 233), (1021, 231)], thin=4))
add("pot_lili", cut("eksekutif", (138, 186, 182, 256), 150, [(140, 188), (180, 188), (180, 230), (174, 234), (171, 255), (151, 255), (148, 234), (140, 226)], thin=4))
add("pot_lidah", cut("makan", (764, 199, 799, 255), 150, [(765, 200), (798, 200), (798, 230), (794, 232), (792, 254), (769, 254), (767, 232), (765, 230)], thin=4))
add("pot_kembar", cut("eksekutif", (888, 198, 928, 256), 150, [(890, 200), (926, 200), (926, 232), (921, 235), (918, 255), (898, 255), (896, 235), (890, 230)], thin=4))
gr = cut("restorasi", (1090, 140, 1152, 213), 150, [(1093, 144), (1150, 144), (1150, 212), (1093, 212)], solid=[[(1107, 150), (1135, 150), (1132, 168), (1124, 173), (1116, 173), (1109, 168)]], thin=3)
S = 4; rp = Image.new("RGBA", (62 * S, 74 * S), (0, 0, 0, 0)); dr = ImageDraw.Draw(rp)
for x in (16, 30, 45): dr.line([(30 * S, 2 * S), (x * S, 74 * S)], fill=(96, 62, 38, 255), width=int(2.6 * S)); dr.line([(30 * S, 2 * S), (x * S, 74 * S)], fill=(190, 146, 98, 255), width=int(1 * S))
dr.ellipse((27 * S, 0, 33 * S, 6 * S), outline=(96, 62, 38, 255), width=int(1.5 * S))
full = Image.new("RGBA", (62, 138), (0, 0, 0, 0)); full.alpha_composite(rp.resize((62, 74), Image.LANCZOS), (0, 0)); full.alpha_composite(Image.fromarray(gr), (0, 64))
add("gantung_rimbun", np.asarray(full))
gs = cut("bisnis", (1204, 172, 1254, 232), 146, [(1206, 176), (1252, 176), (1253, 231), (1206, 231)], solid=[[(1217, 186), (1241, 186), (1238, 204), (1232, 208), (1224, 208), (1219, 204)]], thin=3)
rp = Image.new("RGBA", (50 * S, 58 * S), (0, 0, 0, 0)); dr = ImageDraw.Draw(rp)
for x in (15, 25, 36): dr.line([(25 * S, 2 * S), (x * S, 58 * S)], fill=(96, 62, 38, 255), width=int(2.4 * S)); dr.line([(25 * S, 2 * S), (x * S, 58 * S)], fill=(190, 146, 98, 255), width=S)
full = Image.new("RGBA", (50, 110), (0, 0, 0, 0)); full.alpha_composite(rp.resize((50, 58), Image.LANCZOS), (0, 0)); full.alpha_composite(Image.fromarray(gs), (0, 50))
add("gantung_sirih", np.asarray(full))
add("vas_mawar", cut("luxury", (882, 212, 922, 282), 999, [(890, 222), (900, 215), (912, 219), (918, 232), (915, 246), (908, 252), (911, 268), (907, 277), (897, 277), (893, 268), (896, 252), (887, 244), (886, 232)]))

# ---------------------------------------------------------------- pajangan
add("buku_jendela", cut("eksekutif", (262, 215, 310, 253), 140, thin=4))
add("buku_warna", cut("eksekutif", (1064, 216, 1114, 253), 140, thin=4))
add("foto_jendela", cut("eksekutif", (462, 222, 493, 257), 999, [(465, 228), (486, 226), (489, 250), (470, 252)]))
add("buku_teko", cut("eksekutif", (763, 215, 806, 257), 999, [(778, 219), (790, 219), (794, 230), (791, 236), (801, 237), (802, 251), (767, 252), (767, 240), (776, 236), (774, 230)]))
add("bingkai_1", cut("luxury", (428, 164, 462, 201), 104, thin=4))
add("bingkai_2", cut("luxury", (518, 158, 550, 204), 104))
add("bingkai_oval", cut("luxury", (842, 158, 872, 206), 104))
add("bingkai_3", cut("luxury", (930, 166, 962, 201), 104))
add("cermin", cut("luxury", (104, 152, 140, 214), 104))
add("papan_menu", cut("makan", (184, 132, 238, 200), 104, thin=4))
add("papan_kaki", cut("makan", (100, 308, 176, 402), 999, [(113, 315), (117, 313), (158, 311), (161, 314), (173, 389), (165, 391), (163, 381), (131, 385), (133, 397), (125, 398), (120, 372), (111, 389), (103, 388)]))
add("rak_buku", cut("luxury", (470, 268, 510, 374), 999, [(472, 273), (508, 273), (508, 371), (473, 371)]))
add("tong_perak", cut("sleeper", (1258, 356, 1294, 399), 999, [(1263, 362), (1267, 360), (1284, 360), (1289, 365), (1289, 393), (1284, 396), (1264, 392)]))
add("tong_kaki", cut("luxury", (1264, 356, 1300, 428), 999, [(1267, 362), (1272, 360), (1290, 360), (1295, 362), (1294, 394), (1286, 398), (1286, 421), (1289, 425), (1276, 425), (1279, 421), (1279, 398), (1269, 395)]))
add("koran", cut("luxury", (156, 396, 230, 440), 999, [(159, 424), (188, 399), (226, 411), (228, 415), (203, 432), (160, 427)]))
add("bantal_oranye", cut("eksekutif", (716, 270, 764, 320), 999, [(721, 280), (747, 275), (750, 284), (759, 308), (734, 315), (728, 300)]))
add("bantal_ungu", cut("eksekutif", (404, 270, 455, 320), 999, [(410, 281), (436, 275), (441, 288), (450, 307), (422, 315), (417, 300)]))
add("bantal_motif", cut("eksekutif", (1238, 272, 1284, 318), 999, [(1242, 304), (1248, 290), (1253, 276), (1280, 284), (1275, 300), (1270, 314)]))

# ---------------------------------------------------------------- karpet
def rug_poly(k, pts, box): return cut(k, box, 0, pts)
add("karpet_anyam", cut("eko", (256, 380, 478, 415), 999, [(268, 411), (259, 410), (281, 384), (460, 382), (472, 384), (461, 412)]))
add("karpet_panjang", cut("bisnis", (216, 378, 1160, 415), 999, [(221, 409), (248, 382), (1117, 381), (1130, 384), (1155, 406), (1146, 412), (222, 412)]))
add("karpet_persia", cut("makan", (426, 380, 700, 430), 999, [(430, 422), (452, 385), (462, 383), (674, 383), (681, 387), (698, 421), (690, 427), (432, 427)]))
add("karpet_hijau", cut("makan", (730, 380, 1012, 430), 999, [(734, 421), (757, 384), (984, 383), (992, 387), (1010, 421), (1003, 427), (736, 427)]))
add("karpet_biru", cut("sleeper", (142, 390, 350, 430), 999, [(145, 424), (170, 396), (180, 393), (341, 393), (344, 396), (322, 421), (314, 428), (147, 428)]))
add("karpet_merah", cut("sleeper", (464, 390, 908, 430), 999, [(467, 424), (490, 395), (501, 393), (880, 393), (890, 397), (904, 422), (898, 427), (468, 427)]))
add("karpet_krem", cut("sleeper", (1016, 390, 1250, 430), 999, [(1018, 396), (1030, 393), (1196, 393), (1206, 396), (1245, 424), (1235, 427), (1070, 427)]))
# karpet beludru: bagian tengah yang bersih, ujungnya dipotong miring & diberi garis tepi
def velvet(k, x0, x1, y0, y1, slant, line=(74, 36, 60)):
	a = np.clip(SRC[k][y0:y1, x0:x1], 0, 255)
	h, w = a.shape[:2]; S = 4
	m = Image.new("L", (w * S, h * S), 0); l = Image.new("L", (w * S, h * S), 0)
	P = [(slant * S, 0), (w * S - 1 - slant * S, 0), (w * S - 1, h * S - 1), (0, h * S - 1)]
	ImageDraw.Draw(m).polygon(P, fill=255); ImageDraw.Draw(l).line(P + [P[0]], fill=255, width=3 * S)
	f = lambda q: np.asarray(q.resize((w, h), Image.LANCZOS)).astype(np.float32)[:, :, None] / 255
	c = a * (1 - f(l) * .8) + np.array(line) * f(l) * .8
	return np.dstack([c, f(m)[:, :, 0] * 255]).astype(np.uint8)
add("karpet_ungu", velvet("eksekutif", 130, 1190, 369, 419, 26))
add("karpet_maroon", velvet("luxury", 236, 1236, 375, 418, 22, (88, 26, 24)))

# cahaya lembut lampu
yy, xx = np.mgrid[-32:32, -32:32] / 32.0
gl = np.clip(1 - np.sqrt(xx ** 2 + yy ** 2), 0, 1) ** 1.6
g("cahaya", np.dstack([np.full((64, 64), 255), np.full((64, 64), 226), np.full((64, 64), 150), gl * 255]).astype(np.uint8))


# ---------------------------------------------------------------- atlas
def pack(W=2048, pad=6):
	pos, x, y, rowh = {}, pad, pad, 0
	for n in sorted(ITEMS, key=lambda n: -ITEMS[n].shape[0]):
		h, w = ITEMS[n].shape[:2]
		if x + w + pad > W: x, y, rowh = pad, y + rowh + pad, 0
		pos[n] = [x, y, w, h]; x += w + pad; rowh = max(rowh, h)
	H = y + rowh + pad
	at = np.zeros((H, W, 4), np.uint8)
	for n, (px, py, w, h) in pos.items():
		at[py:py + h, px:px + w] = ITEMS[n]
	return at, pos


at, pos = pack()
# warna di balik piksel transparan ikut tetangganya supaya tepi item tidak bergaris gelap/terang saat diperkecil
a = at[:, :, 3] > 40
idx = ndimage.distance_transform_edt(~a, return_distances=False, return_indices=True)
at[:, :, :3] = np.where(a[:, :, None], at[:, :, :3], at[idx[0], idx[1], :3])
Image.fromarray(at).save(os.path.join(OUT, "atlas.png"))
json.dump(pos, open(os.path.join(OUT, "atlas.json"), "w"), indent=0)
print(at.shape, len(pos))
