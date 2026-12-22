# Pose tambahan pramugari (pemain): dorong troli, angkat koper, menunjukkan arah.
# Sumber: art/source/pemain/pose_tambahan.jpg (latar biru polos).
import json, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art/source/pemain/pose_tambahan.jpg")
CH = os.path.join(ROOT, "godot/assets/chars/pemain")
A = json.load(open(os.path.join(ROOT, "godot/assets/chars/anchors.json")))
img = np.asarray(Image.open(SRC).convert("RGB")).astype(int)
BG = np.array([75, 130, 195])
CELLS = {"dorong": (60, 40, 500, 720), "angkat": (520, 40, 930, 720), "arah": (930, 40, 1300, 720)}


def cut(box):
    x0, y0, x1, y1 = box
    a = img[y0:y1, x0:x1]
    dist = np.abs(a - BG).sum(2)
    bg = dist < 70
    alpha = ~bg
    alpha = ndimage.binary_opening(alpha, iterations=1)
    lab, n = ndimage.label(alpha)
    sizes = ndimage.sum(alpha, lab, range(1, n + 1))
    keep = [i + 1 for i, s in enumerate(sizes) if s > 400]
    alpha = np.isin(lab, keep)
    out = np.dstack([a.astype(np.uint8), (alpha * 255).astype(np.uint8)])
    return out


res = {}
for name, box in CELLS.items():
    o = cut(box)
    if name == "angkat":
        # buang rak di atas (abu kebiruan), koper (cokelat keabuan) tetap
        rgb = o[:, :, :3].astype(int)
        h = o.shape[0]
        rack = (rgb[:, :, 2] > rgb[:, :, 0] + 6) & (rgb.sum(2) > 420)
        rack[int(h * 0.3):] = False
        o[rack, 3] = 0
        lab, n = ndimage.label(o[:, :, 3] > 0)
        sizes = ndimage.sum(o[:, :, 3] > 0, lab, range(1, n + 1))
        big = np.argmax(sizes) + 1
        o[lab != big, 3] = 0
    if name == "arah":
        # celana biru di bawah rok -> stoking abu-abu seperti pose lain
        rgb = o[:, :, :3].astype(float)
        h = o.shape[0]
        al = o[:, :, 3] > 0
        widths = al.sum(1)
        ys = np.where(widths > 0)[0]
        bottom = ys.max()
        hem = int(h * 0.74)
        blue = (rgb[:, :, 2] > rgb[:, :, 0] + 12) & al
        reg = np.zeros(al.shape, bool)
        reg[hem: int(bottom - h * 0.07)] = True
        m = reg & blue
        lum = (rgb[:, :, 0] * 0.3 + rgb[:, :, 1] * 0.59 + rgb[:, :, 2] * 0.11) / 255
        ref = np.median(lum[m]) if m.any() else 0.3
        st = np.array([113.0, 93.0, 83.0])
        new = st[None, None, :] * np.clip(lum / max(ref, 1e-3), 0.55, 1.35)[:, :, None]
        o[m, :3] = np.clip(new[m], 0, 255).astype(np.uint8)
    ys, xs = np.where(o[:, :, 3] > 0)
    o = o[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1]
    res[name] = o

# skala: tinggi pose "arah" (berdiri) = tinggi diam.png
k = A["pemain"]["diam"]["h"] / res["arah"].shape[0]
for name, o in res.items():
    im = Image.fromarray(o, "RGBA")
    im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
    a = np.asarray(im)
    h, w = a.shape[:2]
    # jangkar = tengah kaki (baris bawah), untuk dorong hanya kaki orangnya (kiri, sebelum troli)
    rows = a[h - int(h * 0.06):, :, 3] > 60
    cols = np.where(rows.any(0))[0]
    if name == "dorong":
        cols = cols[cols < w * 0.5]
    ax = float((cols.min() + cols.max()) / 2) if len(cols) else w / 2
    im.save(os.path.join(CH, name + ".png"))
    A["pemain"][name] = {"ax": ax, "ay": float(h - 2), "w": int(w), "h": int(h)}
    print(name, A["pemain"][name])
json.dump(A, open(os.path.join(ROOT, "godot/assets/chars/anchors.json"), "w"), indent=1)

# frame kedua dorong: kaki rapat diambil dari pose diam (troli tetap) supaya terlihat melangkah
im = np.asarray(Image.open(os.path.join(CH, "dorong.png")).convert("RGBA")).copy()
dm = np.asarray(Image.open(os.path.join(CH, "diam.png")).convert("RGBA"))
A = json.load(open(os.path.join(ROOT, "godot/assets/chars/anchors.json")))
h, w = im.shape[:2]
def hem_row(a, xlim):
    r = a[:, :xlim, :3].astype(int)
    navy = (r[:, :, 2] > r[:, :, 0] + 40) & (r[:, :, 2] > 90) & (r[:, :, 1] < 105) & (a[:, :xlim, 3] > 200)
    rows = np.where(navy.sum(1) > 8)[0]
    return int(rows.max()) + 1


cut_y = hem_row(im, int(w * 0.48))
# tiang kiri troli: kolom abu-abu panjang di setengah kanan bawah
rgbf = im[:, :, :3].astype(float) / 255
mxv = rgbf.max(2)
mnv = rgbf.min(2)
metal = (((mxv - mnv) / np.maximum(mxv, 1e-6)) < 0.2) & (mxv > 0.36) & (im[:, :, 3] > 0)
runs = metal[cut_y:].sum(0)
cand = [x for x in range(int(w * 0.3), int(w * 0.7)) if runs[x] > (h - cut_y) * 0.5]
post = min(cand) if cand else int(w * 0.48)
out = im.copy()
out[cut_y:, : post - 1] = 0
hd = dm.shape[0]
dcut = hem_row(dm, dm.shape[1])
legs = dm[dcut:]
ax = A["pemain"]["dorong"]["ax"]
dax = A["pemain"]["diam"]["ax"]
ox = int(round(ax - dax))
oy = h - legs.shape[0] - (hd - 1 - int(A["pemain"]["diam"]["ay"])) + (h - 1 - int(A["pemain"]["dorong"]["ay"]))
oy = h - legs.shape[0]
for yy in range(legs.shape[0]):
    Y = oy + yy
    if Y >= h: break
    for xx in range(legs.shape[1]):
        X = ox + xx
        if 0 <= X < post - 1 and legs[yy, xx, 3] > 0:
            out[Y, X] = legs[yy, xx]
Image.fromarray(out).save(os.path.join(CH, "dorongb.png"))
A["pemain"]["dorongb"] = dict(A["pemain"]["dorong"])
json.dump(A, open(os.path.join(ROOT, "godot/assets/chars/anchors.json"), "w"), indent=1)
print("dorongb post", post, "cut", cut_y, h, "dcut", dcut, hd)

# troli digambar ulang oleh game (isi troli bisa diatur): hapus troli bawaan kecuali pegangan di tangan
for f in ["dorong", "dorongb"]:
    p = os.path.join(CH, f + ".png")
    im = np.asarray(Image.open(p).convert("RGBA")).copy()
    h, w = im.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    erase = (xx >= 97) & ~((xx < 142) & (yy < 189))
    im[erase, 3] = 0
    Image.fromarray(im).save(p)

# sisa putih kecil di ujung pegangan
for f in ["dorong", "dorongb"]:
    p = os.path.join(CH, f + ".png")
    im = np.asarray(Image.open(p).convert("RGBA")).copy()
    reg = im[183:196, 128:152]
    reg[reg[:, :, :3].astype(int).sum(2) > 600, 3] = 0
    Image.fromarray(im).save(p)
