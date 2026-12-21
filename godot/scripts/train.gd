class_name Train
extends Node2D
## Menggambar kereta tampak samping (potongan/cutaway): lokomotif di kiri, gerbong berjejer ke kanan.
## Tiga lapis memakai skrip yang sama: "back" (dinding, jendela, kursi), "mid" (sandaran tangan, meja),
## "front" (bingkai, roda, sorotan saat menyeret penumpang).

var g                      # game.gd
var layer := "back"
var hl := {}               # sorotan seret: index gerbong -> true (hijau) / false (merah)
var focus := -1            # gerbong yang sedang dibuka panelnya


# ================================================================ geometri (dipakai game.gd juga)
static func car_x(i: int) -> float:
	if i == 0:
		return 0.0
	return D.LOCO_W + D.GAP + float(i - 1) * (D.CAR_W + D.GAP)


static func car_w(i: int) -> float:
	return D.LOCO_W if i == 0 else D.CAR_W


static func train_len(n_wagons: int) -> float:
	return car_x(n_wagons + 1) - D.GAP


static func kind_of(w: Dictionary) -> String:
	return D.WAGONS[w.type].kind


## Daftar kursi gerbong: {pos (pinggul/kasur), fx (x lantai), lie, dir}
static func seats(i: int, w: Dictionary) -> Array:
	var out := []
	var x0 := car_x(i)
	var k := kind_of(w)
	if k == "seat" or k == "special":
		var n: int = D.tier_info(w).seats
		if w.type == "sleeper":
			var bw := (D.CAR_W - 2 * D.DOOR) / 2.0
			for b in 2:
				var cx := x0 + D.DOOR + bw * (b + 0.5)
				out.append({"pos": Vector2(cx, 742), "fx": cx, "lie": true, "dir": 1})
				out.append({"pos": Vector2(cx, 588), "fx": cx, "lie": true, "dir": 1})
			return out
		var bays := n / 2
		var bw2 := (D.CAR_W - 2 * D.DOOR) / float(bays)
		for b in bays:
			var bx := x0 + D.DOOR + bw2 * b
			var a := bx + bw2 * 0.27
			var c := bx + bw2 * 0.73
			if w.type == "panoramic" or w.get("tier", "") == "eksekutif" or w.get("tier", "") == "luxury":
				a = bx + bw2 * 0.3
				c = bx + bw2 * 0.7
			out.append({"pos": Vector2(a, D.SEAT_Y), "fx": a, "lie": false, "dir": 1})
			out.append({"pos": Vector2(c, D.SEAT_Y), "fx": c, "lie": false, "dir": -1})
	elif k == "makan":
		for t in 2:
			var tx := x0 + 470 + t * 290
			out.append({"pos": Vector2(tx - 70, D.SEAT_Y), "fx": tx - 70, "lie": false, "dir": 1})
			out.append({"pos": Vector2(tx + 70, D.SEAT_Y), "fx": tx + 70, "lie": false, "dir": -1})
	return out


static func post_x(i: int, kind: String) -> float:
	var x0 := car_x(i)
	if kind == "makan":
		return x0 + D.DOOR + 150
	if kind == "restorasi":
		return x0 + 360
	if kind == "loco":
		return 250.0
	return x0 + D.CAR_W * 0.5


# ================================================================ menggambar
func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if g == null:
		return
	var ws: Array = g.S.wagons
	var cam_l: float = g.view_l - 200
	var cam_r: float = g.view_r + 200
	for i in ws.size() + 1:
		var x0 := car_x(i)
		if x0 > cam_r or x0 + car_w(i) < cam_l:
			continue
		if i == 0:
			match layer:
				"back": _loco_back()
				"front": _loco_front()
			continue
		var w: Dictionary = ws[i - 1]
		match layer:
			"back": _car_back(i, w)
			"mid": _car_mid(i, w)
			"front": _car_front(i, w)


func _rr(r: Rect2, c: Color, rad := 18.0, outline := Color(0, 0, 0, 0), ow := 4.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(rad))
	if outline.a > 0:
		sb.border_color = outline
		sb.set_border_width_all(int(ow))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _seed(i: int, k: int) -> float:
	return fposmod(sin(float(i * 97 + k * 13) * 12.9898) * 43758.5453, 1.0)


