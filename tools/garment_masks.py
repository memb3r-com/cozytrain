# Buat masker baju (cardigan) untuk sprite penumpang, supaya game bisa mengganti warna bajunya
# tanpa mengubah kulit, rambut, celana & sepatu. Pakai: python3 tools/garment_masks.py
import glob, os, colorsys
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# rentang warna baju utama per karakter: (hue min, hue max) derajat, sat min, val min, val max
RANGE = {
    "penumpang_wanita": [(318, 360), (0, 19)], "penumpang_pria": [(188, 232)],
    "penumpang_kakek": [(14, 38)], "penumpang_nenek": [(148, 188)],
}
LIMIT = {
    "penumpang_wanita": (0.13, 0.42, 0.97), "penumpang_pria": (0.18, 0.48, 0.95),
    "penumpang_kakek": (0.30, 0.42, 0.86), "penumpang_nenek": (0.14, 0.40, 0.95),
}
HEAD = 0.33   # bagian atas gambar (kepala) tidak pernah diwarnai ulang
HIP = {"penumpang_kakek": 0.6, "penumpang_wanita": 0.8}  # celana kakek warnanya mirip baju: potong di pinggang


def mask_for(path, role):
    a = np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255.0
    h, w = a.shape[:2]
    rgb = a[:, :, :3]
    mx, mn = rgb.max(2), rgb.min(2)
    v = mx
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    hsv_h = np.zeros((h, w))
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    d = np.maximum(mx - mn, 1e-6)
    hsv_h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    smin, vmin, vmax = LIMIT[role]
    m = np.zeros((h, w), bool)
    for h0, h1 in RANGE[role]:
        m |= (hsv_h >= h0) & (hsv_h <= h1)
    m &= (s >= smin) & (v >= vmin) & (v <= vmax) & (a[:, :, 3] > 0.3)
    m[: int(h * HEAD), :] = False
    if role in HIP:
        m[int(h * HIP[role]) :, :] = False
    m = ndimage.binary_opening(m, iterations=1)
    m = ndimage.binary_closing(m, iterations=3)
    m = ndimage.binary_fill_holes(m) & (a[:, :, 3] > 0.3)
    lab, n = ndimage.label(m)
    if n:
        sizes = ndimage.sum(m, lab, range(1, n + 1))
        m = np.isin(lab, [i + 1 for i, sz in enumerate(sizes) if sz > 30])
    soft = ndimage.gaussian_filter(m.astype(float), 0.8)
    Image.fromarray((np.clip(soft * 1.3, 0, 1) * 255).astype(np.uint8), "L").save(path.replace(".png", "_mask.png"))


for role in RANGE:
    for p in sorted(glob.glob(os.path.join(ROOT, "godot/assets/chars", role, "*.png"))):
        if p.endswith("_mask.png") or p.endswith("tidur.png") or p.endswith("duduk.png"):
            continue
        mask_for(p, role)
    print(role)
