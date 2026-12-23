class_name Train
extends Node2D
## Kereta tampak samping-3/4 (potongan/cutaway) seperti ilustrasi acuan: lokomotif di kiri,
## gerbong berjejer ke kanan. Gerbong penumpang: dinding krem, jendela bertirai, rak koper,
## bangku booth berhadapan dengan meja, lorong lantai kayu lebar di depan.
## Tiga lapis memakai skrip yang sama: "back" (dinding, bangku, meja), "mid" (barang di depan
## penumpang duduk), "front" (bingkai badan, kolong, roda, sorotan saat menyeret penumpang).

static var ws: Array = []                 # = game.S.wagons (diisi game.gd)
const MASINIS := Vector2(300, 640)        # pinggul masinis di kabin (gambar kode)

# ---------------------------------------------------------------- gerbong ilustrasi (assets/wagons)
static var WART := {}
static var _wtex := {}
## Tata letak tiap ilustrasi dalam piksel gambar sumber:
## tables = x meja (penumpang duduk di kiri & kanannya), off = jarak kursi dari meja,
## sit = y kaki penumpang duduk, bunks = [x, y kasur bawah, y kasur atas], post = tempat jaga kru.
const WLAYOUT := {
	"eko": {"tables": [200, 406, 612, 819, 1025, 1231], "off": 68, "sit": 498, "rack": [125, [100, 264], [299, 430], [505, 676], [711, 881], [917, 1088], [1123, 1225]], "plants": [207, 416, 620, 789, 1029, 1236]},
	"bisnis": {"tables": [220, 467, 715, 962, 1210], "off": 84, "sit": 498, "rack": [125, [92, 296], [337, 543], [584, 791], [831, 1039], [1079, 1282]]},
	"eksekutif": {"tables": [250, 560, 868, 1180], "off": 104, "sit": 498, "rack": [125, [97, 355], [405, 664], [715, 975], [1025, 1282]], "plants": [181, 286, 484, 915, 1082, 1212]},
	"luxury": {"tables": [305, 715, 1127], "off": 136, "sit": 500, "rack": [116, [50, 1288]], "plants": [61, 650, 1054]},
	"makan": {"tables": [600, 892, 1187], "off": 102, "sit": 498, "post": 262, "rack": [100, [1040, 1274]], "plants": [460, 601, 1081, 1217]},
	"restorasi": {"post_koki": 520, "post": 1040, "plants": [203, 343, 600, 902, 1204]},
	"sleeper": {"bunks": [[300, 457, 318], [712, 457, 318], [1122, 457, 318]]},
	"lokomotif": {"masinis": [500, 774], "seat": [492, 513]},
}


## Posisi alas barang di meja terdekat dengan kursi penumpang (dunia); Vector2.INF kalau tidak ada.
static func table_spot(i: int, seat_x: float) -> Vector2:
	var k := art_key(i)
	if not Decor.has_seats(k):
		return Vector2.INF
	var a: Dictionary = WART[k]
	var best := Vector2.INF
	var bd := 1e9
	for tx in Decor.table_xs(k):
		var p := art_pt(i, k, float(tx) + float(a.ox), 285.0 + float(a.oy))
		var dd := absf(p.x - seat_x)
		if dd < bd:
			bd = dd
			best = Vector2(p.x + signf(seat_x - p.x) * float(Decor.ROOM[k].tw) * art_scale(i, k) * 0.27, p.y)
	return best if bd < 400.0 else Vector2.INF


static func _load_wart() -> void:
	if not WART.is_empty():
		return
	var f := FileAccess.open("res://assets/wagons/wagons.json", FileAccess.READ)
	WART = JSON.parse_string(f.get_as_text()) if f else {}
	if WART == null or WART.is_empty(): WART = {"_": {}}
	# gerbong yang digambar kode (Panoramic, Wisata) memakai ukuran yang sama supaya bisa didekor
	WART["kode"] = {"ox": 25, "oy": 122, "bx0": 30, "bx1": 1401, "top": 137, "w": 1381, "h": 520}


## Kunci ilustrasi untuk gerbong ke-i ("" = digambar dengan kode)
static func art_key(i: int) -> String:
	_load_wart()
	var k := ""
	if i == 0:
		k = "lokomotif"
	elif i - 1 < ws.size():
		var w: Dictionary = ws[i - 1]
		match w.type:
			"penumpang":
				var t: String = w.get("tier", "eko")
				k = "eko" if t == "ekoprem" else t
			"sleeper", "makan", "restorasi": k = w.type
	return k if WART.has(k) else ""


static func art_scale(i: int, k: String) -> float:
	var a: Dictionary = WART[k]
	return car_w(i) / float(a.bx1 - a.bx0)


## Titik gambar sumber → koordinat dunia
static func art_pt(i: int, k: String, ax: float, ay: float) -> Vector2:
	var a: Dictionary = WART[k]
	var s := art_scale(i, k)
	return Vector2(car_x(i) + (ax - float(a.bx0)) * s, D.CAR_TOP + (ay - float(a.top)) * s)


static func art_tex(k: String) -> Texture2D:
	if not _wtex.has(k):
		_wtex[k] = load("res://assets/wagons/%s.png" % k)
	return _wtex[k]


## Rak bagasi gerbong ke-i: {y: tepi atas papan rak (dunia), x0, x1, h: tinggi ruang rak}; {} kalau tidak ada
static func rack(i: int) -> Dictionary:
	## papan rak (papan di atas jendela): {y, segs: [[x0,x1],...] dunia, h}
	var k := art_key(i)
	if k == "" or not WLAYOUT.has(k) or not WLAYOUT[k].has("rack"):
		return {}
	var r: Array = WLAYOUT[k].rack
	var a0: Dictionary = WART[k]
	var segs := []
	var y := 0.0
	for j in range(1, r.size()):
		var p0 := art_pt(i, k, float(r[j][0]) + float(a0.ox), float(r[0]) + float(a0.oy))
		var p1 := art_pt(i, k, float(r[j][1]) + float(a0.ox), float(r[0]) + float(a0.oy))
		segs.append([p0.x, p1.x])
		y = p0.y
	var top := art_pt(i, k, 0, float(r[0]) - 44 + float(a0.oy))
	y += 3.0
	return {"y": y, "segs": segs, "h": y - top.y, "x0": segs[0][0], "x1": segs[-1][1]}


## Titik terdekat di papan rak untuk x (dunia), dengan lebar barang w
static func rack_x(rk: Dictionary, x: float, w: float) -> float:
	var best := x
	var bd := 1e9
	for sg in rk.segs:
		var lo: float = sg[0] + w / 2
		var hi: float = sg[1] - w / 2
		if hi < lo: continue
		var cx := clampf(x, lo, hi)
		if absf(cx - x) < bd:
			bd = absf(cx - x)
			best = cx
	return best


## Tanaman di gerbong ke-i (x dunia)
static func plants(i: int) -> Array:
	var k := art_key(i)
	var out := []
	if i == 0 and k == "lokomotif":
		for px in [608, 678]:
			out.append(art_pt(0, k, px + float(WART[k].ox), 0).x)
		return out
	# hanya tanaman pot di lantai (bukan yang di ambang jendela), sesuai dekorasi gerbongnya
	var dk := Decor.key(i)
	if dk == "":
		return out
	_load_wart()
	for it in Decor.of(ws[i - 1]).items:
		if Decor.ITEMS.has(it[0]) and Decor.ITEMS[it[0]].cat == "tanaman" and Decor.ITEMS[it[0]].zone == "floor":
			out.append(art_pt(i, dk, float(it[1]) + float(WART[dk].ox), 0).x)
	return out


## Kucing di kabin belakang lokomotif (dunia) atau Vector2.INF
static func cat_pos() -> Vector2:
	if art_key(0) != "lokomotif":
		return Vector2.INF
	return art_pt(0, "lokomotif", 790 + float(WART.lokomotif.ox), 600 + float(WART.lokomotif.oy))


## Batas kiri ruang kabin belakang lokomotif yang bisa dimasuki pemain
static func loco_cabin_x() -> float:
	if art_key(0) != "lokomotif":
		return car_x(1) + 30
	return art_pt(0, "lokomotif", 600 + float(WART.lokomotif.ox), 0).x


