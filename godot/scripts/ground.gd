extends Node2D
## mode "rail": kerikil & rel yang bergeser saat kereta melaju.
## mode "plat": peron stasiun (muncul dari kiri saat tiba, pergi ke kanan saat berangkat).

const RAIL := preload("res://assets/bg/rel.png")
var g
var mode := "rail"


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if g == null:
		return
	var l: float = g.view_l - 100
	var r: float = g.view_r + 100
	if mode == "rail":
		# strip rel ilustrasi (assets/bg/rel.png), diulang bergantian dengan cerminannya, bergeser saat melaju
		texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
		var sc := 2.0
		var y0 := D.RAIL_Y - 4.0 - (543.0 - 488.0) * sc     # baris rel depan di gambar = D.RAIL_Y - 4
		var hh := 152.0 * sc
		var src_l := fposmod((l - float(g.vtravel)) / sc, 1493.0 * 2.0)
		draw_texture_rect_region(RAIL, Rect2(l, y0, r - l, hh), Rect2(src_l, 0, (r - l) / sc, 152))
		draw_rect(Rect2(l, y0 + hh - 2, r - l, 3000), Color("8f9e5a"))
		return
	# --- peron
	var po: float = g.plat_off
	if absf(po) > 30000:
		return
	var L: float = -300 + po
	var R: float = Train_len() + 300 + po
	if mode == "back":
		_draw_back(L, R, l, r)
		return
	_draw_near(L, R, l, r)


# ================================================================ peron ilustrasi (assets/station)
const ST_DIR := "res://assets/station/"
static var ST := {}
static var _st_tex := {}
const C_TILE := Color("e9dcc2")
const C_TILE_LN := Color("cbb798")
const C_YEL := Color("f1c74e")
const C_YEL_D := Color("d6a531")
const C_EDGE := Color("dccaa8")
const C_FACE := Color("cbb690")
const C_LN := Color("7a5a40")
const NEAR_TOP := 920.0
const NEAR_BASE := 1188.0       # kaki properti di depan penumpang
const BACK_BASE := 764.0        # dasar lantai peron seberang (di balik kereta)
const NEAR_SC := 0.8
# pola properti peron depan, diulang tiap 1400: [aset, geser x, skala tambahan]
const NEAR_SETS := [
	[["papan_nama", 0, 1.0], ["bangku", 330, 1.0], ["pot_kotak", 560, 1.0], ["tong_sampah", 690, 1.0], ["lampu", 820, 1.0]],
	[["mesin_minum", 0, 1.0], ["tong_sampah", 130, 1.0], ["bangku", 360, 1.0], ["pot_pohon", 560, 1.0], ["jam", 760, 1.0]],
	[["kios", 40, 1.0], ["troli", 300, 1.0], ["pot_kotak", 520, 1.0], ["bangku", 760, 1.0], ["lampu", 980, 1.0]],
]
# bangunan di peron seberang, diulang tiap 2600: [aset, x tengah, skala]
const BACK_SET := [["halte", 450, 1.04], ["loket", 1650, 1.2]]


static func st_meta() -> Dictionary:
	if ST.is_empty():
		var f := FileAccess.open(ST_DIR + "stations.json", FileAccess.READ)
		if f: ST = JSON.parse_string(f.get_as_text())
		if ST.is_empty(): ST = {"_": {}}
	return ST


static func st_tex(n: String) -> Texture2D:
	if not _st_tex.has(n):
		_st_tex[n] = load(ST_DIR + n + ".png")
	return _st_tex[n]


## Gambar aset berdiri di titik (x tengah, y kaki); kembalikan skala akhir.
func _prop(n: String, x: float, base: float, sc: float, l: float, r: float) -> void:
	var m: Dictionary = st_meta().get(n, {})
	if m.is_empty():
		return
	var w: float = float(m.w) * sc
	var h: float = float(m.h) * sc
	if x + w / 2 < l or x - w / 2 > r:
		return
	var p := Vector2(x - w / 2, base - h)
	draw_texture_rect(st_tex(n), Rect2(p, Vector2(w, h)), false)
	if m.has("label"):
		_label(m.label, p, sc, w)


