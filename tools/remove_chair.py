# Hapus kursi bawaan dari sprite pose "duduk" penumpang, karena kursi kereta sudah dilukis di gerbong.
# Kursi ada di area yang sama di keempat gambar (sandaran kiri, dudukan di bawah paha, kaki besi di bawah);
# di dalam area itu hanya piksel berwarna kursi (cokelat muda kusam, abu-abu, garis luar) yang dihapus.
# Pakai: python3 tools/remove_chair.py  → godot/assets/chars/penumpang_*/duduk_tanpa_kursi.png
import glob, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# kotak area kursi (pecahan lebar/tinggi gambar): x0, y0, x1, y1
ZONES = [(0.00, 0.18, 0.19, 0.34),   # bantal kepala
         (0.00, 0.32, 0.30, 0.80),   # sandaran
         (0.00, 0.70, 0.64, 0.84),   # dudukan
         (0.12, 0.80, 0.62, 1.00)]   # kaki besi


def run(path):
    im = Image.open(path).convert("RGBA")
    a = np.asarray(im).astype(int)
    h, w = a.shape[:2]
    rgb = a[:, :, :3]
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    lum = rgb.mean(2)
    sat = rgb.max(2) - rgb.min(2)
    zone = np.zeros((h, w), bool)
    for x0, y0, x1, y1 in ZONES:
        zone[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)] = True
    taupe = (r >= g - 4) & (g >= b - 6) & (sat >= 10) & (sat <= 62) & (lum >= 92) & (lum <= 225)
    grey = (sat < 24) & (lum >= 70) & (lum <= 218)
    line = lum < 62
    op = a[:, :, 3] > 20
    chair = zone & op & (taupe | grey | line)
    keep = op & ~chair
    # rapikan: garis luar di area kursi yang menempel badan tetap dipakai sebagai garis badan
    body = keep & (lum >= 62)
    keep |= zone & op & line & ndimage.binary_dilation(body, iterations=1)
    keep = ndimage.binary_opening(keep, iterations=1) | (keep & ~zone)
    lab, n = ndimage.label(keep)
    if n:
        sizes = ndimage.sum(keep, lab, range(1, n + 1))
        keep = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > 60])
    soft = ndimage.gaussian_filter(keep.astype(float), 0.5)
    out = a.copy()
    out[:, :, 3] = (np.minimum(a[:, :, 3] / 255.0, np.clip(soft * 1.4, 0, 1)) * 255).astype(int)
    Image.fromarray(out.astype(np.uint8), "RGBA").save(path.replace("duduk.png", "duduk_tanpa_kursi.png"))


for p in sorted(glob.glob(os.path.join(ROOT, "godot/assets/chars/penumpang_*/duduk.png"))):
    run(p)
    print(os.path.basename(os.path.dirname(p)))
