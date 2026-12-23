class_name Decor
extends RefCounted
## Dekorasi gerbong: tiap item (kursi, meja, lampu, tanaman, karpet, pajangan) gambar terpisah
## dari assets/decor/atlas.png dan bisa dipasang, digeser, atau disimpan pemain.
## Koordinat = piksel gambar gerbong (assets/wagons/<jenis>.png).
## Data per gerbong: w.decor = {"seat": gaya kursi, "table": gaya meja, "items": [[id, x, y, balik], ...]}

## zona: floor (lantai), rug (karpet), wall (dinding), sill (ambang jendela), ceil (menggantung),
## table (di atas meja / rak buku), pillow (bantal di kursi)
const ITEMS := {
	# lampu
	"lampu_dinding": {"name": "Lampu Dinding", "cat": "lampu", "zone": "wall", "price": 12000, "cozy": 2, "glow": -8},
	"lampu_emas": {"name": "Lampu Dinding Emas", "cat": "lampu", "zone": "wall", "price": 28000, "cozy": 3, "lv": 3, "glow": -10},
	"lampu_meja": {"name": "Lampu Meja", "cat": "lampu", "zone": "table", "price": 10000, "cozy": 2, "glow": -28},
	"lampu_meja_emas": {"name": "Lampu Meja Emas", "cat": "lampu", "zone": "table", "price": 25000, "cozy": 3, "lv": 3, "glow": -32},
	"lampu_gantung": {"name": "Lampu Gantung", "cat": "lampu", "zone": "ceil", "price": 22000, "cozy": 3, "lv": 2, "glow": 110},
	"lentera": {"name": "Lentera Kuno", "cat": "lampu", "zone": "ceil", "price": 30000, "cozy": 3, "lv": 3, "glow": 88},
	"lampu_plafon": {"name": "Lampu Plafon", "cat": "lampu", "zone": "ceil", "price": 18000, "cozy": 2, "glow": 26},
	# tanaman
	"sansevieria": {"name": "Lidah Mertua", "cat": "tanaman", "zone": "floor", "price": 12000, "cozy": 2},
	"rumput_pot": {"name": "Rumput Pot", "cat": "tanaman", "zone": "floor", "price": 10000, "cozy": 2},
	"cemara_mini": {"name": "Cemara Mini", "cat": "tanaman", "zone": "floor", "price": 15000, "cozy": 2},
	"daun_tinggi": {"name": "Daun Tinggi", "cat": "tanaman", "zone": "floor", "price": 18000, "cozy": 3},
	"monstera": {"name": "Monstera", "cat": "tanaman", "zone": "floor", "price": 25000, "cozy": 3},
	"karet": {"name": "Karet Kebo", "cat": "tanaman", "zone": "floor", "price": 25000, "cozy": 3, "lv": 2},
	"pakis": {"name": "Pakis Rimbun", "cat": "tanaman", "zone": "floor", "price": 28000, "cozy": 3, "lv": 2},
	"palem_mini": {"name": "Palem Mini", "cat": "tanaman", "zone": "floor", "price": 30000, "cozy": 3, "lv": 2},
	"bunga_buku": {"name": "Bunga & Tumpukan Buku", "cat": "tanaman", "zone": "floor", "price": 32000, "cozy": 4, "lv": 3},
	"pot_sansi": {"name": "Pot Kecil", "cat": "tanaman", "zone": "sill", "price": 6000, "cozy": 1},
	"pot_basil": {"name": "Pot Kemangi", "cat": "tanaman", "zone": "sill", "price": 6000, "cozy": 1},
	"pot_bunga": {"name": "Pot Bunga", "cat": "tanaman", "zone": "sill", "price": 8000, "cozy": 1},
	"pot_lidah": {"name": "Pot Lidah Buaya", "cat": "tanaman", "zone": "sill", "price": 8000, "cozy": 1},
	"pot_kembar": {"name": "Pot Daun Lebar", "cat": "tanaman", "zone": "sill", "price": 10000, "cozy": 2},
	"pot_lili": {"name": "Pot Lili", "cat": "tanaman", "zone": "sill", "price": 14000, "cozy": 2, "lv": 2},
	"gantung_sirih": {"name": "Sirih Gantung", "cat": "tanaman", "zone": "ceil", "price": 16000, "cozy": 2},
	"gantung_rimbun": {"name": "Gantung Rimbun", "cat": "tanaman", "zone": "ceil", "price": 24000, "cozy": 3, "lv": 2},
	"vas_mawar": {"name": "Vas Mawar", "cat": "tanaman", "zone": "table", "price": 20000, "cozy": 3, "lv": 2},
	# karpet
	"karpet_anyam": {"name": "Karpet Anyam", "cat": "karpet", "zone": "rug", "price": 20000, "cozy": 2},
	"karpet_krem": {"name": "Karpet Krem", "cat": "karpet", "zone": "rug", "price": 24000, "cozy": 2},
	"karpet_biru": {"name": "Karpet Biru", "cat": "karpet", "zone": "rug", "price": 26000, "cozy": 3},
	"karpet_persia": {"name": "Karpet Persia", "cat": "karpet", "zone": "rug", "price": 32000, "cozy": 3, "lv": 2},
	"karpet_hijau": {"name": "Karpet Hijau", "cat": "karpet", "zone": "rug", "price": 32000, "cozy": 3, "lv": 2},
	"karpet_merah": {"name": "Karpet Merah", "cat": "karpet", "zone": "rug", "price": 45000, "cozy": 4, "lv": 3},
	"karpet_panjang": {"name": "Karpet Lorong", "cat": "karpet", "zone": "rug", "price": 60000, "cozy": 4, "lv": 3},
	"karpet_ungu": {"name": "Beludru Ungu", "cat": "karpet", "zone": "rug", "price": 90000, "cozy": 5, "lv": 5},
	"karpet_maroon": {"name": "Beludru Maroon", "cat": "karpet", "zone": "rug", "price": 120000, "cozy": 6, "lv": 7},
	# pajangan
	"bantal_oranye": {"name": "Bantal Oranye", "cat": "pajangan", "zone": "pillow", "price": 6000, "cozy": 1},
	"bantal_ungu": {"name": "Bantal Ungu", "cat": "pajangan", "zone": "pillow", "price": 6000, "cozy": 1},
	"bantal_motif": {"name": "Bantal Motif", "cat": "pajangan", "zone": "pillow", "price": 8000, "cozy": 1},
	"bingkai_1": {"name": "Lukisan Kecil", "cat": "pajangan", "zone": "wall", "price": 9000, "cozy": 1},
	"bingkai_2": {"name": "Lukisan Tegak", "cat": "pajangan", "zone": "wall", "price": 11000, "cozy": 1},
	"bingkai_3": {"name": "Lukisan Desa", "cat": "pajangan", "zone": "wall", "price": 11000, "cozy": 1},
	"bingkai_oval": {"name": "Foto Oval", "cat": "pajangan", "zone": "wall", "price": 14000, "cozy": 2},
	"cermin": {"name": "Cermin Gantung", "cat": "pajangan", "zone": "wall", "price": 16000, "cozy": 2, "lv": 2},
	"papan_menu": {"name": "Papan Menu", "cat": "pajangan", "zone": "wall", "price": 12000, "cozy": 1},
	"papan_kaki": {"name": "Papan Menu Berdiri", "cat": "pajangan", "zone": "floor", "price": 15000, "cozy": 1},
	"rak_buku": {"name": "Rak Buku", "cat": "pajangan", "zone": "back", "price": 35000, "cozy": 4, "lv": 2},
	"buku_jendela": {"name": "Deretan Buku", "cat": "pajangan", "zone": "sill", "price": 9000, "cozy": 1},
	"buku_warna": {"name": "Buku Warna-warni", "cat": "pajangan", "zone": "sill", "price": 9000, "cozy": 1},
	"buku_teko": {"name": "Buku & Toples", "cat": "pajangan", "zone": "sill", "price": 12000, "cozy": 2},
	"foto_jendela": {"name": "Bingkai Foto", "cat": "pajangan", "zone": "sill", "price": 7000, "cozy": 1},
	"koran": {"name": "Koran", "cat": "pajangan", "zone": "floor", "price": 3000, "cozy": 0},
	"tong_perak": {"name": "Tempat Sampah", "cat": "pajangan", "zone": "floor", "price": 8000, "cozy": 1},
	"tong_kaki": {"name": "Tempat Sampah Berkaki", "cat": "pajangan", "zone": "floor", "price": 12000, "cozy": 1},
}
const CATS := [["kursi", "Kursi"], ["meja", "Meja"], ["lampu", "Lampu"], ["tanaman", "Tanaman"], ["karpet", "Karpet"], ["pajangan", "Pajangan"]]

