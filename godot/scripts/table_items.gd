extends Node2D
## Pesanan yang sudah diantar, di atas meja depan penumpangnya. Digambar tepat di atas gambar
## gerbong tapi di BELAKANG semua karakter (z 0), jadi tidak menembus badan orang.
var g


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if g == null or g.S.is_empty():
		return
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
