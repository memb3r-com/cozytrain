extends Node2D
## Troli pelayan: benda terpisah dari karakter. Ikut didorong saat pemiliknya berjalan,
## tetap diparkir di tempat saat pemiliknya menyapa, menunjuk, mengangkat koper, dll.
## Rak berisi gambar makanan & minuman sesuai isi keranjang pemiliknya.

var g
var owner_n: Npc
var facing := 1
var _attached := true

# geometri dari gambar "dorong" pramugari (px sumber), skala = skala sprite pemain
const CX := 145.0
const POSTS := [96.0, 165.0, 193.0]
const SHELVES := [201.0, 251.0, 300.0]


func _s() -> float:
	if Npc.ART.has("pemain"):
		return Npc.ART_H / float(Npc.ART["pemain"]["diam"]["h"]) * Npc.CREW_K
	return 0.5


func _foot() -> float:
	return float(Npc.ART["pemain"]["dorong"]["ay"]) if Npc.ART.has("pemain") and Npc.ART["pemain"].has("dorong") else 336.0


func offset_x() -> float:
	if owner_n and owner_n.art == "pemain" and Npc.ART["pemain"].has("dorong"):
		return (CX - float(Npc.ART["pemain"]["dorong"]["ax"])) * _s()
	return 70.0


func target() -> Vector2:
	return owner_n.position + Vector2(offset_x() * owner_n.facing, 0)


func _process(dt: float) -> void:
	if owner_n == null or not is_instance_valid(owner_n) or owner_n.dead:
		queue_free()
		return
	if get_parent() != owner_n.get_parent():
		return
	var pushing: bool = owner_n.is_moving() and owner_n.pose == "walk"
	if pushing:
		facing = owner_n.facing
		var t := target()
		# troli tertinggal (diparkir) disusul dulu, baru didorong lagi
		position = position.lerp(t, 1.0 - exp(-14.0 * dt)) if position.distance_to(t) > 4 else t
	visible = true
	z_index = owner_n.z_index + 1
	queue_redraw()


func is_pushed() -> bool:
	return owner_n and owner_n.is_moving() and owner_n.pose == "walk" and position.distance_to(target()) < 12


func hit(wp: Vector2) -> bool:
	var s := _s()
	var r := Rect2(global_position + Vector2(-60 * s, (186 - _foot()) * s), Vector2(120 * s, (_foot() - 186) * s))
	return r.grow(16).has_point(wp)


func _P(px: float, py: float) -> Vector2:
	var s := _s()
	return Vector2((px - CX) * s * facing, (py - _foot()) * s)


func _draw() -> void:
	var s := _s()
	var steel := Color("9aa1aa")
	var steel_d := Color("5d6470")
	var lw := 3.0 * s / 0.5
	# pegangan (saat diparkir; saat didorong menyatu dengan tangan di sprite)
	draw_line(_P(96, 186), _P(138, 188), steel_d, lw * 1.6)
	draw_line(_P(96, 186), _P(138, 188), steel, lw)
	for px in POSTS:
		var top := 186.0 if px < 100 else 196.0
		draw_line(_P(px, top), _P(px, 318), steel_d, lw * 1.6)
		draw_line(_P(px, top), _P(px, 318), steel, lw)
	draw_line(_P(138, 188), _P(193, 196), steel, lw)
	var items: Array = g.cart_list(owner_n) if g and owner_n else []
	var k := 0
	for si in 3:
		var y: float = SHELVES[si]
		for slot in 3:
			if k >= items.size(): break
			var cx: float = 113.0 + slot * 31.0
			var a := _P(cx - 15.0, y - 30.0)
			var b := _P(cx + 15.0, y)
			draw_texture_rect(Spr.icon(items[k], 64), Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs()), false)
			k += 1
		var r0 := _P(94, y)
		var r1 := _P(197, y + 7)
		var rr := Rect2(Vector2(minf(r0.x, r1.x), minf(r0.y, r1.y)), (r1 - r0).abs())
		draw_rect(rr, Color("c9ced3"))
		draw_rect(rr, D.C_LINE, false, 1.5)
	for px in [102.0, 188.0]:
		draw_circle(_P(px, 326), 7.0 * s / 0.5, Color("3a3a40"))
		draw_circle(_P(px, 326), 3.0 * s / 0.5, Color("8a9098"))
	# penanda: troli milikmu bisa diketuk
	if owner_n and owner_n.kind == "player" and not owner_n.is_moving():
		var tp := _P(145, 176) + Vector2(0, -6 + 4 * sin(Time.get_ticks_msec() / 250.0))
		draw_circle(tp, 15, Color("fff8e8"))
		draw_arc(tp, 15, 0, TAU, 24, D.C_LINE, 2.5)
		draw_texture_rect(Spr.icon("serve", 40), Rect2(tp - Vector2(11, 11), Vector2(22, 22)), false)