## gaya kursi: own = jarak punggung kursi → penumpang, y0 & dx = letak gambar di gerbong
const SEATS := {
	"merah": {"name": "Merah Klasik", "own": 35, "y0": 204, "dx": -0.6, "cut": [211, 373], "price": 40000, "cozy": 0},
	"hijau": {"name": "Hijau Daun", "own": 35, "y0": 204, "dx": -0.6, "cut": [211, 373], "price": 50000, "cozy": 1},
	"biru": {"name": "Biru Laut", "own": 35, "y0": 204, "dx": -0.6, "cut": [211, 373], "price": 50000, "cozy": 1},
	"diner": {"name": "Merah Diner", "own": 45, "y0": 204, "dx": -4, "price": 60000, "cozy": 1},
	"oranye": {"name": "Oranye Empuk", "own": 40, "y0": 204, "dx": -0.6, "cut": [211, 373], "price": 90000, "cozy": 2, "lv": 2},
	"ungu": {"name": "Ungu Beludru", "own": 51, "y0": 224, "dx": -0.6, "cut": [232, 364], "price": 160000, "cozy": 4, "lv": 4},
	"emas": {"name": "Kulit Emas", "own": 50, "y0": 220, "dx": -4, "price": 250000, "cozy": 6, "lv": 6},
}
const TABLES := {
	"kayu": {"name": "Kayu Muda", "top": "daun_kayu", "leg": "kaki_besi", "price": 25000, "cozy": 0},
	"tua": {"name": "Kayu Jati", "top": "daun_tua", "leg": "kaki_besi", "price": 35000, "cozy": 1},
	"putih": {"name": "Putih Gading", "top": "daun_putih", "leg": "kaki_elegan", "price": 60000, "cozy": 2, "lv": 2},
	"jati": {"name": "Jati Elegan", "top": "daun_tua", "leg": "kaki_elegan", "price": 80000, "cozy": 3, "lv": 3},
	"marmer": {"name": "Marmer", "top": "daun_marmer", "leg": "kaki_elegan", "price": 140000, "cozy": 4, "lv": 5},
}
## ukuran tiap jenis gerbong: back = jarak meja → punggung kursi terjauh, tw = lebar meja, foot = garis bawah kaki meja
const ROOM := {
	"eko": {"back": 103, "tw": 71, "foot": 376, "x0": 48, "x1": 1340},
	"bisnis": {"back": 124, "tw": 82, "foot": 376, "x0": 42, "x1": 1332},
	"eksekutif": {"back": 156, "tw": 101, "foot": 366, "x0": 42, "x1": 1336},
	"luxury": {"back": 187, "tw": 137, "foot": 368, "x0": 50, "x1": 1340},
	"makan": {"back": 148, "tw": 98, "foot": 376, "x0": 42, "x1": 1332},
	"sleeper": {"x0": 46, "x1": 1336},
	"restorasi": {"x0": 46, "x1": 1336},
	"kode": {"x0": 40, "x1": 1340},
}
const MAX_ITEMS := 45