# ---------------------------------------------------------------- lokomotif
func _loco_body_pts() -> PackedVector2Array:
	var p := PackedVector2Array()
	var W := D.LOCO_W
	p.append(Vector2(W, D.CAR_TOP + 30))
	p.append(Vector2(W, D.CAR_BOT))
	p.append(Vector2(40, D.CAR_BOT))
	# hidung membulat ke kiri
	for t in range(0, 11):
		var a := float(t) / 10.0
		var y := lerpf(D.CAR_BOT, D.CAR_TOP + 60, a)
		var x := 40.0 - sin(a * PI) * 30.0 + a * a * 140.0
		p.append(Vector2(x, y))
	p.append(Vector2(260, D.CAR_TOP))
	p.append(Vector2(W - 30, D.CAR_TOP))
	return p


func _loco_back() -> void:
	var W := D.LOCO_W
	draw_colored_polygon(_loco_body_pts(), Color("dfe3e7"))
	# kaca depan (dibiarkan bening → langit terlihat)
	var wind := PackedVector2Array([Vector2(70, 560), Vector2(150, 360), Vector2(300, 346), Vector2(300, 560)])
	var inner := PackedVector2Array([Vector2(300, 330), Vector2(W - 24, 330), Vector2(W - 24, 772), Vector2(60, 772), Vector2(60, 560), Vector2(300, 560)])
	draw_colored_polygon(inner, Color("efe3cc"))
	draw_colored_polygon(PackedVector2Array([Vector2(52, 772), Vector2(52, 560), Vector2(300, 560), Vector2(300, 772)]), Color("e6d6b8"))
	draw_colored_polygon(wind, Color(0.8, 0.92, 1.0, 0.18))
	draw_polyline(PackedVector2Array([wind[0], wind[1], wind[2], wind[3], wind[0]]), D.C_LINE, 5, true)
	# panel kendali
	_rr(Rect2(78, 600, 150, 120), Color("3d4652"), 14, D.C_LINE)
	for k in 6:
		var c: Color = [Color("9fd08a"), Color("f6d36b"), Color("e0614a")][k % 3]
		draw_circle(Vector2(100 + (k % 3) * 40, 630 + (k / 3) * 30), 8, c)
	_rr(Rect2(150, 572, 70, 36), Color("7fb6d9"), 8, D.C_LINE, 3)
	# kursi masinis
	_rr(Rect2(222, 610, 70, 100), Color("2f4a7a"), 16, D.C_LINE)
	_rr(Rect2(214, 700, 86, 22), Color("3c5a8a"), 10, D.C_LINE, 3)
	# ruang mesin
	_rr(Rect2(340, 380, 160, 360), Color("9aa4ad"), 12, D.C_LINE)
	_rr(Rect2(520, 420, 200, 320), Color("8a949d"), 12, D.C_LINE)
	for k in 4:
		draw_circle(Vector2(380 + k * 0, 420 + k * 70), 0, Color.WHITE)
	for k in 3:
		draw_circle(Vector2(420, 430 + k * 90), 22, Color("f4f4f4"))
		draw_arc(Vector2(420, 430 + k * 90), 22, 0, TAU, 24, D.C_LINE, 3, true)
		var ang := -PI * 0.75 + sin(Time.get_ticks_msec() / 700.0 + k) * 0.6
		draw_line(Vector2(420, 430 + k * 90), Vector2(420, 430 + k * 90) + Vector2.from_angle(ang) * 16, D.C_RED, 3)
	for k in 5:
		draw_line(Vector2(540, 450 + k * 55), Vector2(700, 450 + k * 55), Color("6e7880"), 6)
	draw_rect(Rect2(52, 740, W - 76, 40), Color("b8865a"))


func _loco_front() -> void:
	var W := D.LOCO_W
	var pts := _loco_body_pts()
	pts.append(pts[0])
	draw_polyline(pts, D.C_LINE, 7, true)
	# rok bawah merah & lampu
	draw_colored_polygon(PackedVector2Array([Vector2(40, 780), Vector2(W, 780), Vector2(W, 830), Vector2(70, 830), Vector2(30, 800)]), Color("d0574a"))
	draw_polyline(PackedVector2Array([Vector2(40, 780), Vector2(W, 780), Vector2(W, 830), Vector2(70, 830), Vector2(30, 800), Vector2(40, 780)]), D.C_LINE, 5, true)
	draw_circle(Vector2(44, 700), 16, Color("fff4b0"))
	draw_arc(Vector2(44, 700), 16, 0, TAU, 24, D.C_LINE, 4, true)
	_rr(Rect2(150, D.CAR_TOP - 22, 120, 26), Color("c0c6cc"), 10, D.C_LINE, 4)
	_wheels(0.0, W)


