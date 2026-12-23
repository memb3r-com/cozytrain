# Edit gambar gerbong setelah tools/crop_wagons.py:
# 1) rak bagasi dikosongkan (koper diisi penumpang di game)
# 2) kursi masinis bawaan lokomotif dihapus, diganti kursi baru (godot/assets/wagons/kursi_masinis.png)
import os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W = os.path.join(ROOT, "godot/assets/wagons")
subprocess.run([sys.executable, os.path.join(ROOT, "tools/crop_wagons.py")], check=True, stdout=subprocess.DEVNULL)

# rak: baris atas barang, tepi atas papan rak, kolom dinding bersih (acuan warna), batas x
RACK = {
    "eko": (76, 123, (270, 296), (98, 1288)),
    "bisnis": (70, 123, (300, 334), (98, 1284)),
    "eksekutif": (70, 122, (362, 398), (98, 1280)),
    "luxury": (70, 122, (462, 518), (98, 1288)),
    "makan": (62, 105, (690, 760), (430, 1272)),
}
POLES = {"bisnis": [190, 440, 686, 934, 1181], "makan": [527, 857, 1157]}
for n, (y0, y1, (g0, g1), (x0, x1)) in RACK.items():
    p = os.path.join(W, n + ".png")
    im = np.asarray(Image.open(p).convert("RGBA")).astype(float)
    out = im.copy()
    # profil dinding per baris dari kolom bersih, lalu terang-gelapnya mengikuti baris di atas rak
    prof = np.median(im[y0:y1, g0:g1, :3], 1)                      # (rows, 3)
    above = im[y0 - 3, :, :3]
    lum = above.mean(1)
    ref_l = np.median(lum[g0:g1])
    fac = np.clip(lum / max(ref_l, 1), 0.75, 1.25)
    k = np.ones(61) / 61
    fac = np.convolve(np.pad(fac, 30, mode="edge"), k, "valid")
    keep = np.zeros(im.shape[1], bool)
    pole_ref = im[y0 - 8, :, :3]
    for px in POLES.get(n, []):
        keep[px - 4: px + 5] = True
    rng = np.random.default_rng(3)
    for y in range(y0, y1):
        row = prof[y - y0][None, :] * fac[:, None] + rng.normal(0, 1.4, (im.shape[1], 3))
        cols = np.arange(im.shape[1])
        # di kolom tiang: piksel tiang dipertahankan, sisanya (koper) dihapus
        pole_px = keep & (np.abs(im[y, :, :3] - pole_ref).sum(1) < 90)
        m = (cols >= x0) & (cols < x1) & ~pole_px
        out[y, m, :3] = row[m]
    # sambungan atas & bawah dihaluskan
    for y in (y0, y1 - 1):
        out[y, x0:x1, :3] = (out[y, x0:x1, :3] + im[y + (-1 if y == y0 else 1), x0:x1, :3]) / 2
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA").save(p)
    print("rak kosong", n)

# ---------------------------------------------------------------- kursi masinis
p = os.path.join(W, "lokomotif.png")
im = np.asarray(Image.open(p).convert("RGBA")).copy()
h, w = im.shape[:2]
mask = Image.new("L", (w, h), 0)
md = ImageDraw.Draw(mask)
md.rectangle((524, 300, 610, 370), fill=255)      # sandaran kepala
md.rectangle((496, 352, 612, 530), fill=255)      # sandaran
md.rectangle((412, 426, 596, 494), fill=255)      # lengan
md.rectangle((388, 466, 584, 566), fill=255)      # dudukan + selimut
md.rectangle((394, 540, 548, 588), fill=255)      # ujung selimut
md.rectangle((424, 540, 536, 622), fill=255)      # tiang & kaki
mk = np.asarray(mask) > 0
FLOOR_Y = 528
src = im.copy()
for y in range(h):
    xs = np.where(mk[y])[0]
    if len(xs) == 0:
        continue
    for x in xs:
        if y < FLOOR_Y:
            sx = 612 + ((x - 612) % 86)          # dinding & lambri kayu di sebelah kanan kursi
            im[y, x] = src[y, sx]
    if False:
        # samakan terang lantai dengan lantai di kiri-kanan area kursi
        L = xs.min()
        Rr = xs.max()
        tgt = np.concatenate([src[y, max(L - 8, 0):L, :3], src[y, Rr + 1:Rr + 9, :3]]).mean(0)
        cur = im[y, xs, :3].astype(float).mean(0)
        im[y, xs, :3] = np.clip(im[y, xs, :3].astype(float) + (tgt - cur) * 0.8, 0, 255).astype(np.uint8)
# lantai papan: tiap baris diwarnai seperti lantai di sela konsol & kursi (papan horizontal)
rng = np.random.default_rng(5)
for y in range(FLOOR_Y, h):
    xs = np.where(mk[y])[0]
    if len(xs) == 0:
        continue
    L = xs.min()
    ref = np.concatenate([src[y, L - 14: L - 2, :3], src[y, xs.max() + 3: xs.max() + 9, :3]]).astype(float)
    col = np.median(ref, 0)
    im[y, xs, :3] = np.clip(col + rng.normal(0, 2.0, (len(xs), 3)), 0, 255).astype(np.uint8)
Image.fromarray(im, "RGBA").save(p)