const DEFAULTS := {
	"eko": {"seat": "merah", "table": "kayu", "items": [
		["karpet_anyam", 367, 412, 0], ["karpet_anyam", 1009, 412, 0],
		["lampu_dinding", 281, 176, 0], ["lampu_dinding", 487, 176, 0], ["lampu_dinding", 693, 176, 0], ["lampu_dinding", 899, 176, 0], ["lampu_dinding", 1105, 176, 0],
		["pot_sansi", 143, 250, 0], ["pot_basil", 349, 250, 0], ["pot_sansi", 554, 250, 0], ["pot_bunga", 1040, 250, 0],
		["lampu_meja", 178, 0, 0], ["lampu_meja", 384, 0, 0], ["lampu_meja", 590, 0, 0], ["lampu_meja", 1002, 0, 0], ["lampu_meja", 1208, 0, 0],
		["sansevieria", 132, 390, 0]]},
	"bisnis": {"seat": "oranye", "table": "tua", "items": [
		["karpet_panjang", 688, 412, 0],
		["lampu_dinding", 316, 176, 0], ["lampu_dinding", 563, 176, 0], ["lampu_dinding", 811, 176, 0], ["lampu_dinding", 1058, 176, 0],
		["lampu_gantung", 192, 48, 0], ["lampu_gantung", 440, 48, 0], ["lampu_gantung", 687, 48, 0], ["lampu_gantung", 934, 48, 0], ["lampu_gantung", 1181, 48, 0],
		["gantung_sirih", 1236, 124, 0],
		["lampu_meja", 192, 0, 0], ["lampu_meja", 439, 0, 0], ["lampu_meja", 687, 0, 0], ["lampu_meja", 934, 0, 0], ["lampu_meja", 1182, 0, 0],
		["rumput_pot", 126, 388, 0], ["monstera", 68, 412, 0]]},
	"eksekutif": {"seat": "ungu", "table": "tua", "items": [
		["karpet_ungu", 660, 420, 0],
		["lampu_dinding", 380, 178, 0], ["lampu_dinding", 689, 178, 0], ["lampu_dinding", 998, 178, 0],
		["pot_lili", 161, 252, 0], ["buku_jendela", 286, 252, 0], ["foto_jendela", 477, 252, 0], ["pot_sansi", 600, 252, 0], ["buku_teko", 784, 252, 0], ["pot_kembar", 908, 252, 0], ["buku_warna", 1090, 252, 0],
		["gantung_sirih", 1208, 124, 0],
		["lampu_meja", 224, 0, 0], ["lampu_meja", 534, 0, 0], ["lampu_meja", 842, 0, 0], ["lampu_meja", 1154, 0, 0],
		["bantal_ungu", 120, 0, 0], ["bantal_oranye", 328, 0, 0], ["bantal_ungu", 430, 0, 0], ["bantal_oranye", 738, 0, 0], ["bantal_ungu", 946, 0, 0], ["bantal_motif", 1258, 0, 0],
		["monstera", 68, 428, 0]]},
	"luxury": {"seat": "emas", "table": "jati", "items": [
		["karpet_maroon", 736, 420, 0],
		["lampu_emas", 489, 178, 0], ["lampu_emas", 900, 178, 0],
		["cermin", 122, 184, 0], ["bingkai_1", 445, 184, 0], ["bingkai_2", 534, 182, 0], ["bingkai_oval", 857, 182, 0], ["bingkai_3", 946, 184, 0], ["bingkai_oval", 1268, 182, 0],
		["rak_buku", 489, 371, 0], ["rak_buku", 900, 371, 0], ["vas_mawar", 900, 0, 0],
		["lampu_meja_emas", 285, 0, 0], ["lampu_meja_emas", 695, 0, 0], ["lampu_meja_emas", 1107, 0, 0],
		["tong_kaki", 1284, 424, 0], ["bunga_buku", 146, 426, 0], ["monstera", 78, 428, 0]]},
	"makan": {"seat": "diner", "table": "kayu", "items": [
		["karpet_persia", 563, 428, 0], ["karpet_hijau", 870, 428, 0],
		["lampu_dinding", 688, 176, 0], ["lampu_dinding", 995, 176, 0],
		["lampu_gantung", 526, 48, 0], ["lampu_gantung", 858, 48, 0], ["lampu_gantung", 1155, 48, 0],
		["gantung_sirih", 1270, 100, 0],
		["pot_sansi", 480, 252, 0], ["pot_lidah", 780, 252, 0], ["pot_bunga", 1209, 252, 0],
		["lampu_meja", 571, 0, 0], ["lampu_meja", 863, 0, 0], ["lampu_meja", 1158, 0, 0],
		["tong_perak", 1262, 394, 0], ["papan_kaki", 140, 400, 0], ["monstera", 66, 426, 0], ["palem_mini", 1306, 428, 0]]},
	"sleeper": {"items": [
		["karpet_biru", 246, 428, 0], ["karpet_merah", 686, 428, 0], ["karpet_krem", 1132, 428, 0],
		["lampu_dinding", 484, 178, 0], ["lampu_dinding", 897, 178, 0],
		["daun_tinggi", 484, 372, 0], ["cemara_mini", 897, 372, 0], ["tong_perak", 1278, 396, 0]]},
	"restorasi": {"items": [
		["lampu_dinding", 688, 176, 0], ["lampu_dinding", 1000, 176, 0], ["gantung_rimbun", 1121, 74, 0],
		["karet", 1088, 356, 0], ["pakis", 1250, 358, 0], ["sansevieria", 130, 390, 0]]},
	"kode": {"items": []},
}