# ---------------------------------------------------------------- gerbong
func _livery(w: Dictionary) -> Color:
	var k := kind_of(w)
	if k == "cargo":
		return Color(D.WAGONS[w.type].col)
	if w.type == "penumpang":
		return Color(D.TIERS[w.get("tier", "eko")].col)
	if D.SPECIAL.has(w.type):
		return Color(D.SPECIAL[w.type].col)
	return Color("c98f5e") if k == "makan" else Color("b9835a")


func _car_back(i: int, w: Dictionary) -> void:
	var x0 := car_x(i)
	var W := D.CAR_W
	var k := kind_of(w)
	if k == "cargo":
		_cargo_back(i, w)
		return
	var top := D.CAR_TOP
	_rr(Rect2(x0, top, W, D.CAR_BOT - top), Color("dfe3e7"), 34)
	var wall := Color("f3dfbf")
	var tier: String = w.get("tier", "")
	if tier == "luxury": wall = Color("f2d9b0")
	elif tier == "eksekutif": wall = Color("efd8bd")
	if w.type == "sleeper": wall = Color("e9def0")
	var wy0 := 410.0
	var wy1 := 560.0
	if w.type == "panoramic":
		wy0 = 340.0
		wy1 = 590.0
	if w.type == "wisata":
		wy0 = 380.0
		wy1 = 580.0
	var ix0 := x0 + 18
	var ix1 := x0 + W - 18
	var it := top + 18
	var nwin := 5 if w.type != "panoramic" else 4
	var span := (ix1 - ix0) / float(nwin)
	var ww := span * (0.66 if w.type != "panoramic" else 0.86)
	# dinding atas, bawah & pilar → kaca dibiarkan tembus
	if w.type == "panoramic":
		draw_rect(Rect2(ix0, it, ix1 - ix0, 6), wall)
		for k2 in 9:
			draw_line(Vector2(ix0 + (ix1 - ix0) * k2 / 8.0, it), Vector2(ix0 + (ix1 - ix0) * k2 / 8.0, wy0), Color("c9ced3"), 5)
		draw_rect(Rect2(ix0, it, ix1 - ix0, wy0 - it), Color(0.8, 0.92, 1, 0.12))
	else:
		draw_rect(Rect2(ix0, it, ix1 - ix0, wy0 - it), wall)
	draw_rect(Rect2(ix0, wy1, ix1 - ix0, D.FLOOR_Y - wy1), wall.darkened(0.04))
	for n in nwin + 1:
		var px := ix0 + span * n
		var pl := px - (span - ww) * 0.5
		var pr := px + (span - ww) * 0.5
		draw_rect(Rect2(clampf(pl, ix0, ix1), wy0, clampf(pr, ix0, ix1) - clampf(pl, ix0, ix1), wy1 - wy0), wall)
	# kaca & bingkai & tirai
	for n in nwin:
		var cx := ix0 + span * (n + 0.5)
		var r := Rect2(cx - ww / 2, wy0, ww, wy1 - wy0)
		draw_rect(r, Color(0.82, 0.93, 1.0, 0.14))
		_rr(r, Color(0, 0, 0, 0), 16, Color("b08a64"), 7)
		if w.type != "panoramic":
			var cc := Color("d98a7a") if tier != "luxury" else Color("b0485a")
			if w.type == "sleeper": cc = Color("9a7ab8")
			draw_colored_polygon(PackedVector2Array([r.position + Vector2(-4, -6), r.position + Vector2(26, -6), r.position + Vector2(10, r.size.y * 0.75), r.position + Vector2(-4, r.size.y * 0.8)]), cc)
			var rp := r.position + Vector2(r.size.x, 0)
			draw_colored_polygon(PackedVector2Array([rp + Vector2(4, -6), rp + Vector2(-26, -6), rp + Vector2(-10, r.size.y * 0.75), rp + Vector2(4, r.size.y * 0.8)]), cc)
			draw_rect(Rect2(r.position.x - 10, wy0 - 14, r.size.x + 20, 8), Color("b08a64"))
	# rak bagasi + koper hiasan
	if k == "seat" or w.type == "wisata":
		draw_rect(Rect2(ix0 + 30, wy0 - 46, ix1 - ix0 - 60, 6), Color("9a7a5a"))
		for b in 7:
			if _seed(i, b) < 0.55:
				var bx := ix0 + 60 + b * 130 + _seed(i, b + 30) * 40
				var bc: Color = Color(D.BAGS[int(_seed(i, b + 7) * D.BAGS.size()) % D.BAGS.size()])
				_rr(Rect2(bx, wy0 - 86, 56 + _seed(i, b + 3) * 20, 40), bc, 10, D.C_LINE, 3)
	# lampu plafon
	for n in 3:
		var lx := x0 + W * (n + 1) / 4.0
		_rr(Rect2(lx - 34, it + 2, 68, 14), Color("fff6d8"), 7, D.C_LINE, 3)
	# hiasan khusus
	if w.type == "wisata":
		for b in 12:
			var bx2 := ix0 + 20 + b * 80
			draw_colored_polygon(PackedVector2Array([Vector2(bx2, it + 30), Vector2(bx2 + 40, it + 30), Vector2(bx2 + 20, it + 60)]), [D.C_RED, D.C_YELLOW, D.C_GREEN, D.C_BLUE][b % 4])
	if tier == "luxury":
		for n in 2:
			var cx2 := x0 + W * (n + 1) / 3.0
			draw_circle(Vector2(cx2, it + 50), 22, Color("f6d36b"))
			draw_arc(Vector2(cx2, it + 50), 22, 0, TAU, 24, D.C_LINE, 3, true)
	# lantai kayu
	draw_rect(Rect2(x0 + 18, D.FLOOR_Y - 30, W - 36, 48), Color("c9925f"))
	for n in 14:
		draw_line(Vector2(x0 + 18 + n * 74, D.FLOOR_Y - 30), Vector2(x0 + 6 + n * 74, D.FLOOR_Y + 18), Color("b07a4a"), 2)
	if tier == "luxury" or tier == "eksekutif":
		_rr(Rect2(x0 + 90, D.FLOOR_Y - 24, W - 180, 24), Color("b0485a") if tier == "luxury" else Color("6a5a9e"), 10)
	# coretan / kerusakan
	for d in g.damage_of(i):
		_damage_mark(d.x, i)
	# kursi
	match k:
		"makan": _dining_back(i)
		"restorasi": _kitchen_back(i)
		_:
			if w.type == "sleeper":
				_bunks_back(i)
			else:
				for s in seats(i, w):
					_seat_back(s, w)