func _label(lb: Array, p: Vector2, sc: float, w: float) -> void:
	# lb = [x, y tengah, tinggi huruf, baris, miring (derajat), lebar maks] (px gambar, lihat tools/crop_station.py)
	var f: Font = g.font_b
	var nm: String = g.station_name().trim_prefix("Stasiun ").trim_prefix("stasiun ")
	var c := p + Vector2(float(lb[0]), float(lb[1])) * sc
	var fs := int(float(lb[2]) * sc * 1.1)
	var ang := deg_to_rad(float(lb[4])) if lb.size() > 4 else 0.0
	var maxw: float = (float(lb[5]) if lb.size() > 5 else w * 0.6 / sc) * sc
	var col := Color("5a3a24")
	var lines: Array = ["STASIUN", nm.to_upper()] if int(lb[3]) == 2 else ["STASIUN " + nm.to_upper()]
	draw_set_transform(c, ang, Vector2.ONE)
	var n := lines.size()
	for k in n:
		var size := fs
		while size > 8 and f.get_string_size(lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > maxw:
			size -= 1
		var tw := f.get_string_size(lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var y := (k - (n - 1) / 2.0) * fs * 1.15 + size * 0.36
		draw_string(f, Vector2(-tw / 2, y), lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	draw_set_transform(Vector2.ZERO)


func _draw_near(L: float, R: float, l: float, r: float) -> void:
	var a := maxf(L, l - 50)
	var b := minf(R, r + 50)
	if b <= a:
		return
	var top := NEAR_TOP
	# jalur kuning pemandu (sisi rel), lantai ubin, tepi & dinding depan
	draw_rect(Rect2(a, top, b - a, 34), C_YEL)
	draw_rect(Rect2(a, top, b - a, 4), C_YEL_D)
	var x := floorf(a / 18.0) * 18.0
	while x < b:
		for k in 3:
			draw_circle(Vector2(x + 9, top + 9 + k * 9), 2.4, C_YEL_D)
		x += 18
	draw_rect(Rect2(a, top + 34, b - a, NEAR_BASE + 22 - top - 34), C_TILE)
	var ty := top + 34.0
	while ty < NEAR_BASE + 22:
		draw_line(Vector2(a, ty), Vector2(b, ty), C_TILE_LN, 2)
		ty += 64
	x = floorf(a / 130.0) * 130.0
	while x < b:
		var sk := 0
		ty = top + 34.0
		while ty < NEAR_BASE + 22:
			var ox := 65.0 if sk % 2 == 1 else 0.0
			draw_line(Vector2(x + ox, ty), Vector2(x + ox, minf(ty + 64, NEAR_BASE + 22)), C_TILE_LN, 2)
			ty += 64
			sk += 1
		x += 130
	var ey := NEAR_BASE + 22
	draw_rect(Rect2(a, ey, b - a, 18), C_EDGE)
	draw_line(Vector2(a, ey), Vector2(b, ey), C_LN, 3)
	draw_rect(Rect2(a, ey + 18, b - a, 70), C_FACE)
	draw_line(Vector2(a, ey + 18), Vector2(b, ey + 18), C_LN, 3)
	draw_line(Vector2(a, ey + 88), Vector2(b, ey + 88), C_LN, 3)
	draw_rect(Rect2(a, ey + 90, b - a, 3000), Color("8f9e5a"))
	# properti
	var k0 := int(floorf((l - L - 1400) / 1400.0))
	for k in range(maxi(k0, 0), int((R - L) / 1400.0) + 1):
		var sx := L + 300 + k * 1400
		if sx > r + 400:
			break
		for it in NEAR_SETS[k % NEAR_SETS.size()]:
			if sx + float(it[1]) < R - 100:
				_prop(it[0], sx + float(it[1]), NEAR_BASE, NEAR_SC * float(it[2]), l - 300, r + 300)


func _draw_back(L: float, R: float, l: float, r: float) -> void:
	var a := maxf(L - 200, l - 50)
	var b := minf(R + 200, r + 50)
	if b <= a:
		return
	# lantai peron seberang
	var top := BACK_BASE - 62
	draw_rect(Rect2(a, top, b - a, 40), C_TILE)
	draw_rect(Rect2(a, top + 30, b - a, 10), C_YEL)
	draw_rect(Rect2(a, top + 40, b - a, 22), C_FACE)
	draw_line(Vector2(a, top), Vector2(b, top), C_LN, 2)
	draw_line(Vector2(a, top + 40), Vector2(b, top + 40), C_LN, 2)
	for k in range(0, int((R - L) / 2600.0) + 1):
		var sx := L + k * 2600
		if sx > r + 1200:
			break
		for it in BACK_SET:
			var cx := sx + float(it[1])
			if cx < R + 200:
				_prop(it[0], cx, BACK_BASE, float(it[2]), l - 600, r + 600)


func Train_len() -> float:
	return Train.train_len(g.S.wagons.size())