static var rev := 0             # naik tiap kali dekorasi / susunan gerbong berubah → decor_layer.gd menggambar ulang


static func touch() -> void:
	rev += 1


static var _tex: Texture2D
static var _reg := {}


static func tex() -> Texture2D:
	if _tex == null:
		_tex = load("res://assets/decor/atlas.png")
		var f := FileAccess.open("res://assets/decor/atlas.json", FileAccess.READ)
		_reg = JSON.parse_string(f.get_as_text())
	return _tex


## Kotak item di atlas
static func reg(id: String) -> Rect2:
	tex()
	var r: Array = _reg.get(id, [0, 0, 1, 1])
	return Rect2(r[0], r[1], r[2], r[3])


static func icon(id: String) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = tex()
	var r := reg(id)
	if r.size.x > r.size.y * 6: r.size.x = r.size.y * 6       # karpet panjang: tampilkan ujungnya saja
	a.region = r
	a.filter_clip = true
	return a


## Jenis ruang untuk gerbong ke-i ("" = tidak bisa didekor: lokomotif & gerbong kargo)
static func key(i: int) -> String:
	if i < 1 or i > Train.ws.size(): return ""
	return key_w(Train.ws[i - 1])


static func key_w(w: Dictionary) -> String:
	if w.type == "penumpang":
		var t: String = w.get("tier", "eko")
		return "eko" if t == "ekoprem" else t
	if DEFAULTS.has(w.type): return w.type
	return "kode" if Train.kind_of(w) in ["seat", "special"] else ""


