extends Node2D
## Pintu sambungan gerbong & gelap saat lampu gerbong dimatikan, plus penanda benda interaksi.
var g


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if g == null or g.S.is_empty():
		return
	var n: int = g.S.wagons.size()
	for i in range(0, n):
		var a := Train.car_x(i) + Train.car_w(i)
		var b := Train.car_x(i + 1)
		if g.door_closed(i):
			var r := Rect2(a - 6, D.CAR_TOP + 70, b - a + 12, D.FLOOR_Y - D.CAR_TOP - 70)
			draw_rect(r, Color("a9744a"))
			draw_rect(r.grow(-6), Color("c48a58"))
			draw_rect(Rect2(r.position + Vector2(10, 30), Vector2(r.size.x - 20, 120)), Color("cfe6f2"))
			draw_rect(r, D.C_LINE, false, 4)
			draw_circle(Vector2(r.end.x - 14, r.position.y + r.size.y * 0.55), 5, Color("e8c86a"))
	# pesanan yang sudah diantar: di atas meja di depan penumpangnya
	for p in g.passengers:
		if not is_instance_valid(p) or p.d.get("tbl", "") == "" or p.d.get("state", "") != "seated":
			continue
		if float(g.S.min) > float(p.d.get("tbl_until", 0.0)):
			p.d.tbl = ""
			continue
		var s: Dictionary = g._seat_of(p)
		if s.is_empty(): continue
		var sp: Vector2 = Train.table_spot(int(p.d.wi), float(s.pos.x))
		if sp == Vector2.INF: continue
		var t: Texture2D = Npc.item_tex(p.d.tbl)
		if t == null: continue
		var hh := 26.0
		var ww := hh * t.get_width() / float(t.get_height())
		draw_texture_rect(t, Rect2(sp.x - ww / 2, sp.y - hh + 3, ww, hh), false)
	for i in range(1, n + 1):
		if g.light_off(i):
			draw_rect(Rect2(Train.car_x(i) + 20, D.CAR_TOP + 10, Train.car_w(i) - 40, D.CAR_BOT - D.CAR_TOP - 10), Color(0.06, 0.07, 0.16, 0.5))
	# penanda benda yang bisa diajak berinteraksi di dekatmu
	var it: Dictionary = g.near_interact()
	if not it.is_empty() and it.has("x"):
		var p := Vector2(it.x, it.get("y", D.FLOOR_Y - 280)) + Vector2(0, 4 * sin(Time.get_ticks_msec() / 220.0))
		draw_circle(p, 16, Color("fff8e8"))
		draw_arc(p, 16, 0, TAU, 24, D.C_LINE, 3)
		draw_circle(p, 6, Color("f1c74e"))