## Konter tiap gerbong dapur (px gambar): lantai di baliknya & rentang x tiap konter.
const COUNTERS := {
	"makan": {"y": 333.0, "xs": [[110, 375]]},
	"restorasi": {"y": 338.0, "xs": [[86, 760], [858, 1062]], "koki": 636, "barista": 932},
}


## Lantai di balik konter (dunia), tempat barista & chef berdiri.
static func counter_floor_y(i: int) -> float:
	var ak := art_key(i)
	return art_pt(i, ak, 0, float(COUNTERS[ak].y) + float(WART[ak].oy)).y


## Titik kerja chef (kompor) / barista (mesin kopi) di Gerbong Restorasi
static func kitchen_x(i: int, role: String) -> float:
	if art_key(i) != "restorasi": return post_x(i, "restorasi")
	return art_pt(i, "restorasi", float(COUNTERS.restorasi[role]) + float(WART.restorasi.ox), 0).x


## Apakah x (dunia) ada di balik salah satu konter gerbong ke-i?
static func behind_counter(i: int, x: float) -> bool:
	var ak := art_key(i)
	if not COUNTERS.has(ak): return false
	for r in COUNTERS[ak].xs:
		if x > art_pt(i, ak, float(r[0]) + float(WART[ak].ox), 0).x and x < art_pt(i, ak, float(r[1]) + float(WART[ak].ox), 0).x: return true
	return false


## Rentang x konter bar (dunia)
static func counter_x(i: int) -> Vector2:
	var a: Dictionary = WART.makan
	return Vector2(art_pt(i, "makan", 110 + float(a.ox), 0).x, art_pt(i, "makan", 375 + float(a.ox), 0).x)


static func masinis_pos() -> Vector2:
	if art_key(0) != "":
		# masinis duduk di kursi masinis baru (assets/wagons/kursi_masinis.png, sudah menyatu di gambar lokomotif):
		# titik jangkar sprite = pinggul di bantalan kursi + jarak pinggul→jangkar
		var m: Array = WLAYOUT.lokomotif.seat
		return art_pt(0, "lokomotif", m[0], m[1]) + Vector2(18, 146)
	return Vector2(MASINIS.x + 10, D.FLOOR_Y + 14)

var g                      # game.gd
var layer := "back"
var hl := {}               # sorotan seret: index gerbong -> true (hijau) / false (merah)
var focus := -1            # gerbong yang sedang dibuka panelnya


# ================================================================ geometri (dipakai game.gd juga)
static func car_w(i: int) -> float:
	if i == 0:
		return D.LOCO_W
	if i - 1 < ws.size() and D.WAGONS[ws[i - 1].type].kind == "cargo":
		return D.CARGO_W
	return D.CAR_W


static func car_x(i: int) -> float:
	if i == 0:
		return 0.0
	var x := D.LOCO_W + D.GAP
	for k in range(1, i):
		x += car_w(k) + D.GAP
	return x


static func train_len(n_wagons: int) -> float:
	return car_x(n_wagons + 1) - D.GAP


static func kind_of(w: Dictionary) -> String:
	return D.WAGONS[w.type].kind


## Lebar satu "bay" booth (bangku-meja-bangku) di gerbong penumpang.
static func _bays(w: Dictionary) -> int:
	var n: int = D.tier_info(w).seats
	return n / 2


## Daftar kursi: {pos (pinggul / kasur), fx (x lantai), lie, dir, pref}
static func seats(i: int, w: Dictionary) -> Array:
	var out := []
	var x0 := car_x(i)
	var k := kind_of(w)
	var ak := art_key(i)
	if ak != "" and WLAYOUT.has(ak):
		var L: Dictionary = WLAYOUT[ak]
		if L.has("bunks"):
			for bk in L.bunks:
				var lo := art_pt(i, ak, bk[0], bk[1])
				var up := art_pt(i, ak, bk[0], bk[2])
				out.append({"pos": lo, "fx": lo.x, "lie": true, "dir": 1, "pref": true})
				out.append({"pos": up, "fx": up.x, "lie": true, "dir": 1, "pref": false})
			return out
		if L.has("tables"):
			var n := 0
			for tx in L.tables:
				for sd in [-1, 1]:
					var p := art_pt(i, ak, float(tx) + sd * float(L.off), float(L.sit))
					out.append({"pos": p, "fx": p.x - sd * 30, "lie": false, "dir": -sd, "pref": true, "art": true})
					n += 1
			return out
	var inner := car_w(i) - 2 * D.DOOR
	if w.type == "sleeper":
		var bw := inner / 3.0
		for b in 3:
			var cx := x0 + D.DOOR + bw * (b + 0.5)
			out.append({"pos": Vector2(cx, 656), "fx": cx, "lie": true, "dir": 1, "pref": true})
			out.append({"pos": Vector2(cx, 512), "fx": cx, "lie": true, "dir": 1, "pref": false})
		return out
	if k == "seat" or k == "special":
		var bays := _bays(w)
		var bw2 := inner / float(bays)
		for b in bays:
			var bx := x0 + D.DOOR + bw2 * b
			var a := bx + bw2 * 0.24
			var c := bx + bw2 * 0.76
			out.append({"pos": Vector2(a, D.SEAT_Y), "fx": a + 30, "lie": false, "dir": 1, "pref": b % 2 == 0 or bays <= 4})
			out.append({"pos": Vector2(c, D.SEAT_Y), "fx": c - 30, "lie": false, "dir": -1, "pref": b % 2 == 1 or bays <= 4})
	elif k == "makan":
		var bw3 := (car_w(i) - D.DOOR * 2 - 380) / 3.0
		for t in 3:
			var bx2 := x0 + D.DOOR + 380 + bw3 * t
			out.append({"pos": Vector2(bx2 + bw3 * 0.24, D.SEAT_Y), "fx": bx2 + bw3 * 0.24 + 30, "lie": false, "dir": 1, "pref": true})
			out.append({"pos": Vector2(bx2 + bw3 * 0.76, D.SEAT_Y), "fx": bx2 + bw3 * 0.76 - 30, "lie": false, "dir": -1, "pref": true})
	return out


static func post_x(i: int, kind: String) -> float:
	var x0 := car_x(i)
	var ak := art_key(i)
	if ak != "" and WLAYOUT.has(ak) and WLAYOUT[ak].has("post"):
		return art_pt(i, ak, WLAYOUT[ak].post, 0).x
	if kind == "makan":
		return x0 + D.DOOR + 200
	if kind == "restorasi":
		return x0 + 500
	if kind == "loco":
		return 300.0
	return x0 + car_w(i) * 0.5


# ================================================================ menggambar
func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if g == null:
		return
	var wl: Array = g.S.wagons
	var cam_l: float = g.view_l - 200
	var cam_r: float = g.view_r + 200
	for i in wl.size() + 1:
		var x0 := car_x(i)
		if x0 > cam_r or x0 + car_w(i) < cam_l:
			continue
		var ak := art_key(i)
		if ak != "":
			_art_car(i, ak)
			continue
		if i == 0:
			match layer:
				"back": _loco_back()
				"front": _loco_front()
			continue
		var w: Dictionary = wl[i - 1]
		match layer:
			"back": _car_back(i, w)
			"mid": _car_mid(i, w)
			"front": _car_front(i, w)


