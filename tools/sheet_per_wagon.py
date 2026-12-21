# Satu gambar per gerbong dengan judul. Pakai: python3 tools/sheet_per_wagon.py /tmp/sheets/wagons art/sheets/per-gerbong
import os, sys, json
from PIL import Image, ImageDraw, ImageFont
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
F = lambda s: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", s)
BG = (251, 243, 228); LN = (90, 62, 43)
PICK = [("00_lokomotif", "Lokomotif"), ("01_penumpang_eko", "Gerbong Ekonomi"), ("03_penumpang_bisnis", "Gerbong Bisnis"),
        ("04_penumpang_eksekutif", "Gerbong Eksekutif"), ("05_penumpang_luxury", "Gerbong Luxury"), ("06_sleeper", "Gerbong Sleeper"),
        ("09_makan", "Gerbong Makan (Dining Car)"), ("10_restorasi", "Gerbong Restorasi")]
CARGO = ["bagasi","barang","tangki","datar","tertutup","terbuka","pendingin","petikemas","kendaraan","pos","pembangkit","inspeksi","perawatan","derek","penolong","ternak","kayu","batubara","semen","mineral","kimia","militer"]
for n, (f, name) in enumerate(PICK, 1):
    raw = Image.open(f"{src}/{f}.png").convert("RGB")      # tangkapan layar 1920x1080 dari --sheets
    cw = 600 if f.startswith("00") else (1040 if any(f.endswith(c) for c in CARGO) else 1440)
    z = min(1920 / (cw + 140), 1.3)
    sy = lambda Y: int(540 + (Y - 600) * z)
    half = min(960, int(cw * z / 2) + 14)
    w = raw.crop((960 - half, max(0, sy(272)), 960 + half, min(1080, sy(900))))
    im = Image.new("RGB", (w.width + 80, w.height + 150), BG)
    d = ImageDraw.Draw(im)
    d.text((40, 36), f"Cozy Train - {name}", font=F(52), fill=LN)
    d.rounded_rectangle([30, 115, w.width + 50, w.height + 135], radius=24, fill=(246, 234, 210))
    im.paste(w, (40, 125))
    im.save(f"{out}/{n:02d} {name.replace('(', '').replace(')', '')}.png")
print("ok")