func _seat_color(w: Dictionary) -> Color:
	if w.type == "penumpang":
		return Color(D.TIERS[w.get("tier", "eko")].seat)
	if D.SPECIAL.has(w.type):
		return Color(D.SPECIAL[w.type].seat)
	return Color("c96a5a")


func _seat_back(s: Dictionary, w: Dictionary) -> void:
	var p: Vector2 = s.pos
	var c := _seat_color(w)
	var tier: String = w.get("tier", "")
	var wide := 74.0 if tier in ["luxury", "eksekutif"] else 64.0
	var tall := 124.0 if tier in ["luxury", "eksekutif", "bisnis"] else 108.0
	_rr(Rect2(p.x - wide / 2, p.y - tall, wide, tall + 10), c, 22, D.C_LINE, 4)
	if tier in ["bisnis", "eksekutif", "luxury"] or w.type in ["panoramic", "wisata"]:
		_rr(Rect2(p.x - wide / 2 + 10, p.y - tall + 8, wide - 20, 24), Color("fff4dc"), 10)
	_rr(Rect2(p.x - wide / 2 - 4, p.y - 6, wide + 8, 26), c.darkened(0.12), 12, D.C_LINE, 4)


func _bunks_back(i: int) -> void:
	var x0 := car_x(i)
	var bw := (D.CAR_W - 2 * D.DOOR) / 2.0
	for b in 2:
		var bx := x0 + D.DOOR + bw * b + 20
		var r := Rect2(bx, 470, bw - 40, 300)
		_rr(Rect2(bx, 360, bw - 40, 412), Color("d8c6e6"), 18, D.C_LINE, 4)
		for yy in [600.0, 754.0]:
			_rr(Rect2(bx + 10, yy - 10, bw - 60, 26), Color("fff4dc"), 10, D.C_LINE, 3)
			_rr(Rect2(bx + 20, yy - 34, 60, 26), Color("f3d6e6"), 12, D.C_LINE, 3)
		draw_line(Vector2(bx + bw - 70, 380), Vector2(bx + bw - 70, 760), Color("9a7a5a"), 5)
		for n in 5:
			draw_line(Vector2(bx + bw - 82, 420 + n * 70), Vector2(bx + bw - 58, 420 + n * 70), Color("9a7a5a"), 4)
		draw_colored_polygon(PackedVector2Array([Vector2(bx, 366), Vector2(bx + 40, 366), Vector2(bx + 14, 560), Vector2(bx, 570)]), Color("9a7ab8"))
		var _u := r


