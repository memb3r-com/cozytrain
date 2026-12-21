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
		var src_l := fposmod((l - float(g.travel)) / sc, 1493.0 * 2.0)
		draw_texture_rect_region(RAIL, Rect2(l, y0, r - l, hh), Rect2(src_l, 0, (r - l) / sc, 152))
		draw_rect(Rect2(l, y0 + hh - 2, r - l, 3000), Color("8f9e5a"))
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