func _art_car(i: int, ak: String) -> void:
	var a: Dictionary = WART[ak]
	var s := art_scale(i, ak)
	match layer:
		"back":
			# karet sambungan di belakang badan gerbong
			if i > 0:
				_rr(Rect2(car_x(i) - D.GAP - 6, 430, D.GAP + 12, 300), Color("3f4248"), 6)
			var o := art_pt(i, ak, a.ox, a.oy)
			draw_texture_rect(art_tex(ak), Rect2(o, Vector2(a.w, a.h) * s), false)
			for d in g.damage_of(i):
				if not d.get("lamp", false): _damage_mark(d.x, i)
		"mid":
			# konter dapur & meja kopi di depan barista / chef
			if COUNTERS.has(ak):
				var o2 := art_pt(i, ak, a.ox, a.oy)
				draw_texture_rect(art_tex(ak + "_konter"), Rect2(o2, Vector2(a.w, a.h) * s), false)
		"front":
			# batang sambungan antar gerbong
			if i > 0:
				_rr(Rect2(car_x(i) - D.GAP - 10, D.RAIL_Y - 64, D.GAP + 20, 14), Color("4a4d54"), 5, D.C_LINE, 3)
			var rot: float = -g.vtravel / (float(a.r) * s)    # kereta melaju ke kiri → roda berputar berlawanan jarum jam
			for wh in a.wheels:
				_art_wheel(art_pt(i, ak, wh[0], wh[1]), float(a.r) * s, rot)
			if i > 0:
				var w: Dictionary = ws[i - 1]
				if w.get("tier", "") == "ekoprem":
					var lp := art_pt(i, ak, 54, 583)
					_rr(Rect2(lp, Vector2(250, 30)), Color("6e4630"), 8)
					draw_string(g.font_b, lp + Vector2(12, 24), "Gerbong Ekonomi Premium", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("f6ead6"))
				var W := car_w(i)
				var x0 := car_x(i)
				if hl.has(i):
					var ok: bool = hl[i]
					_rr(Rect2(x0 + 14, D.CAR_TOP + 14, W - 28, D.CAR_BOT - D.CAR_TOP - 28), Color(0.45, 0.85, 0.4, 0.25) if ok else Color(0.95, 0.35, 0.3, 0.25), 50, Color("5fa36a") if ok else D.C_RED, 8)
				if focus == i:
					_rr(Rect2(x0 + 6, D.CAR_TOP + 6, W - 12, D.CAR_BOT - D.CAR_TOP - 12), Color(0, 0, 0, 0), 60, D.C_YELLOW, 8)


## Roda bergaya ilustrasi (pelek gelap, jari-jari, as roda) yang berputar sesuai jarak tempuh.
func _art_wheel(c: Vector2, r: float, rot: float) -> void:
	var ln := Color("3a3634")
	draw_circle(c, r, Color("55524f"))
	draw_arc(c, r, 0, TAU, 40, ln, 3.0, true)
	draw_arc(c, r * 0.86, 0, TAU, 40, Color("8d8983"), r * 0.12, true)
	draw_circle(c, r * 0.76, Color("6c6864"))
	draw_arc(c, r * 0.76, 0, TAU, 36, ln, 2.0, true)
	for k in 6:
		var ang := rot + k * TAU / 6.0
		var d := Vector2.from_angle(ang)
		draw_line(c + d * r * 0.26, c + d * r * 0.72, Color("9d9891"), r * 0.13)
		draw_line(c + d * r * 0.26, c + d * r * 0.72, Color(0.23, 0.21, 0.2, 0.5), 1.2)
	draw_circle(c, r * 0.3, Color("a8a39c"))
	draw_arc(c, r * 0.3, 0, TAU, 24, ln, 2.0, true)
	draw_circle(c, r * 0.12, Color("6c6864"))
	# kilau statis di pelek atas
	draw_arc(c, r * 0.9, -2.4, -1.2, 12, Color(1, 1, 1, 0.25), 2.0, true)


func _rr(r: Rect2, c: Color, rad := 18.0, outline := Color(0, 0, 0, 0), ow := 4.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(rad))
	if outline.a > 0:
		sb.border_color = outline
		sb.set_border_width_all(int(ow))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _rr4(r: Rect2, c: Color, tl: int, tr: int, br: int, bl: int, outline := Color(0, 0, 0, 0), ow := 4) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.corner_radius_top_left = tl
	sb.corner_radius_top_right = tr
	sb.corner_radius_bottom_right = br
	sb.corner_radius_bottom_left = bl
	if outline.a > 0:
		sb.border_color = outline
		sb.set_border_width_all(ow)
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _seed(i: int, k: int) -> float:
	return fposmod(sin(float(i * 97 + k * 13) * 12.9898) * 43758.5453, 1.0)


const SILVER := Color("dfe3e8")
const SILVER_D := Color("b9c0c8")
const WALL := Color("f5e8cf")
const WOOD := Color("b9835a")
const WOOD_D := Color("8f5f3c")
const FLOOR := Color("d4a06a")
const CURTAIN := Color("b97f5a")


# ---------------------------------------------------------------- lokomotif
func _loco_body() -> PackedVector2Array:
	var W := D.LOCO_W
	var p := PackedVector2Array()
	p.append(Vector2(W, D.CAR_TOP))
	p.append(Vector2(W, D.CAR_BOT))
	p.append(Vector2(70, D.CAR_BOT))
	p.append(Vector2(30, D.CAR_BOT - 40))
	for t in range(0, 13):
		var a := float(t) / 12.0
		p.append(Vector2(lerpf(18, 250, a * a), lerpf(D.CAR_BOT - 120, D.CAR_TOP + 4, a)))
	return p


func _loco_back() -> void:
	var W := D.LOCO_W
	var cutter := PackedVector2Array([Vector2(-60, 300), Vector2(120, 300), Vector2(150, 372), Vector2(330, 360), Vector2(330, 520), Vector2(180, 560), Vector2(66, 560), Vector2(-60, 560)])
	for poly in Geometry2D.clip_polygons(_loco_body(), cutter):
		if not Geometry2D.is_polygon_clockwise(poly) or true:
			draw_colored_polygon(poly, SILVER)
	# interior kabin
	var cab := PackedVector2Array([Vector2(330, 360), Vector2(W - 20, 340), Vector2(W - 20, D.FLOOR_Y + 20), Vector2(70, D.FLOOR_Y + 20), Vector2(60, 600), Vector2(66, 560), Vector2(180, 560), Vector2(330, 520)])
	draw_colored_polygon(cab, Color("e8e2d6"))
	draw_rect(Rect2(60, D.WALL_BOT, W - 80, D.FLOOR_Y + 20 - D.WALL_BOT), Color("9aa0a8"))
	for n in 6:
		draw_line(Vector2(60, D.WALL_BOT + 12 + n * 14), Vector2(W - 20, D.WALL_BOT + 12 + n * 14), Color("8a9098"), 2)
	# kaca depan besar (bening → langit terlihat)
	var wind := PackedVector2Array([Vector2(66, 560), Vector2(150, 372), Vector2(330, 360), Vector2(330, 520), Vector2(180, 560)])
	draw_colored_polygon(wind, Color(0.82, 0.93, 1.0, 0.16))
	var wl := wind
	wl.append(wind[0])
	draw_polyline(wl, D.C_LINE, 5, true)
	_rr(Rect2(250, 340, 60, 26), Color("4a4f58"), 6, D.C_LINE, 3)
	# panel kendali + layar
	draw_colored_polygon(PackedVector2Array([Vector2(70, 600), Vector2(190, 570), Vector2(230, 590), Vector2(230, 700), Vector2(70, 700)]), Color("3d4652"))
	draw_polyline(PackedVector2Array([Vector2(70, 600), Vector2(190, 570), Vector2(230, 590), Vector2(230, 700), Vector2(70, 700), Vector2(70, 600)]), D.C_LINE, 3, true)
	_rr(Rect2(100, 590, 46, 30), Color("7fc3a6"), 5, D.C_LINE, 2)
	_rr(Rect2(152, 584, 40, 28), Color("7fb6d9"), 5, D.C_LINE, 2)
	for k in 6:
		draw_circle(Vector2(100 + (k % 3) * 22, 640 + (k / 3) * 20), 6, [Color("9fd08a"), Color("f6d36b"), Color("e0614a")][k % 3])
	# tuas
	draw_line(Vector2(180, 640), Vector2(196, 612), Color("2a2a30"), 5)
	draw_circle(Vector2(196, 612), 6, D.C_RED)
	# kursi masinis sudah ada di sprite ilustrasi masinis (pose duduk)
	# sekat belakang kabin: pintu, foto, tanaman
	_rr(Rect2(W - 140, 400, 96, 270), Color("c9a074"), 8, D.C_LINE, 4)
	_rr(Rect2(W - 122, 422, 60, 90), Color(0.82, 0.93, 1, 0.5), 6, D.C_LINE, 3)
	draw_circle(Vector2(W - 60, 560), 5, Color("e7c25a"))
	_rr(Rect2(400, 430, 60, 46), Color("f6e6c4"), 4, WOOD_D, 4)
	_plant(Vector2(W - 170, D.FLOOR_Y + 6), 1.0)
	_plant(Vector2(W - 210, D.FLOOR_Y + 10), 0.7)


