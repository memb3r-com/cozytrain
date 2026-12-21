extends Node2D
## mode "rail": kerikil & rel yang bergeser saat kereta melaju.
## mode "plat": peron stasiun (muncul dari kiri saat tiba, pergi ke kanan saat berangkat).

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
		draw_rect(Rect2(l, D.RAIL_Y - 20, r - l, 3000), Color("b9a690"))
		var off := fposmod(g.travel, 70.0)
		var x := floorf(l / 70.0) * 70.0 + off - 70
		while x < r:
			draw_rect(Rect2(x, D.RAIL_Y + 2, 40, 18), Color("7a5a40"))
			x += 70
		draw_rect(Rect2(l, D.RAIL_Y - 4, r - l, 10), Color("8a8f96"))
		draw_rect(Rect2(l, D.RAIL_Y - 4, r - l, 3), Color("d8dde3"))
		var goff := fposmod(g.travel * 1.0, 37.0)
		var gx := floorf(l / 37.0) * 37.0 + goff - 37
		var k := 0
		while gx < r:
			draw_circle(Vector2(gx, D.RAIL_Y + 40 + (k % 5) * 22), 4 + (k % 3), Color("9a8a76"))
			gx += 37
			k += 1
		var toff := fposmod(g.travel * 1.0, 410.0)
		var tx := floorf(l / 410.0) * 410.0 + toff - 410
		var j := 0
		while tx < r:
			var ty := D.RAIL_Y + 120 + (j * 53 % 5) * 40
			for b in 3:
				draw_colored_polygon(PackedVector2Array([Vector2(tx + b * 14 - 10, ty), Vector2(tx + b * 14 - 2, ty - 26 - b % 2 * 10), Vector2(tx + b * 14 + 6, ty)]), Color("8fb46a").darkened(0.5 * g.night))
			tx += 410
			j += 1
		return
	# --- peron
	var po: float = g.plat_off
	if absf(po) > 30000:
		return
	var L: float = -300 + po
	var R: float = Train_len() + 300 + po
	var top := 880.0
	draw_rect(Rect2(L, top, R - L, 200), Color("d8c9b0"))
	draw_rect(Rect2(L, top, R - L, 14), Color("f6d36b"))
	for n in int((R - L) / 120.0) + 1:
		draw_line(Vector2(L + n * 120, top + 14), Vector2(L + n * 120 - 30, top + 200), Color("c9b8a0"), 3)
	draw_rect(Rect2(L, top + 200, R - L, 14), Color("a8967e"))
	draw_rect(Rect2(L, top + 214, R - L, 1600), Color("c2b39a"))
	# tiang & papan nama stasiun
	var nm: String = g.station_name()
	var n_sign := int((R - L) / 1400.0) + 1
	for s in n_sign:
		var sx := L + 500 + s * 1400
		if sx < l - 400 or sx > r + 400:
			continue
		draw_rect(Rect2(sx - 6, top + 70, 12, 150), Color("6b4f3a"))
		draw_rect(Rect2(sx + 280, top + 70, 12, 150), Color("6b4f3a"))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("2f5a7a")
		sb.set_corner_radius_all(14)
		sb.border_color = D.C_LINE
		sb.set_border_width_all(5)
		draw_style_box(sb, Rect2(sx - 30, top + 20, 350, 70))
		draw_string(g.font_b, Vector2(sx - 10, top + 68), nm, HORIZONTAL_ALIGNMENT_CENTER, 310, 34, Color.WHITE)
		# bangku
		var bx := sx + 600
		draw_rect(Rect2(bx, top + 120, 180, 18), Color("b9835a"))
		draw_rect(Rect2(bx + 10, top + 138, 12, 50), Color("6b4f3a"))
		draw_rect(Rect2(bx + 158, top + 138, 12, 50), Color("6b4f3a"))
		draw_circle(Vector2(bx + 260, top + 150), 34, Color("6a9a5a"))
		draw_rect(Rect2(bx + 240, top + 160, 40, 40), Color("c9965a"))


func Train_len() -> float:
	return Train.train_len(g.S.wagons.size())
