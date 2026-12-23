# Hapus anak tangga di ujung gerbong (eko kiri-kanan, bisnis kanan): lantai gerbong datar.
# Kotak diisi ulang baris per baris dari satu kolom lantai/dinding yang bersih (pola papan lantai
# berupa garis mendatar, jadi tetap menyambung).
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W = os.path.join(ROOT, "godot/assets/wagons")
# wagon: [(x0, y0, x1, y1, kolom_sumber), ...]  (koordinat PNG)
STEPS = {
	"eko": [(41, 343, 117, 412, 152), (1289, 345, 1347, 404, 1240)],
	"bisnis": [(1278, 350, 1338, 400, 1218), (1256, 370, 1278, 400, 1218)],
}
rng = np.random.default_rng(3)
for k, boxes in STEPS.items():
	p = os.path.join(W, k + ".png")
	a = np.asarray(Image.open(p).convert("RGBA")).astype(float)
	for x0, y0, x1, y1, sx in boxes:
		col = a[y0:y1, sx:sx + 1, :3]
		n = x1 - x0
		fill = np.repeat(col, n, axis=1) + rng.normal(0, 2.0, (y1 - y0, n, 1))
		a[y0:y1, x0:x1, :3] = fill
	Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(p)
	print(k)
