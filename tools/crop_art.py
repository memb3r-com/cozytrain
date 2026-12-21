# Potong sheet pose ilustrasi (8 sel) jadi sprite PNG transparan + titik jangkar kaki.
# Pakai: python3 tools/crop_art.py   (baca art/source/sheet_<peran>.jpg → godot/assets/chars/<peran>/<pose>.png)
import json, glob, os
import numpy as np
from PIL import Image
from scipy import ndimage

POSES = ["diam", "jalan1", "jalan2", "duduk", "bekerja", "tidur", "datar", "marah"]
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "godot/assets/chars")
SCALE = 1.0          # simpan pada resolusi sumber


def cells(img):
    a = np.asarray(img.convert("RGB")).astype(int)
    page = (np.abs(a - a[5, 5]).sum(2) < 10)
    row = page[100]
    xs = [x for x in range(1, a.shape[1]) if row[x] != row[x - 1]]
    # pasangan tepi sel: dari halaman → sel, sel → halaman (ambil yang panjang)
    runs = []
    start = None
    for x in range(1, a.shape[1]):
        if row[x - 1] and not row[x]: start = x
        if not row[x - 1] and row[x] and start is not None:
            if x - start > 150: runs.append((start, x))
            start = None
    x = runs[0][0] + 12
    cellc = np.array([246, 234, 210])
    isc = np.abs(a[:, x] - cellc).sum(1) < 14
    ys = [y for y in range(40, a.shape[0]) if isc[y]]
    return runs, ys[0], ys[-1] + 1


def cutout(cell):
    a = np.asarray(cell.convert("RGB")).astype(int)
    h, w, _ = a.shape
    bg = np.median(np.concatenate([a[3:8, 10:w - 10].reshape(-1, 3), a[h - 8:h - 3, 10:w - 10].reshape(-1, 3)]), 0)
    d = np.sqrt(((a - bg) ** 2).sum(2))
    lum = a.mean(2)
    sat = a.max(2) - a.min(2)
    # latar & bayangan lembut di kaki: krem pucat bersaturasi rendah-sedang
    cand = (d < 26) | ((d < 70) & (lum > 180) & (sat < 70) & (np.arange(h)[:, None] > h * 0.75))
    seed = np.zeros_like(cand)
    seed[0, :] = seed[-1, :] = seed[:, 0] = seed[:, -1] = True
    bgm = ndimage.binary_propagation(seed & cand, mask=cand)
    fg = ~bgm
    # buang bintik kecil, rapikan tepi
    lab, n = ndimage.label(fg)
    if n:
        sizes = ndimage.sum(fg, lab, range(1, n + 1))
        keep = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > 120])
        fg = keep
    fg = ndimage.binary_fill_holes(fg) | fg
    alpha = ndimage.gaussian_filter(fg.astype(float), 0.6)
    alpha = np.clip((alpha - 0.15) / 0.7, 0, 1)
    rgba = np.dstack([a, (alpha * 255).astype(int)]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA"), fg


def main():
    meta = {}
    for f in sorted(glob.glob(os.path.join(ROOT, "art/source/sheet_*.jpg"))):
        role = os.path.basename(f)[6:-4]
        img = Image.open(f)
        runs, y0, y1 = cells(img)
        assert len(runs) == 8, (role, runs)
        os.makedirs(os.path.join(OUT, role), exist_ok=True)
        info = {}
        anchor_x = None
        for j, (x0, x1) in enumerate(runs):
            cell = img.crop((x0 + 3, y0 + 3, x1 - 3, y1 - 3))
            spr, fg = cutout(cell)
            ys, xs = np.nonzero(fg)
            bx0, bx1, by0, by1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
            foot = by1
            if j == 0:
                # jangkar x = tengah badan pada 30% bawah pose diam
                low = fg[int(by0 + (by1 - by0) * 0.7):by1]
                lx = np.nonzero(low)[1]
                anchor_x = float((lx.min() + lx.max()) / 2)
            pad = 2
            box = (max(bx0 - pad, 0), max(by0 - pad, 0), min(bx1 + pad, fg.shape[1]), min(by1 + pad, fg.shape[0]))
            out = spr.crop(box)
            out.save(os.path.join(OUT, role, POSES[j] + ".png"))
            if POSES[j] in ("tidur",):
                anchor_use = (box[0] + box[2]) / 2
            else:
                anchor_use = anchor_x
            info[POSES[j]] = {"ax": round(float(anchor_use - box[0]), 1), "ay": round(float(foot - box[1]), 1), "w": int(out.width), "h": int(out.height)}
        meta[role] = info
        print(role, info["diam"])
    json.dump(meta, open(os.path.join(OUT, "anchors.json"), "w"), indent=1)


main()