static func defaults(w: Dictionary) -> Dictionary:
	var d: Dictionary = DEFAULTS[key_w(w)].duplicate(true)
	if w.get("tier", "") == "ekoprem": d.seat = "hijau"
	Train._load_wart()
	for it in d.items: snap(key_w(w), d, it)
	return d


## Dekorasi gerbong w (dibuat dari susunan bawaan kalau belum ada, mis. simpanan lama)
static func of(w: Dictionary) -> Dictionary:
	if not w.has("decor"):
		w.decor = defaults(w)
	return w.decor


static func has_seats(k: String) -> bool:
	return ROOM.has(k) and ROOM[k].has("back")


## Pusat meja (x gambar gerbong)
static func table_xs(k: String) -> Array:
	var out := []
	if has_seats(k):
		for t in Train.WLAYOUT[k].tables: out.append(float(t) - float(Train.WART[k].ox))
	return out


## Kursi: [{x: tepi punggung, dir: 1 menghadap kanan / -1 menghadap kiri}]
static func seat_spots(k: String, style: String) -> Array:
	var out := []
	if not has_seats(k): return out
	var d := minf(float(ROOM[k].back), float(Train.WLAYOUT[k].off) + float(SEATS[style].own))
	for tx in table_xs(k):
		out.append({"x": tx - d, "dir": 1, "pass": tx - float(Train.WLAYOUT[k].off)})
		out.append({"x": tx + d, "dir": -1, "pass": tx + float(Train.WLAYOUT[k].off)})
	return out


## Tempat menaruh barang kecil: meja & bagian atas rak buku → [[x tengah, y, setengah lebar]]
static func surfaces(k: String, d: Dictionary) -> Array:
	var out := []
	for tx in table_xs(k): out.append([tx, 285.0, float(ROOM[k].tw) / 2.0 - 12.0])
	for it in d.items:
		if it[0] == "rak_buku": out.append([float(it[1]), float(it[2]) - 94.0, 8.0])
	return out