# kursi baru: kursi masinis berbantalan biru tua, rangka kayu & tiang besi (digambar 4x lalu diperkecil)
S = 4
CW, CH = 232, 324
LN = (84, 56, 38, 255)


def grad_box(box, top, bot, r):
    x0, y0, x1, y1 = [v * S for v in box]
    g = Image.new("RGBA", (x1 - x0, y1 - y0))
    gd = ImageDraw.Draw(g)
    for yy in range(y1 - y0):
        t = yy / max(1, y1 - y0 - 1)
        gd.line([(0, yy), (x1 - x0, yy)], fill=tuple(int(top[i] * (1 - t) + bot[i] * t) for i in range(3)) + (255,))
    m = Image.new("L", g.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, g.size[0] - 1, g.size[1] - 1], r * S, fill=255)
    c.paste(g, (x0, y0), m)
    d.rounded_rectangle([x0, y0, x1, y1], r * S, outline=LN, width=4 * S)


c = Image.new("RGBA", (CW * S, CH * S), (0, 0, 0, 0))
d = ImageDraw.Draw(c)
FAB_T, FAB_B = (86, 116, 162), (44, 66, 108)
WOOD_T, WOOD_B = (200, 140, 84), (150, 96, 52)
# bayangan lantai
sh = Image.new("RGBA", c.size, (0, 0, 0, 0))
ImageDraw.Draw(sh).ellipse([30 * S, 304 * S, 200 * S, 324 * S], fill=(60, 40, 25, 70))
c.alpha_composite(sh.filter(ImageFilter.GaussianBlur(4 * S)))
# kaki bintang & tiang
d.polygon([(56 * S, 316 * S), (176 * S, 316 * S), (164 * S, 300 * S), (68 * S, 300 * S)], fill=(92, 96, 104, 255), outline=LN, width=4 * S)
grad_box((102, 226, 130, 304), (168, 174, 182), (104, 110, 118), 5)
grad_box((90, 218, 142, 236), (120, 126, 134), (84, 90, 98), 5)
# sandaran kepala, leher, punggung
grad_box((136, 14, 210, 70), FAB_T, FAB_B, 20)
grad_box((156, 66, 190, 86), WOOD_T, WOOD_B, 5)
grad_box((128, 80, 218, 232), FAB_T, FAB_B, 24)
for yy in (114, 148, 182):
    d.line([(142 * S, yy * S), (204 * S, yy * S)], fill=(38, 56, 92, 255), width=3 * S)
    d.line([(142 * S, (yy + 2) * S), (204 * S, (yy + 2) * S)], fill=(110, 140, 182, 255), width=1 * S)
d.rounded_rectangle([140 * S, 92 * S, 156 * S, 222 * S], 8 * S, fill=(118, 148, 190, 150))
# dudukan
grad_box((18, 184, 212, 232), FAB_T, FAB_B, 20)
d.rounded_rectangle([30 * S, 190 * S, 160 * S, 200 * S], 5 * S, fill=(124, 154, 196, 170))
d.line([(30 * S, 214 * S), (196 * S, 214 * S)], fill=(38, 56, 92, 255), width=2 * S)
# sandaran tangan kayu
grad_box((30, 148, 172, 166), WOOD_T, WOOD_B, 8)
grad_box((50, 164, 64, 190), WOOD_T, WOOD_B, 3)
d.line([(38 * S, 152 * S), (164 * S, 152 * S)], fill=(232, 182, 122, 255), width=2 * S)
chair = c.resize((CW, CH), Image.LANCZOS)
chair.save(os.path.join(W, "kursi_masinis.png"))
base = Image.open(p).convert("RGBA")
base.alpha_composite(chair, (382, 622 - CH))
base.save(p)
print("kursi masinis baru")

# ---------------------------------------------------------------- konter bar Gerbong Makan (lapisan depan)
# barista & koki berdiri DI BALIK konter: badan konter + barang di atasnya digambar di depan mereka
mk = np.asarray(Image.open(os.path.join(W, "makan.png")).convert("RGBA")).astype(int)
hh, ww = mk.shape[:2]
m = np.zeros((hh, ww), bool)
m[254:382, 80:394] = True                         # badan konter (depan & atas)
ref = np.array([236, 220, 196])                    # dinding krem di belakang barang
zone = np.zeros((hh, ww), bool)
zone[196:258, 100:180] = True
zone[214:258, 180:380] = True
diff = np.abs(mk[:, :, :3] - ref).sum(2) > 70
scenery = (mk[:, :, 1] > mk[:, :, 0] + 4) | (mk[:, :, 2] > mk[:, :, 0] + 4)     # pemandangan jendela
diff &= ~scenery
from scipy import ndimage as _nd
items = _nd.binary_opening(zone & diff, iterations=1)
items = _nd.binary_closing(items, iterations=2) & zone
m |= items
alpha = (_nd.gaussian_filter(m.astype(float), 0.7) * 255).astype(np.uint8)
ov = mk.astype(np.uint8).copy()
ov[:, :, 3] = np.minimum(ov[:, :, 3], alpha)
Image.fromarray(ov, "RGBA").save(os.path.join(W, "makan_konter.png"))
print("konter")

# barang bawaan di atas meja dihapus (game menggambar pesanan penumpang di meja)
import subprocess, sys as _sys
subprocess.run([_sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "clear_tables.py")], check=True)

# anak tangga di ujung gerbong dihapus: lantai datar
subprocess.run([_sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "remove_steps.py")], check=True)
