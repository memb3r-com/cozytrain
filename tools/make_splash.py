# Gambar layar loading "Cozy Train" (1920x1080): pemandangan, stasiun, karakter utama.
import json, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = os.path.join(ROOT, "godot")
W, H = 2340, 1080
FONT = os.path.join(G, "assets/fonts/Fredoka-SemiBold.woff2")
A = json.load(open(os.path.join(G, "assets/chars/anchors.json")))

bg = Image.open(os.path.join(ROOT, "art/source/bg/pemandangan.jpg")).convert("RGBA")
s = max(H / bg.height * 1.05, W / bg.width)
bg = bg.resize((int(bg.width * s), int(bg.height * s)), Image.LANCZOS)
x0 = (bg.width - W) // 2
img = bg.crop((x0, bg.height - H - 20, x0 + W, bg.height - 20))

# peron
d = ImageDraw.Draw(img)
PT = 900
d.rectangle((0, PT, W, H), fill=(233, 220, 194))
d.rectangle((0, PT, W, PT + 26), fill=(241, 199, 78))
for x in range(0, W, 16):
    for k in range(2):
        d.ellipse((x + 6, PT + 6 + k * 10, x + 10, PT + 10 + k * 10), fill=(214, 165, 49))
for y in range(PT + 26, H, 60):
    d.line((0, y, W, y), fill=(203, 183, 152), width=2)
for x in range(0, W, 120):
    for y in range(PT + 26, H, 60):
        ox = 60 if ((y - PT) // 60) % 2 else 0
        d.line((x + ox, y, x + ox, min(y + 60, H)), fill=(203, 183, 152), width=2)


def put(name, cx, base, height):
    im = Image.open(os.path.join(G, "assets/station", name + ".png")).convert("RGBA")
    k = height / im.height
    im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
    img.alpha_composite(im, (int(cx - im.width / 2), int(base - im.height)))


put("kios", 80, PT + 30, 260)
put("loket", 300 + (W - 1920) // 2, PT + 20, 520)
put("halte", 1620 + (W - 1920) // 2, PT + 20, 600)
# tulis nama game di papan halte
hm = json.load(open(os.path.join(G, "assets/station/stations.json")))["halte"]
hk = 600 / hm["h"]
lx = 1620 + (W - 1920) // 2 - hm["w"] * hk / 2 + hm["label"][0] * hk
ly = PT + 20 - 600 + hm["label"][1] * hk
lb = hm["label"]
fsz = 40
fl = ImageFont.truetype(FONT, fsz)
while d.textlength("COZY TRAIN", font=fl) > lb[5] * hk and fsz > 10:
    fsz -= 1
    fl = ImageFont.truetype(FONT, fsz)
lw = d.textlength("COZY TRAIN", font=fl)
layer = Image.new("RGBA", (int(lw) + 40, fsz * 2), (0, 0, 0, 0))
ImageDraw.Draw(layer).text((20, fsz * 0.35), "COZY TRAIN", font=fl, fill=(90, 58, 36))
layer = layer.rotate(-lb[4], resample=Image.BICUBIC, expand=True)
img.alpha_composite(layer, (int(lx - layer.width / 2), int(ly - layer.height / 2)))
put("lampu", 640 + (W - 1920) // 2, PT + 40, 330)
put("lampu", 1290 + (W - 1920) // 2, PT + 40, 330)

# karakter utama berjajar (urutan kiri -> kanan)
CAST = [("penumpang_kakek", "diam", False), ("koki", "diam", False), ("barista", "diam", False), ("masinis", "diam", False),
        ("pemain", "jalan2", False), ("pramugara", "diam", True), ("kondektur", "diam", True), ("restorasi", "diam", True),
        ("penumpang_wanita", "diam", True)]
CH = 330
step = 172
startx = W / 2 - step * (len(CAST) - 1) / 2
for i, (role, pose, flip) in enumerate(CAST):
    im = Image.open(os.path.join(G, "assets/chars", role, pose + ".png")).convert("RGBA")
    a = A[role][pose]
    h_ref = A[role]["diam"]["h"]
    k = CH / h_ref * (1.12 if role == "pemain" else 1.0)
    im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
    ax = a["ax"] * k
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
        ax = im.width - ax
    feet = H - 40 + (12 if i % 2 else 0)
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse((startx + i * step - 60, feet - 12, startx + i * step + 60, feet + 12), fill=(80, 60, 40, 70))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))
    img.alpha_composite(im, (int(startx + i * step - ax), int(feet - a["ay"] * k)))

# judul
title = "Cozy Train"
f = ImageFont.truetype(FONT, 190)
f2 = ImageFont.truetype(FONT, 58)
tw = d.textlength(title, font=f)
tx, ty = (W - tw) / 2, 70
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(glow).text((tx, ty), title, font=f, fill=(90, 50, 25, 255), stroke_width=22, stroke_fill=(90, 50, 25, 255))
img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(3)))
d = ImageDraw.Draw(img)
d.text((tx, ty + 10), title, font=f, fill=(120, 66, 34), stroke_width=16, stroke_fill=(120, 66, 34))
d.text((tx, ty), title, font=f, fill=(255, 246, 225), stroke_width=12, stroke_fill=(107, 58, 30))
d.text((tx + 8, ty + 4), title, font=f, fill=(255, 214, 120))
d.text((tx, ty), title, font=f, fill=(255, 248, 232))
sub = "Attendant Simulator"
sw = d.textlength(sub, font=f2)
pad = 34
box = ((W - sw) / 2 - pad, ty + 250, (W + sw) / 2 + pad, ty + 250 + 86)
d.rounded_rectangle(box, 43, fill=(193, 84, 62), outline=(107, 58, 30), width=6)
d.text(((W - sw) / 2, ty + 258), sub, font=f2, fill=(255, 248, 232))
out = os.path.join(G, "web_extra", "splash.jpg")
img.convert("RGB").save(out, quality=86)
img.convert("RGB").save(os.path.join(ROOT, "art/splash/cozy-train-splash.png"))
print(out)
