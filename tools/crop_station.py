# Potong aset stasiun dari art/source/stasiun/*.jpg -> godot/assets/station/*.png (+ stations.json)
# Latar krem & bayangan lantai dibuang, tulisan nama stasiun dihapus (nama diisi game).
import json, os
import numpy as np
import cv2
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art/source/stasiun")
OUT = os.path.join(ROOT, "godot/assets/station")

# nama: (file, kotak x0,y0,x1,y1, buang ruang krem tertutup?)
ITEMS = {
    "papan_nama": ("aksesoris", (50, 130, 414, 430), True),
    "bangku": ("aksesoris", (466, 146, 792, 324), False),
    "pot_kotak": ("aksesoris", (432, 392, 626, 518), False),
    "pot_pohon": ("aksesoris", (633, 378, 710, 516), False),
    "pot_gantung": ("aksesoris", (714, 375, 816, 525), False),
    "lampu": ("aksesoris", (84, 491, 174, 796), False),
    "jam": ("aksesoris", (202, 496, 363, 796), False),
    "mading": ("aksesoris", (459, 576, 788, 796), False),
    "kios": ("aksesoris", (55, 849, 326, 1088), False),
    "mesin_minum": ("aksesoris", (373, 861, 524, 1083), False),
    "tong_sampah": ("aksesoris", (534, 962, 620, 1082), False),
    "troli": ("aksesoris", (631, 936, 817, 1085), False),
    "halte": ("halte", (18, 270, 848, 902), True),
    "loket": ("loket", (36, 322, 830, 860), False),
}
# tulisan "STASIUN BUNGA" yang dihapus: (x0,y0,x1,y1) di gambar sumber
TEXT = {"halte": (496, 366, 668, 410), "papan_nama": (158, 218, 302, 288)}
# area tulisan miring di papan halte: ditimpa warna krem papan (lebih bersih daripada inpaint)
FILL = {"halte": [(498, 364), (668, 382), (668, 414), (498, 397)]}
# titik tengah area tulisan (koordinat sumber) & tinggi huruf, dipakai game untuk menulis nama
LABEL = {"halte": [583, 390, 30, 1, 6.3, 150], "papan_nama": [231, 252, 26, 2, 0.0, 120]}


def remove_text(img, box):
    x0, y0, x1, y1 = box
    a = img.copy()
    reg = a[y0:y1, x0:x1].astype(int)
    m = np.zeros(a.shape[:2], np.uint8)
    dark = (reg.sum(2) < 400) & (reg[:, :, 0] > reg[:, :, 2])
    m[y0:y1, x0:x1] = dark.astype(np.uint8) * 255
    m = cv2.dilate(m, np.ones((3, 3), np.uint8), iterations=2)
    return cv2.inpaint(a, m, 5, cv2.INPAINT_TELEA)


def fill_poly(img, poly):
    a = img.copy()
    m = np.zeros(a.shape[:2], np.uint8)
    cv2.fillPoly(m, [np.array(poly, np.int32)], 255)
    px = a[m > 0].astype(int)
    light = px[px.sum(1) > 600]
    col = np.median(light, 0)
    soft = cv2.GaussianBlur(m.astype(np.float32) / 255.0, (5, 5), 1.2)[:, :, None]
    noise = np.random.default_rng(1).normal(0, 2.0, a.shape)
    fillc = np.clip(col + noise, 0, 255)
    return (a * (1 - soft) + fillc * soft).astype(np.uint8)


def cutout(img, box, enclosed):
    x0, y0, x1, y1 = box
    a = img[y0:y1, x0:x1].astype(int)
    h, w = a.shape[:2]
    bgc = np.median(np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]]), 0)
    dist = np.abs(a - bgc).sum(2)
    mx = a.max(2) / 255.0
    mn = a.min(2) / 255.0
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    near = dist < 40
    lab, _ = ndimage.label(near)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    # bayangan lantai: abu-abu krem pucat yang menempel ke latar
    shadow = (dist < 120) & (sat < 0.16) & (mx > 0.55)
    lab2, _ = ndimage.label(shadow | bg)
    keep = set(np.unique(lab2[bg])) - {0}
    bg = bg | (np.isin(lab2, list(keep)) & shadow & (dist < 75))
    if enclosed:
        lab3, n3 = ndimage.label(dist < 24)
        sizes = ndimage.sum(np.ones_like(dist), lab3, range(1, n3 + 1))
        big = [i + 1 for i, s in enumerate(sizes) if s > 120]
        bg = bg | np.isin(lab3, big)
    fg = ~bg
    fg = ndimage.binary_opening(fg, iterations=1)
    lab4, n4 = ndimage.label(fg)
    if n4:
        sizes = ndimage.sum(fg, lab4, range(1, n4 + 1))
        fg = np.isin(lab4, [i + 1 for i, s in enumerate(sizes) if s > 0.002 * fg.sum()])
    alpha = cv2.GaussianBlur(fg.astype(np.float32), (3, 3), 0.7)
    out = np.dstack([a.astype(np.uint8), (np.clip(alpha, 0, 1) * 255).astype(np.uint8)])
    ys, xs = np.where(alpha > 0.05)
    out = out[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1]
    return out, (x0 + xs.min(), y0 + ys.min())


os.makedirs(OUT, exist_ok=True)
srcs = {}
meta = {}
for name, (f, box, enc) in ITEMS.items():
    if f not in srcs:
        srcs[f] = np.asarray(Image.open(os.path.join(SRC, f + ".jpg")).convert("RGB"))
    img = srcs[f]
    if name in FILL:
        img = fill_poly(img, FILL[name])
    elif name in TEXT:
        img = remove_text(img, TEXT[name])
    out, (ox, oy) = cutout(img, box, enc)
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, name + ".png"))
    m = {"w": int(out.shape[1]), "h": int(out.shape[0])}
    if name in LABEL:
        lx, ly, lh, lines, ang, maxw = LABEL[name]
        # [x, y tengah tulisan, tinggi huruf, jumlah baris, kemiringan (derajat), lebar maks] dalam px gambar
        m["label"] = [float(lx - ox), float(ly - oy), float(lh), int(lines), float(ang), float(maxw)]
    meta[name] = m
    print(name, m)
json.dump(meta, open(os.path.join(OUT, "stations.json"), "w"), indent=1)