func _loco_front() -> void:
	var W := D.LOCO_W
	var pts := _loco_body()
	pts.append(pts[0])
	# hidung merah bawah
	draw_colored_polygon(PackedVector2Array([Vector2(20, D.CAR_BOT - 120), Vector2(40, D.CAR_BOT - 60), Vector2(70, D.CAR_BOT), Vector2(30, D.CAR_BOT - 40), Vector2(18, D.CAR_BOT - 100)]), Color("d0574a"))
	draw_colored_polygon(PackedVector2Array([Vector2(30, D.CAR_BOT - 40), Vector2(70, D.CAR_BOT), Vector2(W, D.CAR_BOT), Vector2(W, D.CAR_BOT + 20), Vector2(60, D.CAR_BOT + 20), Vector2(20, D.CAR_BOT - 10)]), Color("d0574a"))
	draw_polyline(pts, D.C_LINE, 7, true)
	draw_line(Vector2(60, D.FLOOR_Y + 22), Vector2(W, D.FLOOR_Y + 22), D.C_LINE, 4)
	draw_circle(Vector2(36, D.CAR_BOT - 70), 14, Color("fff4b0"))
	draw_arc(Vector2(36, D.CAR_BOT - 70), 14, 0, TAU, 24, D.C_LINE, 4, true)
	_rr(Rect2(150, D.CAR_TOP - 20, 110, 24), SILVER_D, 10, D.C_LINE, 4)
	_rr(Rect2(330, D.CAR_TOP - 16, 70, 18), SILVER_D, 8, D.C_LINE, 3)
	_under(0.0, W)
	_wheels(0.0, W)


func _plant(p: Vector2, s: float) -> void:
	for k in 5:
		var a := -PI / 2 + (k - 2) * 0.45
		var tip := p + Vector2(0, -34 * s) + Vector2.from_angle(a) * 34 * s
		draw_colored_polygon(PackedVector2Array([p + Vector2(-4 * s, -30 * s), tip, p + Vector2(4 * s, -30 * s)]), Color("6a9a5a"))
	_rr(Rect2(p.x - 16 * s, p.y - 32 * s, 32 * s, 32 * s), Color("c9764a"), 6, D.C_LINE, 3)


# ---------------------------------------------------------------- gerbong penumpang & layanan
func _livery(w: Dictionary) -> Color:
	var k := kind_of(w)
	if k == "cargo":
		return Color(D.WAGONS[w.type].col)
	if w.type == "penumpang":
		return Color(D.TIERS[w.get("tier", "eko")].col)
	if D.SPECIAL.has(w.type):
		return Color(D.SPECIAL[w.type].col)
	return Color("c98f5e") if k == "makan" else Color("b9835a")


func _seat_color(w: Dictionary) -> Color:
	if w.type == "penumpang":
		return Color(D.TIERS[w.get("tier", "eko")].seat)
	if D.SPECIAL.has(w.type):
		return Color(D.SPECIAL[w.type].seat)
	return Color("b8503f")


func _car_shell(x0: float, W: float) -> void:
	_rr4(Rect2(x0, D.CAR_TOP, W, D.CAR_BOT - D.CAR_TOP), SILVER, 70, 70, 10, 10)


func _car_back(i: int, w: Dictionary) -> void:
	var k := kind_of(w)
	if k == "cargo":
		_cargo_back(i, w)
		return
	var x0 := car_x(i)
	var W := car_w(i)
	var tier: String = w.get("tier", "")
	var ix0 := x0 + 26
	var ix1 := x0 + W - 26
	var top := D.CAR_TOP + 22
	var wall := WALL
	if tier == "luxury": wall = Color("f3e0bf")
	if w.type == "sleeper": wall = Color("ece3f0")
	var bays := _bays(w) if (k == "seat" or k == "special") else 4
	var inner := W - 2 * D.DOOR
	if w.type == "sleeper": bays = 3
	var bw := inner / float(bays)
	var wy0 := 452.0
	var wy1 := 560.0
	if w.type == "panoramic":
		wy0 = 392.0
		wy1 = 570.0
	var wins := []
	for b in bays:
		var cxw := x0 + D.DOOR + bw * (b + 0.5)
		var ww := bw * (0.62 if w.type != "panoramic" else 0.86)
		wins.append(Rect2(cxw - ww / 2, wy0, ww, wy1 - wy0))
	# dinding dipotong-potong supaya kaca jendela tembus ke pemandangan
	_rr4(Rect2(ix0, top, ix1 - ix0, wy0 - top), wall, 56, 56, 0, 0)
	draw_rect(Rect2(ix0, wy1, ix1 - ix0, D.WALL_BOT - wy1), wall)
	var px := ix0
	for r0 in wins:
		draw_rect(Rect2(px, wy0 - 1, r0.position.x - px, wy1 - wy0 + 2), wall)
		px = r0.end.x
	draw_rect(Rect2(px, wy0 - 1, ix1 - px, wy1 - wy0 + 2), wall)
	_rr4(Rect2(ix0, top, ix1 - ix0, 50), Color("fbf3e2") if w.type != "panoramic" else Color(0.8, 0.92, 1, 0.25), 56, 56, 0, 0)
	draw_line(Vector2(ix0 + 20, top + 50), Vector2(ix1 - 20, top + 50), Color("e6d3b2"), 3)
	draw_rect(Rect2(ix0, 568, ix1 - ix0, D.WALL_BOT - 568), Color("e6c9a0"))
	draw_line(Vector2(ix0, 568), Vector2(ix1, 568), WOOD_D, 4)
	if w.type != "panoramic":
		draw_line(Vector2(ix0, 410), Vector2(ix1, 410), Color("d9b98c"), 4)
	var nl := int(W / 240.0)
	for n in nl:
		var lx := x0 + W * (n + 0.5) / float(nl)
		_rr(Rect2(lx - 30, top + 18, 60, 14), Color("fff3c8"), 7, D.C_LINE, 3)
	if w.type == "panoramic":
		for n in 10:
			draw_line(Vector2(ix0 + 40 + (ix1 - ix0 - 80) * n / 9.0, top + 4), Vector2(ix0 + 40 + (ix1 - ix0 - 80) * n / 9.0, top + 50), SILVER_D, 4)
	for b in bays:
		var cx := x0 + D.DOOR + bw * (b + 0.5)
		var r: Rect2 = wins[b]
		_window_hole(r, wall)
		if w.type != "panoramic":
			_curtains(r, Color("9a7ab8") if w.type == "sleeper" else (Color("a34050") if tier == "luxury" else CURTAIN))
		# rak koper + koper
		if k == "seat" or k == "special":
			if w.type != "sleeper":
				_rack(i, b, cx, bw * 0.84)
		# lampu dinding di antara jendela
		if b > 0 and w.type != "panoramic":
			_sconce(Vector2(x0 + D.DOOR + bw * b, 478))
	# hiasan wisata & luxury
	if w.type == "wisata":
		for b2 in int((ix1 - ix0) / 70.0):
			var bx := ix0 + 20 + b2 * 70
			draw_colored_polygon(PackedVector2Array([Vector2(bx, top + 56), Vector2(bx + 34, top + 56), Vector2(bx + 17, top + 84)]), [D.C_RED, D.C_YELLOW, D.C_GREEN, D.C_BLUE][b2 % 4])
	# pintu di kedua ujung
	_door(x0 + 30, false)
	_door(x0 + W - 30 - 56, true)
	# lantai kayu (tampak 3/4)
	var fy0 := D.WALL_BOT
	var fy1 := D.CAR_BOT - 16
	draw_rect(Rect2(ix0, fy0, ix1 - ix0, fy1 - fy0), FLOOR)
	draw_rect(Rect2(ix0, fy0, ix1 - ix0, 10), FLOOR.darkened(0.15))
	var row := 0
	var y := fy0 + 10.0
	while y < fy1:
		var h := 14.0 + row * 2.0
		draw_line(Vector2(ix0, y + h), Vector2(ix1, y + h), FLOOR.darkened(0.12), 2)
		var off := fposmod(row * 137.0, 180.0)
		var xx := ix0 + off
		while xx < ix1:
			draw_line(Vector2(xx, y), Vector2(xx, y + h), FLOOR.darkened(0.1), 2)
			xx += 180.0
		y += h
		row += 1
	if tier == "luxury" or tier == "eksekutif":
		draw_rect(Rect2(ix0 + 60, fy0 + 20, ix1 - ix0 - 120, 54), Color("a34050") if tier == "luxury" else Color("6a5a9e"))
		draw_rect(Rect2(ix0 + 66, fy0 + 26, ix1 - ix0 - 132, 42), Color(1, 1, 1, 0.0))
		draw_line(Vector2(ix0 + 70, fy0 + 26), Vector2(ix1 - 70, fy0 + 26), Color(1, 0.9, 0.6, 0.6), 3)
		draw_line(Vector2(ix0 + 70, fy0 + 68), Vector2(ix1 - 70, fy0 + 68), Color(1, 0.9, 0.6, 0.6), 3)
	# pernak-pernik ujung: tanaman & tempat sampah & APAR
	_plant(Vector2(x0 + 120, fy0 + 40), 0.9)
	_rr(Rect2(x0 + W - 110, fy0 + 10, 30, 40), Color("c9ced3"), 6, D.C_LINE, 3)
	_rr(Rect2(x0 + W - 70, 470, 16, 44), D.C_RED, 6, D.C_LINE, 3)
	# coretan / kerusakan
	for d in g.damage_of(i):
		if not d.get("lamp", false): _damage_mark(d.x, i)
	# isi gerbong
	match k:
		"makan": _dining_back(i, w)
		"restorasi": _kitchen_back(i)
		_:
			if w.type == "sleeper":
				_bunks_back(i)
			else:
				_booths(i, w)