func _dining_back(i: int) -> void:
	var x0 := car_x(i)
	# konter barista
	_rr(Rect2(x0 + D.DOOR, 560, 270, 212), Color("b9835a"), 14, D.C_LINE, 4)
	_rr(Rect2(x0 + D.DOOR - 8, 548, 286, 22), Color("e9c99a"), 8, D.C_LINE, 3)
	_rr(Rect2(x0 + D.DOOR + 20, 470, 70, 80), Color("6e7880"), 10, D.C_LINE, 3)
	draw_circle(Vector2(x0 + D.DOOR + 55, 500), 10, Color("e0614a"))
	for k in 3:
		_rr(Rect2(x0 + D.DOOR + 120 + k * 46, 516, 36, 32), [Color("f3a9a0"), Color("f6d36b"), Color("9fd08a")][k], 10, D.C_LINE, 3)
	_rr(Rect2(x0 + D.DOOR + 10, 400, 250, 14), Color("9a7a5a"), 4)
	for k in 6:
		_rr(Rect2(x0 + D.DOOR + 20 + k * 40, 370, 26, 32), Color("fff"), 6, D.C_LINE, 2)
	for s in seats(i, g.S.wagons[i - 1]):
		_rr(Rect2(s.pos.x - 34, s.pos.y - 96, 68, 106), Color("8f5d3f"), 20, D.C_LINE, 4)
		_rr(Rect2(s.pos.x - 38, s.pos.y - 6, 76, 24), Color("c96a5a"), 12, D.C_LINE, 4)


func _kitchen_back(i: int) -> void:
	var x0 := car_x(i)
	_rr(Rect2(x0 + 60, 380, D.CAR_W - 120, 30), Color("9a7a5a"), 6)
	for k in 10:
		_rr(Rect2(x0 + 80 + k * 88, 330, 50, 50), [Color("e9b26a"), Color("fff"), Color("9fd08a"), Color("f3a9a0")][k % 4], 10, D.C_LINE, 3)
	_rr(Rect2(x0 + 60, 590, D.CAR_W - 120, 182), Color("c9ced3"), 12, D.C_LINE, 4)
	_rr(Rect2(x0 + 280, 560, 180, 40), Color("3d4652"), 8, D.C_LINE, 3)
	var t := Time.get_ticks_msec() / 400.0
	for k in 2:
		var px := x0 + 320 + k * 90
		_rr(Rect2(px - 34, 500, 68, 60), Color("8a949d"), 10, D.C_LINE, 3)
		for s in 3:
			var yy := 480 - fposmod(t * 20 + s * 18 + k * 7, 60)
			draw_circle(Vector2(px - 10 + s * 10 + sin(t + s) * 5, yy), 7, Color(1, 1, 1, 0.5))
	_rr(Rect2(x0 + 600, 470, 260, 120), Color("dfeef5"), 12, D.C_LINE, 4)
	draw_line(Vector2(x0 + 730, 470), Vector2(x0 + 730, 590), D.C_LINE, 3)


func _damage_mark(x: float, i: int) -> void:
	var y := 470.0 + _seed(i, int(x)) * 120
	for k in 5:
		var a := float(k) * 1.3
		draw_line(Vector2(x - 30 + k * 12, y + sin(a) * 18), Vector2(x - 10 + k * 12, y + 30 + cos(a) * 14), [Color("e0614a"), Color("6ab0e0"), Color("2b2b33")][k % 3], 7)
	draw_arc(Vector2(x, y + 20), 30, 0.3, 4.0, 16, Color("2b2b33"), 5)


