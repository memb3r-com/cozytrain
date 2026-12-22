# Gambar troli pelayan (rangka + rak + roda) -> godot/assets/trolley.png
# Koordinat mengikuti px sumber gambar "dorong" pramugari (lihat scripts/trolley.gd).
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 6
X0, Y0, X1, Y1 = 70, 165, 205, 338
W, H = (X1 - X0) * S, (Y1 - Y0) * S
im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
LN = (84, 56, 38, 255)


def P(x, y):
    return (int(round((x - X0) * S)), int(round((y - Y0) * S)))


def rect(x0, y0, x1, y1, fill, r=1.5, w=1.6):
    d.rounded_rectangle([*P(x0, y0), *P(x1, y1)], int(r * S), fill=fill, outline=LN, width=int(w * S))


def grad(x0, y0, x1, y1, top, bot, r=1.5):
    a, b = P(x0, y0), P(x1, y1)
    g = Image.new("RGBA", (b[0] - a[0], b[1] - a[1]))
    gd = ImageDraw.Draw(g)
    for yy in range(g.height):
        t = yy / max(1, g.height - 1)
        gd.line([(0, yy), (g.width, yy)], fill=tuple(int(top[i] * (1 - t) + bot[i] * t) for i in range(3)) + (255,))
    m = Image.new("L", g.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, g.width - 1, g.height - 1], int(r * S), fill=255)
    im.paste(g, a, m)
    d.rounded_rectangle([*a, *b], int(r * S), outline=LN, width=int(1.6 * S))


STEEL_T, STEEL_B = (214, 220, 226), (150, 158, 168)
BACK = (176, 182, 190, 255)
# tiang belakang (lebih terang, sedikit masuk)
for x in (103, 186):
    rect(x - 1.6, 196, x + 1.6, 318, BACK, 1.2, 1.2)
# rak (nampan dengan bibir)
for y in (201, 251, 300):
    grad(95, y, 196, y + 7, STEEL_T, STEEL_B, 1.5)
    d.line([P(97, y + 1.6), P(194, y + 1.6)], fill=(245, 248, 250, 255), width=int(1 * S))
# tiang depan
for x in (96, 193):
    grad(x - 2.6, 192 if x > 100 else 186, x + 2.6, 320, (196, 202, 210), (136, 144, 154), 1.3)
# pegangan (sisi pendorong)
# sabuk bawah & roda
rect(94, 316, 197, 322, (110, 116, 126, 255), 1.5)
for x in (102, 189):
    d.ellipse([*P(x - 8, 319), *P(x + 8, 335)], fill=(58, 58, 64, 255), outline=LN, width=int(1.4 * S))
    d.ellipse([*P(x - 3, 324), *P(x + 3, 330)], fill=(150, 156, 166, 255))
im = im.resize((W // 2, H // 2), Image.LANCZOS)
# pegangan melengkung, bentuknya mengikuti pegangan di gambar pramugari mendorong
from PIL import ImageDraw as _ID
big = Image.new("RGBA", (W, H), (0, 0, 0, 0))
bd = _ID.Draw(big)
pts = [(96, 207), (89, 198), (86, 188), (90, 180), (98, 177.5), (128, 177), (136, 179.5), (140, 186)]
pp = [P(x, y) for x, y in pts]
bd.line(pp, fill=LN, width=int(5.4 * S), joint="curve")
for q in (pp[0], pp[-1]):
    bd.ellipse([q[0] - 2.7 * S, q[1] - 2.7 * S, q[0] + 2.7 * S, q[1] + 2.7 * S], fill=LN)
bd.line(pp, fill=(160, 167, 176, 255), width=int(3.2 * S), joint="curve")
bd.line([(x, y - S * 0.7) for x, y in pp[2:7]], fill=(226, 230, 236, 255), width=int(1.0 * S), joint="curve")
big = big.resize((W // 2, H // 2), Image.LANCZOS)
big.save(os.path.join(ROOT, "godot/assets/trolley_handle.png"))       # digambar hanya saat troli diparkir
im.save(os.path.join(ROOT, "godot/assets/trolley.png"))
print(im.size)