func _window_hole(r: Rect2, wall: Color) -> void:
	var _u := wall
	draw_rect(r, Color(0.86, 0.94, 1.0, 0.12))
	_rr(r.grow(6), Color(0, 0, 0, 0), 16, Color("a87a52"), 8)
	draw_line(r.position + Vector2(16, 14), r.position + Vector2(40, r.size.y - 20), Color(1, 1, 1, 0.35), 5)
	draw_rect(Rect2(r.position.x - 12, r.end.y + 4, r.size.x + 24, 10), Color("a87a52"))


func _curtains(r: Rect2, c: Color) -> void:
	var l := r.position + Vector2(-10, -16)
	var rr := Vector2(r.end.x + 10, r.position.y - 16)
	draw_rect(Rect2(l.x - 6, l.y - 6, rr.x - l.x + 12, 8), WOOD_D)
	for side in [-1, 1]:
		var top: Vector2 = l if side == -1 else rr
		var pts := PackedVector2Array()
		var dx: float = 34.0 * -side
		pts.append(top)
		pts.append(top + Vector2(dx, 0))
		pts.append(top + Vector2(dx * 0.35, r.size.y * 0.55))
		pts.append(top + Vector2(dx * 0.7, r.size.y + 24))
		pts.append(top + Vector2(-side * 4, r.size.y + 24))
		draw_colored_polygon(pts, c)
		var o := pts.duplicate()
		o.append(pts[0])
		draw_polyline(o, c.darkened(0.35), 2.5, true)
		draw_line(top + Vector2(dx * 0.25, r.size.y * 0.55), top + Vector2(dx * 0.6, r.size.y * 0.55), Color("e7c25a"), 4)


func _rack(i: int, b: int, cx: float, w: float) -> void:
	var y := 432.0
	draw_rect(Rect2(cx - w / 2, y, w, 7), Color("c9ced3"))
	draw_line(Vector2(cx - w / 2, y), Vector2(cx + w / 2, y), Color("8a9098"), 2)
	draw_line(Vector2(cx - w / 2 + 10, y + 7), Vector2(cx - w / 2 + 10, y + 24), Color("8a9098"), 3)
	draw_line(Vector2(cx + w / 2 - 10, y + 7), Vector2(cx + w / 2 - 10, y + 24), Color("8a9098"), 3)
	var x := cx - w / 2 + 12
	var n := 0
	while x < cx + w / 2 - 50 and n < 4:
		var s := _seed(i, b * 7 + n)
		var bw := 46.0 + s * 34
		var bh := 30.0 + _seed(i, b * 11 + n) * 16
		if s > 0.2:
			var bc := Color(D.BAGS[int(s * 60) % D.BAGS.size()])
			if s > 0.6: bc = Color(["c0533f", "8f5d3f", "4a7fa8", "6a8f4e", "3a3a44"][int(s * 50) % 5])
			_rr(Rect2(x, y - bh, bw, bh), bc, 8, D.C_LINE, 3)
			draw_line(Vector2(x + 6, y - bh * 0.55), Vector2(x + bw - 6, y - bh * 0.55), bc.darkened(0.25), 2)
			draw_arc(Vector2(x + bw / 2, y - bh), 8, PI, TAU, 8, D.C_LINE, 3)
		x += bw + 8
		n += 1


func _sconce(p: Vector2) -> void:
	draw_line(p + Vector2(0, 10), p + Vector2(0, 26), Color("a87a52"), 4)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-10, 10), p + Vector2(10, 10), p + Vector2(6, -10), p + Vector2(-6, -10)]), Color("fff0c0"))
	draw_polyline(PackedVector2Array([p + Vector2(-10, 10), p + Vector2(10, 10), p + Vector2(6, -10), p + Vector2(-6, -10), p + Vector2(-10, 10)]), D.C_LINE, 2.5, true)


func _door(x: float, glass: bool) -> void:
	var r := Rect2(x, 420, 56, D.WALL_BOT - 420)
	_rr(r, Color("d9dde2") if glass else Color("b9835a"), 8, D.C_LINE, 3)
	_rr(Rect2(x + 10, 438, 36, 70), Color(0.82, 0.93, 1, 0.6), 5, D.C_LINE, 2)
	draw_circle(Vector2(x + 46, 560), 4, Color("e7c25a"))


func _booths(i: int, w: Dictionary) -> void:
	var ss := seats(i, w)
	var c := _seat_color(w)
	var tier: String = w.get("tier", "")
	var single := tier in ["eksekutif", "luxury"]
	for n in range(0, ss.size(), 2):
		var a: Vector2 = ss[n].pos
		var b: Vector2 = ss[n + 1].pos
		# sandaran tinggi (bangku kiri menghadap kanan → sandaran di kirinya)
		for side in [[a, -1, n], [b, 1, n + 1]]:
			var p: Vector2 = side[0]
			var sd: int = side[1]
			_train_seat(p, sd, c, single)
		# meja
		var mx := (a.x + b.x) / 2.0
		var tw := (b.x - a.x) * 0.42
		_rr(Rect2(mx - tw / 2, 600, tw, 12), Color("c48e5e"), 5, D.C_LINE, 3)
		draw_line(Vector2(mx, 612), Vector2(mx, D.WALL_BOT + 26), Color("8a8f96"), 5)
		_rr(Rect2(mx - 22, D.WALL_BOT + 22, 44, 6), Color("8a8f96"), 3)
		if single:
			draw_line(Vector2(mx, 600), Vector2(mx, 572), Color("c9a14a"), 3)
			draw_colored_polygon(PackedVector2Array([Vector2(mx - 14, 574), Vector2(mx + 14, 574), Vector2(mx + 8, 556), Vector2(mx - 8, 556)]), Color("fff0c0"))


## Kursi kereta bergaya sama dengan kursi di sprite penumpang: sandaran + bantal kepala, dudukan, kaki besi.
func _train_seat(p: Vector2, sd: int, c: Color, single: bool) -> void:
	var fy := D.WALL_BOT + 26.0           # lantai booth
	var bw := 30.0 if not single else 38.0
	var bx := p.x + sd * 26 - (0.0 if sd == 1 else bw)
	var top := fy - 118.0
	# sandaran sedikit miring
	var back := PackedVector2Array([Vector2(bx, top + 26), Vector2(bx + bw, top + 22), Vector2(bx + bw + sd * -2, fy - 46), Vector2(bx + sd * -2, fy - 46)])
	draw_colored_polygon(back, c)
	var bo := back.duplicate()
	bo.append(back[0])
	draw_polyline(bo, D.C_LINE, 3, true)
	# bantal kepala
	_rr(Rect2(bx - 2, top, bw + 4, 26), c.lightened(0.08), 10, D.C_LINE, 3)
	draw_line(Vector2(bx + bw / 2, top + 36), Vector2(bx + bw / 2, fy - 54), c.darkened(0.15), 3)
	# dudukan ke depan
	var sx0 := minf(p.x + sd * 22, p.x - sd * 34)
	var sx1 := maxf(p.x + sd * 22, p.x - sd * 34)
	_rr(Rect2(sx0, fy - 50, sx1 - sx0, 18), c.lightened(0.05), 8, D.C_LINE, 3)
	# kaki besi
	var mx := (sx0 + sx1) / 2.0
	_rr(Rect2(mx - 12, fy - 34, 24, 26), Color("8a9098"), 4, D.C_LINE, 2)
	_rr(Rect2(mx - 26, fy - 10, 52, 10), Color("6e747c"), 4, D.C_LINE, 2)