func _car_mid(i: int, w: Dictionary) -> void:
	var k := kind_of(w)
	if k == "seat" or k == "special":
		if w.type == "sleeper":
			return
		var ss := seats(i, w)
		var tier: String = w.get("tier", "")
		for s in ss:
			var p: Vector2 = s.pos
			var c := _seat_color(w).darkened(0.18)
			var wide := 74.0 if tier in ["luxury", "eksekutif"] else 64.0
			_rr(Rect2(p.x - wide / 2 - 12, p.y - 34, 16, 50), c, 8, D.C_LINE, 3)
			_rr(Rect2(p.x + wide / 2 - 4, p.y - 34, 16, 50), c, 8, D.C_LINE, 3)
		# meja di antara kursi yang berhadapan
		for n in range(0, ss.size(), 2):
			var mx: float = (ss[n].pos.x + ss[n + 1].pos.x) / 2.0
			_rr(Rect2(mx - 30, 664, 60, 14), Color("e9c99a"), 6, D.C_LINE, 3)
			draw_line(Vector2(mx, 678), Vector2(mx, 760), Color("9a7a5a"), 6)
			_rr(Rect2(mx - 18, 646, 14, 18), Color("fff"), 4, D.C_LINE, 2)
	elif k == "makan":
		for t in 2:
			var tx := car_x(i) + 470 + t * 290
			_rr(Rect2(tx - 44, 660, 88, 16), Color("fff4dc"), 6, D.C_LINE, 3)
			draw_line(Vector2(tx, 676), Vector2(tx, 762), Color("8f5d3f"), 8)
			draw_circle(Vector2(tx - 14, 652), 7, Color("f3a9a0"))
			_rr(Rect2(tx + 6, 640, 10, 20), Color("9fd08a"), 4)


func _car_front(i: int, w: Dictionary) -> void:
	var x0 := car_x(i)
	var W := D.CAR_W
	var k := kind_of(w)
	var c := _livery(w)
	if k != "cargo":
		_rr(Rect2(x0, D.CAR_TOP, W, D.CAR_BOT - D.CAR_TOP), Color(0, 0, 0, 0), 34, D.C_LINE, 7)
		_rr(Rect2(x0 + 6, D.CAR_TOP - 16, W - 12, 26), Color("c9ced3"), 12, D.C_LINE, 4)
	# rok bawah
	_rr(Rect2(x0 + 4, 776, W - 8, 52), c, 14, D.C_LINE, 5)
	draw_rect(Rect2(x0 + 20, 792, W - 40, 6), Color(1, 1, 1, 0.45))
	# sambungan antar gerbong
	_rr(Rect2(x0 - D.GAP - 6, 790, D.GAP + 12, 18), Color("5a5a60"), 6, D.C_LINE, 3)
	_rr(Rect2(x0 - D.GAP + 2, 420, D.GAP - 4, 330), Color("4a4a52"), 6)
	_wheels(x0, W)
	if hl.has(i):
		var ok: bool = hl[i]
		_rr(Rect2(x0 + 10, D.CAR_TOP + 10, W - 20, D.CAR_BOT - D.CAR_TOP - 20), Color(0.45, 0.85, 0.4, 0.28) if ok else Color(0.95, 0.35, 0.3, 0.28), 30, Color("5fa36a") if ok else D.C_RED, 8)
	if focus == i:
		_rr(Rect2(x0 + 4, D.CAR_TOP + 4, W - 8, D.CAR_BOT - D.CAR_TOP - 8), Color(0, 0, 0, 0), 32, D.C_YELLOW, 8)
	# label tipe gerbong kecil di rok
	var f: Font = g.font
	var nm := D.wagon_name(w)
	draw_string(f, Vector2(x0 + 30, 818), nm, HORIZONTAL_ALIGNMENT_LEFT, W - 60, 22, Color(1, 1, 1, 0.92))


func _wheels(x0: float, W: float) -> void:
	var rot: float = g.travel * 0.012
	for b in 2:
		var bx := x0 + (160.0 if b == 0 else W - 160.0)
		_rr(Rect2(bx - 110, 812, 220, 26), Color("4a4a52"), 10, D.C_LINE, 3)
		for k in 2:
			var c := Vector2(bx - 55 + k * 110, 846)
			draw_circle(c, 30, Color("5a5a62"))
			draw_arc(c, 30, 0, TAU, 28, D.C_LINE, 4, true)
			draw_circle(c, 10, Color("9aa4ad"))
			for s in 3:
				var a := rot + s * TAU / 3.0
				draw_line(c + Vector2.from_angle(a) * 10, c + Vector2.from_angle(a) * 26, Color("7a8288"), 4)


# ---------------------------------------------------------------- gerbong kargo
func _cargo_back(i: int, w: Dictionary) -> void:
	var x0 := car_x(i)
	var W := D.CAR_W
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