## Rapikan posisi item sesuai zonanya (dipanggil saat dipasang & digeser)
static func snap(k: String, d: Dictionary, it: Array) -> void:
	var z: String = ITEMS[it[0]].zone
	var sz := reg(it[0]).size
	var a: float = ROOM[k].x0
	var b: float = ROOM[k].x1
	var hw := minf(sz.x / 2.0, (b - a) / 2.0)
	it[1] = clampf(float(it[1]), a + hw, b - hw)
	match z:
		"floor": it[2] = clampf(float(it[2]), 372, 430)
		"back": it[2] = 371.0
		"rug": it[2] = clampf(float(it[2]), 406, 430)
		"wall": it[2] = clampf(float(it[2]), 128 + sz.y / 2, 250 - sz.y / 2)
		"sill": it[2] = 262.0 if k == "kode" else (250.0 if k in ["eko", "luxury"] else 252.0)
		"ceil": it[2] = clampf(float(it[2]), 46, 130)
		"table":
			var sf := surfaces(k, d)
			if sf.is_empty():
				it[2] = clampf(float(it[2]), 372, 430)
				return
			var best: Array = sf[0]
			for s in sf:
				if absf(s[0] - float(it[1])) < absf(best[0] - float(it[1])): best = s
			it[1] = clampf(float(it[1]), best[0] - best[2], best[0] + best[2])
			it[2] = best[1]
		"pillow":
			var ss := seat_spots(k, d.get("seat", "merah"))
			if ss.is_empty():
				it[2] = clampf(float(it[2]), 372, 430)
				return
			var bs: Dictionary = ss[0]
			for s in ss:
				if absf(s.pass - float(it[1])) < absf(bs.pass - float(it[1])): bs = s
			it[1] = bs.pass - bs.dir * 4.0
			it[2] = 314.0
			it[3] = 0 if bs.dir > 0 else 1


## Boleh dipasang di jenis gerbong ini?
static func allowed(k: String, id: String) -> bool:
	var z: String = ITEMS[id].zone
	return not (z in ["table", "pillow"]) or has_seats(k)


## Kotak item di gambar gerbong (piksel PNG)
static func rect(it: Array) -> Rect2:
	var sz := reg(it[0]).size
	var x := float(it[1]) - sz.x / 2.0
	match ITEMS[it[0]].zone:
		"wall": return Rect2(Vector2(x, float(it[2]) - sz.y / 2.0), sz)
		"ceil": return Rect2(Vector2(x, float(it[2])), sz)
	return Rect2(Vector2(x, float(it[2]) - sz.y), sz)


## Nilai kenyamanan dekorasi (bonus mood penumpang saat naik, 0–20). Item kembar nilainya makin kecil.
static func cozy(w: Dictionary) -> int:
	if key_w(w) == "": return 0
	var d := of(w)
	var n := {}
	var t := 0.0
	for it in d.items:
		if not ITEMS.has(it[0]): continue
		var c: int = n.get(it[0], 0)
		n[it[0]] = c + 1
		t += float(ITEMS[it[0]].cozy) * (1.0 if c == 0 else (0.4 if c == 1 else 0.1))
	if d.has("seat"): t += float(SEATS[d.seat].cozy) * 1.5 + float(TABLES[d.table].cozy)
	return clampi(int(round(t / 2.0)), 0, 20)


# ================================================================ menggambar
const ORDER := {"wall": 0, "sill": 1, "ceil": 2, "rug": 3, "back": 4, "table": 6, "pillow": 7, "floor": 8}


