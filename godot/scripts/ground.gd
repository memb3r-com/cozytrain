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
		var nt: float = g.night
		var gc := Color("a8a096").lerp(Color("3a3a44"), nt * 0.7)
		draw_rect(Rect2(l, D.RAIL_Y - 30, r - l, 3000), gc)
		# kerikil
		var goff := fposmod(g.travel, 600.0)
		var gx0 := floorf(l / 600.0) * 600.0 + goff - 600
		var x := gx0
		var k := 0
		while x < r + 600:
			for n in 40:
				var sx := x + fposmod(n * 97.3 + k * 13.0, 600.0)
				var sy := D.RAIL_Y - 24 + fposmod(n * 53.7 + k * 7.0, 220.0)
				var rr := 4.0 + fposmod(n * 3.1, 6.0)
				var cc: Color = [Color("8f877d"), Color("bdb5aa"), Color("7a7268"), Color("cfc7bc")][n % 4]
				draw_circle(Vector2(sx, sy), rr, cc.lerp(Color("2a2a33"), nt * 0.6))
			x += 600
			k += 1
		# bantalan kayu
		var off := fposmod(g.travel, 64.0)
		x = floorf(l / 64.0) * 64.0 + off - 64
		while x < r:
			draw_colored_polygon(PackedVector2Array([Vector2(x, D.RAIL_Y - 8), Vector2(x + 30, D.RAIL_Y - 8), Vector2(x + 36, D.RAIL_Y + 26), Vector2(x - 4, D.RAIL_Y + 26)]), Color("7a5a40").lerp(Color("2a2420"), nt * 0.6))
			x += 64
		for ry in [D.RAIL_Y - 4.0, D.RAIL_Y + 16.0]:
			draw_rect(Rect2(l, ry, r - l, 8), Color("8a8f96"))
			draw_rect(Rect2(l, ry, r - l, 3), Color("e3e7ec"))
		var toff := fposmod(g.travel * 1.0, 410.0)
		var tx := floorf(l / 410.0) * 410.0 + toff - 410
		var j2 := 0
		while tx < r:
			var ty := D.RAIL_Y + 120 + (j2 * 53 % 5) * 30
			for b in 3:
				draw_colored_polygon(PackedVector2Array([Vector2(tx + b * 14 - 10, ty), Vector2(tx + b * 14 - 2, ty - 26 - b % 2 * 10), Vector2(tx + b * 14 + 6, ty)]), Color("8fb46a").darkened(0.5 * nt))
			tx += 410
			j2 += 1
		return
	# --- peron
	var po: float = g.plat_off
	if absf(po) > 30000:
		return
	var L: float = -300 + po
	var R: float = Train_len() + 300 + po
	var top := 920.0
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
