extends Node2D
## Troli pelayan: benda terpisah dari karakter. Ikut didorong saat pemiliknya berjalan,
## tetap diparkir di tempat saat pemiliknya menyapa, menunjuk, mengangkat koper, dll.
## Rak berisi gambar makanan & minuman sesuai isi keranjang pemiliknya.

var g
var owner_n: Npc
var facing := 1
var carried := true          # false: troli ditinggal (diparkir) di tempatnya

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


## Pemilik sedang berdiri memegang troli (pose dorong saat diam)
func holding() -> bool:
	return carried and owner_n.pose == "stand" and position.distance_to(target()) < 6 and facing == owner_n.facing


func _process(dt: float) -> void:
	if owner_n == null or not is_instance_valid(owner_n) or owner_n.dead:
		queue_free()
		return
	if get_parent() != owner_n.get_parent():
		return
	var pushing: bool = carried and owner_n.is_moving() and owner_n.pose == "walk"
	if carried and not pushing and owner_n.pose == "work" and position.distance_to(target()) < 6:
		# saat menyapa / menunjuk / mengangkat: troli digeser sedikit, diparkir di samping
		position.x += 46.0 * _s() * facing
	if pushing:
		facing = owner_n.facing
		var t := target()
		# troli tertinggal (diparkir) disusul dulu, baru didorong lagi
		position = position.lerp(t, 1.0 - exp(-14.0 * dt)) if position.distance_to(t) > 4 else t
	visible = true
	z_index = owner_n.z_index + 1
	# melewati sambungan antar gerbong: ikut agak transparan seperti karakter
	var tgt := 1.0
	var n: int = g.S.wagons.size() if g else 0
	for i in n:
		var a: float = Train.car_x(i) + Train.car_w(i)
		var b: float = Train.car_x(i + 1)
		var x := position.x
		var dd := 1.0 if (x > a and x < b) else 1.0 - clampf(minf(absf(x - a), absf(x - b)) / 90.0, 0.0, 1.0)
		tgt = minf(tgt, 1.0 - 0.8 * dd)
	modulate.a = move_toward(modulate.a, tgt, dt * 4.0) if tgt > modulate.a else tgt
	queue_redraw()


func is_pushed() -> bool:
	return carried and owner_n and owner_n.is_moving() and owner_n.pose == "walk" and position.distance_to(target()) < 12


func hit(wp: Vector2) -> bool:
	var s := _s()
	var r := Rect2(global_position + Vector2(-60 * s, (186 - _foot()) * s), Vector2(120 * s, (_foot() - 186) * s))
	return r.grow(16).has_point(wp)


func _P(px: float, py: float) -> Vector2:
	var s := _s()
	return Vector2((px - CX) * s * facing, (py - _foot()) * s)


const TEX := preload("res://assets/trolley.png")
const HANDLE := preload("res://assets/trolley_handle.png")
const TX0 := 70.0
const TY0 := 165.0
const TX1 := 205.0
const TY1 := 338.0


func _draw() -> void:
	var s := _s()
	# rangka rapi (assets/trolley.png dari tools/make_trolley.py), dicerminkan sesuai arah dorong
	var a := _P(TX0, TY0)
	var b := _P(TX1, TY1)
	var r := Rect2(Vector2(minf(a.x, b.x), a.y), Vector2(absf(b.x - a.x), b.y - a.y))
	# pegangan hanya saat diparkir; saat dipegang/didorong pegangan ada di tangan sprite pramugari
	var in_hand: bool = owner_n.art == "pemain" and (is_pushed() or holding())
	if facing < 0:
		draw_set_transform(Vector2(r.position.x * 2 + r.size.x, 0), 0, Vector2(-1, 1))
	draw_texture_rect(TEX, r, false)
	if not in_hand:
		draw_texture_rect(HANDLE, r, false)
	draw_set_transform(Vector2.ZERO)
	# isi rak: 3 barang per rak, berdiri rapi di atas nampan, ukuran seragam
	var items: Array = g.cart_list(owner_n) if g and owner_n else []
	var k := 0
	for si in 3:
		var y: float = SHELVES[si]
		for slot in 3:
			if k >= items.size(): break
			var cx: float = 117.0 + slot * 28.0
			var p0 := _P(cx - 13.0, y - 30.0)
			var p1 := _P(cx + 13.0, y + 0.5)
			draw_texture_rect(Spr.icon(items[k], 96), Rect2(Vector2(minf(p0.x, p1.x), p0.y), Vector2(absf(p1.x - p0.x), p1.y - p0.y)), false)
			k += 1
	# penanda: troli milikmu bisa diketuk
	if owner_n and owner_n.kind == "player" and (not owner_n.is_moving() or not carried):
		var tp := _P(145, 176) + Vector2(0, -6 + 4 * sin(Time.get_ticks_msec() / 250.0))
		draw_circle(tp, 15, Color("fff8e8"))
		draw_arc(tp, 15, 0, TAU, 24, D.C_LINE, 2.5)
		draw_texture_rect(Spr.icon("serve", 40), Rect2(tp - Vector2(11, 11), Vector2(22, 22)), false)