func _table_items(i: int, mx: float, tw: float, n: int) -> void:
	var s := _seed(i, n)
	_rr(Rect2(mx - tw * 0.32, 590, 12, 12), Color("fff"), 3, D.C_LINE, 2)
	if s > 0.3:
		draw_set_transform(Vector2(mx + tw * 0.18, 598), 0, Vector2(1, 0.35))
		draw_circle(Vector2.ZERO, 14, Color("fff"))
		draw_arc(Vector2.ZERO, 14, 0, TAU, 16, D.C_LINE, 3)
		draw_set_transform(Vector2.ZERO)
	if s > 0.55:
		_rr(Rect2(mx - 4, 580, 9, 22), Color(0.8, 0.92, 1.0, 0.8), 3, D.C_LINE, 2)


func _bunks_back(i: int) -> void:
	var x0 := car_x(i)
	var bw := (car_w(i) - 2 * D.DOOR) / 3.0
	for b in 3:
		var bx := x0 + D.DOOR + bw * b + 18
		var r := Rect2(bx, 400, bw - 36, D.WALL_BOT + 10 - 400)
		_rr(r, Color("d8c6e6"), 16, D.C_LINE, 4)
		for yy in [528.0, 672.0]:
			_rr(Rect2(bx + 8, yy - 14, bw - 52, 24), Color("fff4dc"), 10, D.C_LINE, 3)
		draw_line(Vector2(bx + bw - 64, 412), Vector2(bx + bw - 64, D.WALL_BOT + 8), Color("9a7a5a"), 5)
		for n in 5:
			draw_line(Vector2(bx + bw - 76, 440 + n * 50), Vector2(bx + bw - 52, 440 + n * 50), Color("9a7a5a"), 4)
		_curtains(Rect2(bx + 30, 420, bw - 120, 200), Color("9a7ab8"))


func _dining_back(i: int, w: Dictionary) -> void:
	var x0 := car_x(i)
	var cx0 := x0 + D.DOOR + 20
	# konter barista
	_rr(Rect2(cx0, 590, 320, D.WALL_BOT + 30 - 590), Color("a8714a"), 12, D.C_LINE, 4)
	for n in 4:
		draw_line(Vector2(cx0 + 20 + n * 80, 610), Vector2(cx0 + 20 + n * 80, D.WALL_BOT + 20), Color("8f5f3c"), 3)
	_rr(Rect2(cx0 - 8, 578, 336, 20), Color("e9c99a"), 8, D.C_LINE, 3)
	_rr(Rect2(cx0 + 20, 500, 70, 80), Color("6e7880"), 10, D.C_LINE, 3)
	draw_circle(Vector2(cx0 + 55, 528), 9, D.C_RED)
	for k in 3:
		_rr(Rect2(cx0 + 120 + k * 52, 546, 40, 32), [Color("f3a9a0"), Color("f6d36b"), Color("9fd08a")][k], 10, D.C_LINE, 3)
	_rr(Rect2(cx0 + 10, 430, 300, 12), WOOD_D, 4)
	for k in 7:
		_rr(Rect2(cx0 + 20 + k * 40, 400, 26, 30), Color("fff"), 6, D.C_LINE, 2)
	_booths(i, w)


func _kitchen_back(i: int) -> void:
	var x0 := car_x(i)
	var W := car_w(i)
	_rr(Rect2(x0 + 80, 420, W - 160, 22), WOOD_D, 6)
	for k in 12:
		_rr(Rect2(x0 + 100 + k * 100, 380, 50, 42), [Color("e9b26a"), Color("fff"), Color("9fd08a"), Color("f3a9a0")][k % 4], 10, D.C_LINE, 3)
	_rr(Rect2(x0 + 70, 580, W - 140, D.WALL_BOT + 26 - 580), Color("c9ced3"), 12, D.C_LINE, 4)
	_rr(Rect2(x0 + 400, 556, 220, 34), Color("3d4652"), 8, D.C_LINE, 3)
	var t := Time.get_ticks_msec() / 400.0
	for k in 2:
		var px := x0 + 450 + k * 110
		_rr(Rect2(px - 34, 498, 68, 60), Color("8a949d"), 10, D.C_LINE, 3)
		for s in 3:
			var yy := 480 - fposmod(t * 20 + s * 18 + k * 7, 60)
			draw_circle(Vector2(px - 10 + s * 10 + sin(t + s) * 5, yy), 7, Color(1, 1, 1, 0.5))
	_rr(Rect2(x0 + 800, 470, 300, 110), Color("dfeef5"), 12, D.C_LINE, 4)
	draw_line(Vector2(x0 + 950, 470), Vector2(x0 + 950, 580), D.C_LINE, 3)


func _damage_mark(x: float, i: int) -> void:
	var y := 470.0 + _seed(i, int(x)) * 60
	for k in 5:
		var a := float(k) * 1.3
		draw_line(Vector2(x - 30 + k * 12, y + sin(a) * 18), Vector2(x - 10 + k * 12, y + 30 + cos(a) * 14), [Color("e0614a"), Color("6ab0e0"), Color("2b2b33")][k % 3], 7)
	draw_arc(Vector2(x, y + 20), 30, 0.3, 4.0, 16, Color("2b2b33"), 5)


func _car_mid(i: int, w: Dictionary) -> void:
	# barang di atas meja (digambar di depan tangan penumpang agar terasa di atas meja)
	var k := kind_of(w)
	if (k == "seat" or k == "special" or k == "makan") and w.type != "sleeper":
		var ss := seats(i, w)
		for n in range(0, ss.size(), 2):
			var mx: float = (ss[n].pos.x + ss[n + 1].pos.x) / 2.0
			var tw: float = (ss[n + 1].pos.x - ss[n].pos.x) * 0.42
			_table_items(i, mx, tw, n)


func _car_front(i: int, w: Dictionary) -> void:
	var x0 := car_x(i)
	var W := car_w(i)
	var k := kind_of(w)
	var c := _livery(w)
	if k != "cargo":
		# bingkai potongan: atap, ujung kiri-kanan, lantai depan
		_rr4(Rect2(x0, D.CAR_TOP, W, D.CAR_BOT - D.CAR_TOP), Color(0, 0, 0, 0), 70, 70, 10, 10, D.C_LINE, 7)
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = SILVER
		sb.set_border_width_all(18)
		sb.corner_radius_top_left = 66
		sb.corner_radius_top_right = 66
		draw_style_box(sb, Rect2(x0 + 4, D.CAR_TOP + 4, W - 8, D.CAR_BOT - D.CAR_TOP - 20))
		_rr4(Rect2(x0 + 22, D.CAR_TOP + 22, W - 44, D.CAR_BOT - D.CAR_TOP - 36), Color(0, 0, 0, 0), 54, 54, 0, 0, Color("9aa2ab"), 3)
		draw_rect(Rect2(x0 + 6, D.CAR_BOT - 18, W - 12, 18), SILVER)
		draw_line(Vector2(x0 + 6, D.CAR_BOT - 18), Vector2(x0 + W - 6, D.CAR_BOT - 18), D.C_LINE, 3)
		# atap: ventilasi
		for n in int(W / 300.0):
			_rr(Rect2(x0 + 120 + n * 300, D.CAR_TOP - 16, 70, 20), SILVER_D, 10, D.C_LINE, 3)
	# strip warna tipe gerbong + label
	_rr(Rect2(x0 + 4, D.CAR_BOT - 2, W - 8, 22), c, 8, D.C_LINE, 4)
	# sambungan antar gerbong (bellows)
	var gx := x0 - D.GAP - 4
	_rr(Rect2(gx, 400, D.GAP + 8, 360), Color("3f4248"), 6, D.C_LINE, 3)
	for n in 12:
		draw_line(Vector2(gx + 2, 412 + n * 28), Vector2(gx + D.GAP + 6, 412 + n * 28), Color("5a5e66"), 3)
	_under(x0, W)
	_wheels(x0, W)
	if hl.has(i):
		var ok: bool = hl[i]
		_rr(Rect2(x0 + 14, D.CAR_TOP + 14, W - 28, D.CAR_BOT - D.CAR_TOP - 28), Color(0.45, 0.85, 0.4, 0.25) if ok else Color(0.95, 0.35, 0.3, 0.25), 50, Color("5fa36a") if ok else D.C_RED, 8)
	if focus == i:
		_rr(Rect2(x0 + 6, D.CAR_TOP + 6, W - 12, D.CAR_BOT - D.CAR_TOP - 12), Color(0, 0, 0, 0), 60, D.C_YELLOW, 8)
	draw_string(g.font, Vector2(x0 + 40, D.CAR_BOT + 16), D.wagon_name(w), HORIZONTAL_ALIGNMENT_LEFT, W - 80, 20, Color(1, 1, 1, 0.95))


