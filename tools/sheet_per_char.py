# Satu gambar per karakter berisi 8 pose. Pakai: python3 tools/sheet_per_char.py /tmp/sheets art/sheets/per-karakter
import json, sys, re
from PIL import Image, ImageDraw, ImageFont
src, out = sys.argv[1], sys.argv[2]
F = lambda s: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", s)
BG = (251, 243, 228); LN = (90, 62, 43)
poses = [("stand_happy","Diam"),("walk0_happy","Jalan 1"),("walk1_happy","Jalan 2"),("sit_happy","Duduk"),("work_happy","Bekerja"),("lie_sleepy","Tidur"),("stand_neutral","Datar"),("stand_angry","Marah")]
idx = json.load(open(f"{src}/index.json"))["chars"]
only = sys.argv[3] if len(sys.argv) > 3 else ""
for n, c in enumerate(idx, 1):
    if only and not c["id"].startswith(only):
        continue
    alt = {"penumpang_": "Memesan", "pengacau_": "Beraksi"}
    labels = [next((v for k, v in alt.items() if c["id"].startswith(k) and l == "Bekerja"), l) for _, l in poses]
    imgs = [Image.open(f"{src}/chars/{c['id']}_{p}.png").convert("RGBA") for p, _ in poses]
    H, cell = 600, 380
    im = Image.new("RGB", (80 + cell * 8, H + 230), BG); d = ImageDraw.Draw(im)
    d.text((40, 30), f"Cozy Train - {c['name']}: semua pose", font=F(54), fill=LN)
    for j, (s, lab) in enumerate(zip(imgs, labels)):
        sc = min((cell - 30) / s.width, (H - 40) / s.height, 1.0)
        t = s.resize((int(s.width * sc), int(s.height * sc)), Image.LANCZOS)
        x, y = 40 + cell * j, 130
        d.rounded_rectangle([x + 8, y, x + cell - 8, y + H], radius=28, fill=(246, 234, 210))
        im.paste(t, (x + (cell - t.width) // 2, y + H - 24 - t.height), t)
        d.text((x + cell // 2, y + H + 44), lab, font=F(36), fill=(160, 82, 45), anchor="mm")
    name = re.sub(r"[^A-Za-z0-9 ]", "", c["name"]).strip()
    im.save(f"{out}/{n:02d} {name}.png")
print(len(idx))
