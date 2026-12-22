# Nampan kosong: hapus cangkir & kue bawaan dari pose "bekerja" pramugari/pramugara
# → bekerja_kosong.png. Game menggambar barang pesanan di atas nampan (posisi TRAY di npc.gd).
import json, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CH = os.path.join(ROOT, "godot/assets/chars")
A = json.load(open(os.path.join(CH, "anchors.json")))
# (x0, y0, x1, y1, mode): "all" = hapus semua; "keep_tray" = sisakan piksel abu nampan
CUTS = {
	"pemain": [(88, 100, 156, 131, "all"), (88, 131, 156, 137, "keep_tray")],
	"pramugara": [(93, 98, 128, 119, "all"), (97, 139, 153, 155, "all"), (120, 155, 153, 158, "keep_tray")],
}
for role, cuts in CUTS.items():
	p = os.path.join(CH, role, "bekerja.png")
	a = np.asarray(Image.open(p).convert("RGBA")).copy()
	rgb = a[:, :, :3].astype(int)
	lum = rgb.mean(2)
	sat = rgb.max(2) - rgb.min(2)
	tray = (sat < 28) & (lum > 95) & (lum < 212)
	for x0, y0, x1, y1, mode in cuts:
		reg = a[y0:y1, x0:x1]
		if mode == "all":
			reg[:, :, 3] = 0
		else:
			keep = tray[y0:y1, x0:x1]
			reg[~keep, 3] = 0
	Image.fromarray(a).save(os.path.join(CH, role, "bekerja_kosong.png"))
	A[role]["bekerja_kosong"] = dict(A[role]["bekerja"])
	print(role)
json.dump(A, open(os.path.join(CH, "anchors.json"), "w"), indent=1)