func _under(x0: float, W: float) -> void:
	# kolong: kotak peralatan, tangki, bogie
	draw_rect(Rect2(x0 + 30, D.CAR_BOT + 18, W - 60, 12), Color("4a4d54"))
	var boxes := [0.34, 0.5, 0.62]
	for n in boxes.size():
		var bx: float = x0 + W * boxes[n]
		if n == 1:
			_rr(Rect2(bx - 70, D.CAR_BOT + 24, 140, 40), Color("9a5a3a"), 18, D.C_LINE, 3)
			draw_line(Vector2(bx - 40, D.CAR_BOT + 24), Vector2(bx - 40, D.CAR_BOT + 64), Color("7a4a2a"), 3)
			draw_line(Vector2(bx + 40, D.CAR_BOT + 24), Vector2(bx + 40, D.CAR_BOT + 64), Color("7a4a2a"), 3)
		else:
			_rr(Rect2(bx - 55, D.CAR_BOT + 24, 110, 38), Color("8a9098"), 4, D.C_LINE, 3)
			for s in 3:
				draw_line(Vector2(bx - 45 + s * 30, D.CAR_BOT + 30), Vector2(bx - 45 + s * 30, D.CAR_BOT + 56), Color("6e747c"), 3)


func _wheels(x0: float, W: float) -> void:
	var rot: float = g.vtravel * 0.012
	var wy := D.CAR_BOT + 64
	for b in 2:
		var bx := x0 + (170.0 if b == 0 else W - 170.0)
		_rr(Rect2(bx - 120, D.CAR_BOT + 28, 240, 26), Color("3f4248"), 10, D.C_LINE, 3)
		for k in 2:
			var c := Vector2(bx - 62 + k * 124, wy)
			draw_circle(c, 32, Color("4e5158"))
			draw_arc(c, 32, 0, TAU, 28, D.C_LINE, 4, true)
			draw_circle(c, 24, Color("6a6e76"))
			draw_circle(c, 9, Color("a8aeb6"))
			for s in 6:
				var a := rot + s * TAU / 6.0
				draw_line(c + Vector2.from_angle(a) * 10, c + Vector2.from_angle(a) * 22, Color("85898f"), 3)
		_rr(Rect2(bx - 26, D.CAR_BOT + 40, 52, 22), Color("2e3036"), 6, D.C_LINE, 2)