## Gambar semua dekorasi gerbong ke-i. part "back" = di belakang orang; "konter" = item lantai di depan konter dapur.
static func draw(c: CanvasItem, i: int, k: String, part: String) -> void:
	var d := of(Train.ws[i - 1])
	var s := Train.art_scale(i, k)
	var a: Dictionary = Train.WART[k]
	var o := Train.art_pt(i, k, float(a.ox), float(a.oy))
	var at := tex()
	var floor_items := []
	if part == "konter":
		for it in d.items:
			if ITEMS.has(it[0]) and ITEMS[it[0]].zone in ["floor", "pillow", "table"] and _over_bar(k, it): floor_items.append(it)
		floor_items.sort_custom(func(p, q): return float(p[2]) < float(q[2]))
		for it in floor_items: _put(c, at, it, o, s)
		return
	for z in ["wall", "sill", "ceil", "rug", "back"]:
		for it in d.items:
			if ITEMS.has(it[0]) and ITEMS[it[0]].zone == z: _put(c, at, it, o, s)
	if has_seats(k):
		var st: Dictionary = SEATS[d.seat]
		var r := reg("kursi_" + str(d.seat))
		var spots := seat_spots(k, d.seat)
		for n in spots.size():
			var sp: Dictionary = spots[n]
			var x: float = sp.x + st.dx if sp.dir > 0 else sp.x - st.dx - r.size.x
			c.draw_texture_rect_region(at, Rect2(o + Vector2(x, st.y0) * s, Vector2(r.size.x * s * sp.dir, r.size.y * s)), r)
			# punggung kursi yang tidak menempel ke kursi sebelahnya diberi garis tepi
			var nb := n - 1 if sp.dir > 0 else n + 1
			if st.has("cut") and (nb < 0 or nb >= spots.size() or absf(spots[nb].x - sp.x) > 2.0):
				c.draw_line(o + Vector2(sp.x, st.cut[0]) * s, o + Vector2(sp.x, st.cut[1]) * s, Color("4a2c20"), 2.4 * s, true)
		var tb: Dictionary = TABLES[d.table]
		var lr := reg(tb.leg)
		var tr := reg(tb.top)
		var foot: float = ROOM[k].foot
		var tw: float = ROOM[k].tw
		for tx in table_xs(k):
			var ly := foot - lr.size.y
			c.draw_texture_rect_region(at, Rect2(o + Vector2(tx - lr.size.x / 2, minf(ly, 290)) * s, Vector2(lr.size.x, foot - minf(ly, 290)) * s), lr)
			# ujung daun meja tidak ikut melar: kiri, tengah, kanan
			var y := o.y + 279.0 * s
			var x0: float = o.x + (tx - tw / 2) * s
			var h := tr.size.y * s
			c.draw_texture_rect_region(at, Rect2(x0, y, 12 * s, h), Rect2(tr.position, Vector2(12, tr.size.y)))
			c.draw_texture_rect_region(at, Rect2(x0 + 12 * s, y, (tw - 24) * s, h), Rect2(tr.position + Vector2(12, 0), Vector2(minf(tw - 24, tr.size.x - 24), tr.size.y)))
			c.draw_texture_rect_region(at, Rect2(x0 + (tw - 12) * s, y, 12 * s, h), Rect2(tr.position + Vector2(tr.size.x - 12, 0), Vector2(12, tr.size.y)))
	for it in d.items:
		if not ITEMS.has(it[0]): continue
		var zz: String = ITEMS[it[0]].zone
		if zz in ["table", "pillow"]: _put(c, at, it, o, s)
		elif zz == "floor" and not _over_bar(k, it): floor_items.append(it)
	floor_items.sort_custom(func(p, q): return float(p[2]) < float(q[2]))
	for it in floor_items: _put(c, at, it, o, s)


## Item di depan konter dapur (px gambar)?
static func _over_bar(k: String, it: Array) -> bool:
	var x := float(it[1])
	if k == "makan": return x < 410.0
	if k == "restorasi": return x < 785.0 or (x > 835.0 and x < 1115.0)
	return false


static func _put(c: CanvasItem, at: Texture2D, it: Array, o: Vector2, s: float) -> void:
	var r := rect(it)
	var inf: Dictionary = ITEMS[it[0]]
	if inf.has("glow"):
		var gy: float = float(it[2]) + float(inf.glow)
		c.draw_texture_rect_region(at, Rect2(o + Vector2(float(it[1]) - 58, gy - 58) * s, Vector2(116, 116) * s), reg("cahaya"), Color(1, 1, 1, 0.55))
	var w := r.size.x * s
	if int(it[3]) == 1: w = -w
	c.draw_texture_rect_region(at, Rect2(o + r.position * s, Vector2(w, r.size.y * s)), reg(it[0]))
