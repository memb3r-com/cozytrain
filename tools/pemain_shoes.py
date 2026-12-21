# Sepatu pramugari (pemain) dibuat hitam semua (di sheet sebagian pose bersepatu putih).
import glob, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for f in ["diam", "jalan1", "jalan1b", "jalan2", "jalan2b", "bekerja", "marah", "datar"]:
    p = os.path.join(ROOT, "godot/assets/chars/pemain", f + ".png")
    a = np.asarray(Image.open(p).convert("RGBA")).astype(float)
    h = a.shape[0]
    ys = np.where((a[:, :, 3] > 40).any(1))[0]
    bottom = ys.max()
    z0 = int(bottom - h * (0.11 if f.startswith("jalan1") and f != "jalan1b" else 0.085))
    al = a[:, :, 3] > 40
    zone = np.zeros(al.shape, bool)
    zone[z0:] = True
    filled = ndimage.binary_fill_holes(ndimage.binary_closing(al, iterations=3)) & zone
    rgb = a[:, :, :3] / 255
    mx = rgb.max(2)
    mn = rgb.min(2)
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    light = mx > 0.5
    # semua piksel sepatu (putih / cokelat) di baris telapak, termasuk bagian setengah transparan
    shoe = filled & (a[:, :, 3] > 15)
    # bagian dalam sepatu putih yang ikut terhapus jadi transparan: lubang kecil yang tertutup garis sepatu
    zal = al & zone
    filled2 = ndimage.binary_fill_holes(ndimage.binary_closing(zal, iterations=9)) & zone
    holes = (filled | filled2) & ~(a[:, :, 3] > 15)
    lab, n = ndimage.label(holes)
    for i in range(1, n + 1):
        ci = lab == i
        ys2 = np.where(ci.any(1))[0]
        if ci.sum() < 1500 and ys2.min() > z0 + 1:
            shoe |= ci
    # sisa latar krem di sela kaki
    bgd = np.abs(a[:, :, :3] - np.array([247, 235, 211])).sum(2)
    gap = (bgd < 50) & (a[:, :, 0] - a[:, :, 2] > 18)
    gap[: int(h * 0.72)] = False
    a[gap, 3] = 0
    if not shoe.any():
        continue
    lum = np.clip((rgb[:, :, 0] * 0.3 + rgb[:, :, 1] * 0.59 + rgb[:, :, 2] * 0.11), 0, 1)
    shade = 0.55 + 0.6 * lum
    dark = np.array([34, 30, 32]) * shade[:, :, None] + 10
    out = a.copy()
    out[shoe, :3] = np.clip(dark[shoe], 0, 255)
    out[shoe, 3] = 255
    Image.fromarray(out.astype(np.uint8)).save(p)
    print(f, int(shoe.sum()))

# pose "datar" memakai celana biru di bawah rok: jadikan stoking abu-abu seperti pose lain
p = os.path.join(ROOT, "godot/assets/chars/pemain/datar.png")
a = np.asarray(Image.open(p).convert("RGBA")).astype(float)
h = a.shape[0]
widths = (a[:, :, 3] > 40).sum(1)
ys = np.where(widths > 0)[0]
bottom = ys.max()
y0 = int(h * 0.7)
hem = y0 + int(np.argmax(widths[y0:] < widths[y0:int(h * 0.8)].max() * 0.7))
shoe_top = int(bottom - h * 0.085)
rgb = a[:, :, :3]
mx = rgb.max(2)
mn = rgb.min(2)
blue = (rgb[:, :, 2] > rgb[:, :, 0] + 12) & (a[:, :, 3] > 40)
reg = np.zeros(blue.shape, bool)
reg[hem + 1: shoe_top + 2] = True
m = reg & blue
lum = (rgb[:, :, 0] * 0.3 + rgb[:, :, 1] * 0.59 + rgb[:, :, 2] * 0.11) / 255
st = np.array([113.0, 93.0, 83.0])
ref = np.median(lum[m]) if m.any() else 0.3
new = st[None, None, :] * np.clip(lum / max(ref, 1e-3), 0.55, 1.35)[:, :, None]
a[m, :3] = np.clip(new[m], 0, 255)
Image.fromarray(a.astype(np.uint8)).save(p)
print("datar stoking", int(m.sum()), "hem", hem)