# ---------------------------------------------------------------- gerbong kargo
func _cargo_back(i: int, w: Dictionary) -> void:
	var x0 := car_x(i)
	var W := D.CARGO_W
	var wd: Dictionary = D.WAGONS[w.type]
	var c := Color(wd.col)
	var st: String = wd.style
	var top := D.CAR_TOP
	match st:
		"tank", "chem":
			_rr(Rect2(x0 + 30, 470, W - 60, 300), c, 140, D.C_LINE, 6)
			for n in 4:
				draw_line(Vector2(x0 + 180 + n * 230, 474), Vector2(x0 + 180 + n * 230, 766), c.darkened(0.2), 8)
			draw_rect(Rect2(x0 + 60, 540, W - 120, 16), Color(1, 1, 1, 0.35))
			_rr(Rect2(x0 + W / 2 - 40, 440, 80, 36), c.darkened(0.15), 10, D.C_LINE, 4)
			if st == "chem":
				var cx := x0 + W / 2
				draw_colored_polygon(PackedVector2Array([Vector2(cx, 560), Vector2(cx + 60, 620), Vector2(cx, 680), Vector2(cx - 60, 620)]), Color("f6d36b"))
				draw_polyline(PackedVector2Array([Vector2(cx, 560), Vector2(cx + 60, 620), Vector2(cx, 680), Vector2(cx - 60, 620), Vector2(cx, 560)]), D.C_LINE, 4)
				draw_string(g.font, Vector2(cx - 10, 640), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 52, D.C_LINE)
			return
		"flat":
			_rr(Rect2(x0 + 20, 740, W - 40, 40), c, 8, D.C_LINE, 5)
			for n in 3:
				draw_circle(Vector2(x0 + 260 + n * 260, 640), 100, Color("7a8a9a"))
				draw_arc(Vector2(x0 + 260 + n * 260, 640), 100, 0, TAU, 32, D.C_LINE, 5, true)
				draw_circle(Vector2(x0 + 260 + n * 260, 640), 60, Color("5a6a7a"))
			return
		"car":
			_rr(Rect2(x0 + 20, 740, W - 40, 40), c, 8, D.C_LINE, 5)
			for n in 2:
				var cx := x0 + 270 + n * 500
				var cc: Color = [Color("e0614a"), Color("6ab0e0")][n]
				_rr(Rect2(cx - 200, 620, 400, 100), cc, 30, D.C_LINE, 5)
				_rr(Rect2(cx - 120, 540, 230, 100), cc, 40, D.C_LINE, 5)
				_rr(Rect2(cx - 96, 560, 80, 56), Color(0.82, 0.93, 1, 0.9), 12, D.C_LINE, 3)
				_rr(Rect2(cx, 560, 80, 56), Color(0.82, 0.93, 1, 0.9), 12, D.C_LINE, 3)
				for wx in [-120, 120]:
					draw_circle(Vector2(cx + wx, 724), 30, Color("3a3a40"))
					draw_circle(Vector2(cx + wx, 724), 12, Color("c9ced3"))
			return
		"container":
			_rr(Rect2(x0 + 20, 740, W - 40, 40), c.darkened(0.4), 8, D.C_LINE, 5)
			for n in 2:
				var cc2: Color = [c, Color("4a7fa8")][n]
				var r := Rect2(x0 + 30 + n * 495, 400, 485, 340)
				_rr(r, cc2, 8, D.C_LINE, 5)
				for s in 9:
					draw_line(Vector2(r.position.x + 30 + s * 50, 412), Vector2(r.position.x + 30 + s * 50, 728), cc2.darkened(0.2), 5)
			return
		"open", "coal", "mineral", "cement", "wood":
			_rr(Rect2(x0 + 20, 560, W - 40, 220), c, 14, D.C_LINE, 6)
			if st == "wood":
				for r2 in 3:
					for n in 9 - r2:
						var lc := Vector2(x0 + 110 + n * 100 + r2 * 50, 520 - r2 * 80)
						draw_circle(lc, 48, Color("b07a4a"))
						draw_arc(lc, 48, 0, TAU, 24, D.C_LINE, 4, true)
						draw_arc(lc, 26, 0, TAU, 20, Color("8a5a34"), 4, true)
						draw_circle(lc, 8, Color("8a5a34"))
			else:
				var hc := Color("2d2d33")
				if st == "mineral": hc = Color("9a7ab0")
				elif st == "cement": hc = Color("d8d8d0")
				elif st == "open": hc = Color("b59a6a")
				var pts := PackedVector2Array()
				pts.append(Vector2(x0 + 30, 570))
				for n in 21:
					var xx := x0 + 30 + (W - 60) * n / 20.0
					pts.append(Vector2(xx, 520 - sin(float(n) / 20.0 * PI) * 90 + _seed(i, n) * 26))
				pts.append(Vector2(x0 + W - 30, 570))
				draw_colored_polygon(pts, hc)
				draw_polyline(pts, D.C_LINE, 4, true)
				if st == "mineral":
					for n in 12:
						draw_circle(Vector2(x0 + 80 + n * 75, 500 + _seed(i, n + 3) * 50), 6, Color("f6e6ff"))
				if st == "cement":
					for n in 6:
						_rr(Rect2(x0 + 70 + n * 150, 470, 110, 60), Color("efe8d8"), 14, D.C_LINE, 3)
			for n in 6:
				draw_line(Vector2(x0 + 30 + n * 196, 566), Vector2(x0 + 30 + n * 196, 776), c.darkened(0.25), 6)
			return
	# --- gerbong berdinding (box, bagasi, pos, reefer, power, inspect, track, crane, rescue, livestock, military)
	_rr(Rect2(x0, top, W, D.CAR_BOT - top), c, 28)
	var inner := Color("efe3cc") if st != "reefer" else Color("e8f4f8")
	if st == "military": inner = Color("c9cfb0")
	if st == "power": inner = Color("c9d0d6")
	draw_rect(Rect2(x0 + 18, top + 18, W - 36, D.FLOOR_Y - top - 18), inner)
	draw_rect(Rect2(x0 + 18, D.FLOOR_Y - 30, W - 36, 48), Color("a88a6a"))
	match st:
		"box", "boxwagon", "bagasi", "mail":
			for n in 8:
				for r in 3 - (n % 2):
					var bw := 100.0 + _seed(i, n * 3 + r) * 30
					var bx := x0 + 50 + n * 118
					var cc: Color = Color("d9a46a")
					if st == "bagasi": cc = Color(D.BAGS[int(_seed(i, n + r * 5) * 6) % 6])
					if st == "mail": cc = [Color("f2e8d0"), Color("e3b04a"), Color("f3a9a0")][(n + r) % 3]
					var rr := Rect2(bx, 742 - (r + 1) * 92, bw, 88)
					_rr(rr, cc, 10 if st == "bagasi" else 4, D.C_LINE, 4)
					if st == "box" or st == "boxwagon":
						draw_line(rr.position + Vector2(0, 30), rr.position + Vector2(bw, 30), cc.darkened(0.2), 4)
					if st == "mail":
						draw_polyline(PackedVector2Array([rr.position, rr.position + Vector2(bw / 2, 40), rr.position + Vector2(bw, 0)]), D.C_LINE, 3)
			if st == "mail":
				draw_string(g.font, Vector2(x0 + 60, top + 80), "POS", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color("c0533f"))
		"reefer":
			for n in 9:
				for r in 3:
					var rr2 := Rect2(x0 + 50 + n * 104, 742 - (r + 1) * 80, 92, 76)
					_rr(rr2, Color("d9a46a"), 6, D.C_LINE, 3)
					for f in 3:
						draw_circle(rr2.position + Vector2(20 + f * 26, 16), 11, [Color("e0614a"), Color("f2a65a"), Color("9fd08a")][(n + r + f) % 3])
			_snow(Vector2(x0 + W / 2, top + 70))
		"power":
			for n in 3:
				_rr(Rect2(x0 + 60 + n * 320, 440, 280, 330), Color("8a949d"), 14, D.C_LINE, 5)
				draw_colored_polygon(PackedVector2Array([Vector2(x0 + 210 + n * 320, 500), Vector2(x0 + 170 + n * 320, 600), Vector2(x0 + 205 + n * 320, 600), Vector2(x0 + 185 + n * 320, 690), Vector2(x0 + 245 + n * 320, 570), Vector2(x0 + 210 + n * 320, 570)]), Color("f6d36b"))
		"inspect":
			_rr(Rect2(x0 + 60, 430, 400, 140), Color(0.82, 0.93, 1, 0.5), 18, D.C_LINE, 5)
			_rr(Rect2(x0 + 520, 500, 440, 270), Color("3d4652"), 14, D.C_LINE, 4)
			for n in 8:
				draw_circle(Vector2(x0 + 570 + (n % 4) * 100, 560 + (n / 4) * 90), 26, Color("f4f4f4"))
				draw_line(Vector2(x0 + 570 + (n % 4) * 100, 560 + (n / 4) * 90), Vector2(x0 + 570 + (n % 4) * 100, 560 + (n / 4) * 90) + Vector2.from_angle(n * 0.9) * 20, D.C_RED, 3)
		"track":
			for n in 2:
				var bx2 := x0 + 160 + n * 520
				_rr(Rect2(bx2, 420, 220, 260), Color("e8963c"), 14, D.C_LINE, 5)
				draw_line(Vector2(bx2 + 60, 680), Vector2(bx2 + 40, 772), Color("6e7880"), 14)
				draw_line(Vector2(bx2 + 160, 680), Vector2(bx2 + 180, 772), Color("6e7880"), 14)
		"crane":
			_rr(Rect2(x0 + 80, 560, 260, 210), Color("f2c14e"), 14, D.C_LINE, 5)
			draw_line(Vector2(x0 + 210, 560), Vector2(x0 + 900, top + 40), Color("f2c14e"), 26)
			draw_line(Vector2(x0 + 210, 560), Vector2(x0 + 900, top + 40), D.C_LINE, 4)
			draw_line(Vector2(x0 + 880, top + 50), Vector2(x0 + 880, 620), D.C_LINE, 4)
			draw_arc(Vector2(x0 + 880, 636), 18, 0, PI, 12, D.C_LINE, 6)
		"rescue":
			for n in 3:
				_rr(Rect2(x0 + 70 + n * 310, 650, 260, 40), Color("fff"), 12, D.C_LINE, 4)
				draw_line(Vector2(x0 + 100 + n * 310, 690), Vector2(x0 + 100 + n * 310, 770), D.C_LINE, 5)
				draw_line(Vector2(x0 + 300 + n * 310, 690), Vector2(x0 + 300 + n * 310, 770), D.C_LINE, 5)
			var cx3 := x0 + W / 2
			draw_rect(Rect2(cx3 - 20, 420, 40, 120), D.C_RED)
			draw_rect(Rect2(cx3 - 60, 460, 120, 40), D.C_RED)
		"livestock":
			for n in 3:
				var ax := x0 + 200 + n * 310
				var cow := n != 1
				var bc := Color("f4f4f4") if cow else Color("c9a074")
				_rr(Rect2(ax - 100, 560, 200, 110), bc, 50, D.C_LINE, 5)
				if cow:
					draw_circle(Vector2(ax - 30, 600), 22, Color("3a3a40"))
					draw_circle(Vector2(ax + 40, 630), 16, Color("3a3a40"))
				_rr(Rect2(ax + 70, 520, 80, 70), bc, 30, D.C_LINE, 5)
				for lx in [-70, -30, 40, 80]:
					draw_line(Vector2(ax + lx, 666), Vector2(ax + lx, 760), D.C_LINE, 10)
			for n in 10:
				draw_line(Vector2(x0 + 18, top + 60 + n * 42), Vector2(x0 + W - 18, top + 60 + n * 42), c.darkened(0.1), 10)
		"military":
			for n in 3:
				_rr(Rect2(x0 + 60 + n * 320, 520, 290, 250), Color("6f7f4f"), 10, D.C_LINE, 5)
				_star(Vector2(x0 + 205 + n * 320, 640), 40)
	draw_rect(Rect2(x0, top, W, D.CAR_BOT - top), Color(0, 0, 0, 0))
	_rr(Rect2(x0, top, W, D.CAR_BOT - top), Color(0, 0, 0, 0), 28, D.C_LINE, 7)
	_rr(Rect2(x0 + 6, top - 16, W - 12, 26), c.darkened(0.15), 12, D.C_LINE, 4)


func _snow(c: Vector2) -> void:
	for k in 3:
		var a := k * PI / 3.0
		draw_line(c - Vector2.from_angle(a) * 30, c + Vector2.from_angle(a) * 30, Color("6ab0e0"), 6)


func _star(c: Vector2, r: float) -> void:
	var p := PackedVector2Array()
	for k in 10:
		var rr := r if k % 2 == 0 else r * 0.45
		p.append(c + Vector2.from_angle(-PI / 2 + k * PI / 5) * rr)
	draw_colored_polygon(p, Color("f6d36b"))
