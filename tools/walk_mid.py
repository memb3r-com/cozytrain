# Buat frame "langkah tengah" untuk animasi jalan: badan dari jalan1/jalan2 + kaki rapat dari diam,
# supaya siklus jalan1 -> jalan1b -> jalan2 -> jalan2b kakinya terlihat melangkah.
# Juga membersihkan sisa bayangan lantai di bawah kaki frame jalan.
import json, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CH = os.path.join(ROOT, "godot/assets/chars")
A = json.load(open(os.path.join(CH, "anchors.json")))
CUT = 0.67
# kaki "diam" beda pakaian dengan frame jalan (rok vs celana): jangan dibuat frame tengahnya
SKIP = {("penumpang_wanita", "jalan1"), ("penumpang_wanita", "jalan2"), ("kondektur", "jalan2"), ("penumpang_nenek", "jalan1"), ("penumpang_nenek", "jalan2"), ("penumpang_kakek", "jalan2")}   # garis potong badan/kaki (proporsi tinggi dari atas)


def load(p):
    return np.asarray(Image.open(p).convert("RGBA")).copy()


def clean_shadow(a):
    h = a.shape[0]
    rgb = a[:, :, :3].astype(float) / 255
    mx, mn = rgb.max(2), rgb.min(2)
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    zone = np.zeros(a.shape[:2], bool)
    zone[int(h * 0.9):] = True
    sh = zone & (sat < 0.22) & (mx > 0.55) & (mx < 0.93) & (a[:, :, 3] > 0)
    # bayangan = krem pucat; sepatu putih (sangat terang) & sepatu gelap tidak kena
    beige = (rgb[:, :, 0] > rgb[:, :, 2] + 0.04)
    a[sh & beige, 3] = 0
    return a


def center_x(a, y0, y1):
    band = a[y0:y1, :, 3] > 128
    xs = np.where(band.any(0))[0]
    if len(xs) == 0:
        return a.shape[1] / 2
    cols = band.sum(0)
    return float((cols * np.arange(len(cols))).sum() / max(cols.sum(), 1))


import sys
ONLY = sys.argv[1:]          # opsional: hanya peran tertentu, mis. kacau_pencopet
for role, poses in A.items():
    if not isinstance(poses, dict) or "jalan1" not in poses or "diam" not in poses:
        continue
    if ONLY and role not in ONLY:
        continue
    d = load(os.path.join(CH, role, "diam.png"))
    for wk in ["jalan1", "jalan2"]:
        p = os.path.join(CH, role, wk + ".png")
        kac = role.startswith("kacau_")      # pengacau: latar sudah bersih; frame tengah dari frame jalannya sendiri
        w = load(p) if kac else clean_shadow(load(p))
        Image.fromarray(w).save(p)
        bp = os.path.join(CH, role, wk + "b.png")
        if (role, wk) in SKIP or kac:
            if os.path.exists(bp): os.remove(bp)
            poses.pop(wk + "b", None)
            if wk == "jalan1" or kac:
                # pakaian beda dengan pose diam: rapatkan kaki jalan1 sendiri (geser dua kaki ke tengah)
                hw, ww = w.shape[:2]
                cut = int(hw * 0.7)
                feet = np.where((w[hw - 8:, :, 3] > 0).any(0))[0]
                cx = (feet.min() + feet.max()) / 2.0
                spread = (feet.max() - feet.min()) * 0.3
                out = np.zeros_like(w)
                out[:cut] = w[:cut]
                for yy in range(cut, hw):
                    t = (yy - cut) / max(hw - cut - 1, 1)
                    sh = int(round(t * spread))
                    row = w[yy]
                    xs = np.where(row[:, 3] > 0)[0]
                    for xx in xs:
                        if xx < cx:
                            nx = min(xx + sh, ww - 1)
                            out[yy, nx] = row[xx]
                    for xx in xs:
                        if xx >= cx:
                            nx = max(xx - sh, 0)
                            out[yy, nx] = row[xx]
                Image.fromarray(out).save(bp)
                poses[wk + "b"] = dict(poses[wk])
            continue
        hw, ww = w.shape[:2]
        hd, wd = d.shape[:2]
        cut_w = int(hw * CUT)
        cut_d = int(hd * CUT)
        leg_h = hd - cut_d
        # samakan posisi pinggul (tengah badan di sekitar garis potong)
        cxw = center_x(w, cut_w - 12, cut_w)
        cxd = center_x(d, cut_d - 12, cut_d)
        dx = int(round(cxw - cxd))
        x0 = min(0, dx)
        W = max(ww, dx + wd) - x0
        H = cut_w + leg_h
        out = np.zeros((H, W, 4), np.uint8)
        out[:cut_w, -x0: -x0 + ww] = w[:cut_w]
        legs = d[cut_d:]
        sub = out[cut_w:, dx - x0: dx - x0 + wd]
        m = legs[:, :, 3:4] > 0
        sub[:] = np.where(m, legs, sub)
        # tangan yang mengayun sedikit di bawah garis potong tetap dari frame jalan (di luar lebar kaki diam)
        lx = np.where((legs[:12, :, 3] > 0).any(0))[0]
        if len(lx):
            L0, L1 = lx.min() + dx - x0 - 3, lx.max() + dx - x0 + 3
            ext = int(hw * 0.1)
            for yy in range(cut_w, min(cut_w + ext, hw, H)):
                row = w[yy]
                for xx in range(ww):
                    X = xx - x0
                    if row[xx, 3] > 0 and (X < L0 or X > L1):
                        out[yy, X] = row[xx]
        Image.fromarray(out).save(os.path.join(CH, role, wk + "b.png"))
        a0 = poses[wk]
        poses[wk + "b"] = {"ax": float(cxw - x0 + (float(poses["diam"]["ax"]) - cxd)), "ay": float(H - (hd - float(poses["diam"]["ay"]))), "w": int(W), "h": int(H)}
    print(role)
json.dump(A, open(os.path.join(CH, "anchors.json"), "w"), indent=1)
