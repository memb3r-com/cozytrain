# Potong ilustrasi gerbong (art/source/gerbong/<jenis>.jpg) jadi PNG transparan untuk game.
# Bagian bawah roda & rel dibuang: roda digambar ulang & diputar oleh game (train.gd).
# Pakai: python3 tools/crop_wagons.py → godot/assets/wagons/<jenis>.png + wagons.json
import glob, json, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "godot/assets/wagons")
os.makedirs(OUT, exist_ok=True)

# posisi roda (piksel gambar sumber) & batas potong
CAR = {"y0": 108, "cut": 642, "wheels": [[142, 634], [258, 634], [1173, 634], [1289, 634]], "r": 29}
LOCO = {"y0": 150, "cut": 950, "wheels": [[210, 939], [385, 939], [573, 939], [750, 939]], "r": 47}


def crop(path, spec):
    im = Image.open(path).convert("RGB")
    a = np.asarray(im).astype(int)
    h, w, _ = a.shape
    bg = a[8, 8]
    d = np.sqrt(((a - bg) ** 2).sum(2))
    sat = a.max(2) - a.min(2)
    lum = a.mean(2)
    cand = (d < 24) | ((lum > 200) & (sat < 30))
    yy = np.arange(h)[:, None] * np.ones((1, w))
    # rumput & kerikil di sekitar kolong
    green = (a[:, :, 1] > a[:, :, 0] + 6) & (a[:, :, 1] > a[:, :, 2] + 6)
    cand |= green & (yy > spec["cut"] - 70)
    cand |= (lum > 165) & (yy > spec["cut"] - 48)          # rumput & latar terang di kolong
    cand[: spec["y0"], :] = True
    cand[spec["cut"]:, :] = True
    seed = np.zeros_like(cand)
    seed[0, :] = seed[-1, :] = seed[:, 0] = seed[:, -1] = True
    bgm = ndimage.binary_propagation(seed & cand, mask=cand)
    fg = ~bgm
    fg[: spec["y0"], :] = False
    fg[spec["cut"]:, :] = False
    lab, n = ndimage.label(fg)
    sizes = ndimage.sum(fg, lab, range(1, n + 1))
    fg = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > 400])
    alpha = np.clip(ndimage.gaussian_filter(fg.astype(float), 0.7) * 1.5, 0, 1)
    ys, xs = np.nonzero(fg)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    rgba = np.dstack([a, (alpha * 255).astype(int)]).astype(np.uint8)
    out = Image.fromarray(rgba, "RGBA").crop((x0, y0, x1, y1))
    # badan gerbong: baris tengah (tanpa ventilasi atap & sambungan karet di ujung)
    mid = fg[int(h * 0.55)]
    mx = np.nonzero(mid)[0]
    colx = int((mx.min() + mx.max()) * 0.5)
    for cx in range(colx - 300, colx + 300, 7):          # atap: baris pertama badan (lewati ventilasi)
        pass
    col = fg[:, int(mx.min() + (mx.max() - mx.min()) * 0.28)]
    top = int(np.nonzero(col)[0].min())
    return out, {"ox": int(x0), "oy": int(y0), "bx0": int(mx.min()), "bx1": int(mx.max() + 1), "top": top,
                 "wheels": spec["wheels"], "r": spec["r"], "w": out.width, "h": out.height}


meta = {}
for p in sorted(glob.glob(os.path.join(ROOT, "art/source/gerbong/*.jpg"))):
    name = os.path.basename(p)[:-4]
    spec = LOCO if name == "lokomotif" else CAR
    img, info = crop(p, spec)
    img.save(os.path.join(OUT, name + ".png"))
    meta[name] = info
    print(name, info)
json.dump(meta, open(os.path.join(OUT, "wagons.json"), "w"), indent=1)
