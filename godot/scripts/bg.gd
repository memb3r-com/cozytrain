extends Control
## Langit, matahari/bulan, awan & pemandangan berlapis (parallax) yang bergerak saat kereta melaju.
## Dipasang di CanvasLayer paling belakang supaya terlihat menembus jendela gerbong.

var g


func _process(_dt: float) -> void:
	queue_redraw()


func _sky(m: float) -> Array:
	# [atas, bawah] menurut jam
	var day := [Color("7fc3ec"), Color("d6f0fa")]
	var dusk := [Color("e98a6a"), Color("f6d39a")]
	var night := [Color("1c2448"), Color("3b4a7a")]
	var h := m / 60.0
	if h >= 7 and h < 16.5:
		return day
	if h >= 16.5 and h < 18:
		var t := (h - 16.5) / 1.5
		return [day[0].lerp(dusk[0], t), day[1].lerp(dusk[1], t)]
	if h >= 18 and h < 19.5:
		var t2 := (h - 18) / 1.5
		return [dusk[0].lerp(night[0], t2), dusk[1].lerp(night[1], t2)]
	if h >= 5 and h < 7:
		var t3 := (h - 5) / 2.0
		return [night[0].lerp(day[0], t3), night[1].lerp(dusk[1].lerp(day[1], t3), t3)]
	return night


const LAND := preload("res://assets/bg/pemandangan.png")
const SC := 2.0                 # 1 px gambar = 2 satuan dunia
const PERIOD := 1493.0 * 2.0    # pola cermin: gambar asli lalu kebalikannya
const LAND_BOTTOM := D.RAIL_Y - 4.0 - (543.0 - 488.0) * SC   # sambung dengan strip rel (assets/bg/rel.png)


func _tint(m: float) -> Color:
	var h := m / 60.0
	var day := Color.WHITE
	var dusk := Color(1.0, 0.82, 0.72)
	var night := Color(0.34, 0.4, 0.62)
	if h >= 7 and h < 16.5: return day
	if h >= 16.5 and h < 18: return day.lerp(dusk, (h - 16.5) / 1.5)
	if h >= 18 and h < 19.5: return dusk.lerp(night, (h - 18) / 1.5)
	if h >= 5 and h < 7: return night.lerp(day, (h - 5) / 2.0)
	return night


func _draw() -> void:
	if g == null:
		return
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	var sz := get_viewport_rect().size
	var m: float = g.S.min
	var nt: float = g.night
	var z: float = g.cam.zoom.x
	var tint := _tint(m)
	# pemandangan ilustrasi: selalu memenuhi lebar layar (PC, tablet, HP), bergeser pelan (parallax)
	var s := SC * z
	var bottom: float = g.world_to_screen(Vector2(0, LAND_BOTTOM)).y + 2.0
	var top := bottom - 492.0 * s
	var camx: float = g.cam.position.x
	var src_w := sz.x / s
	var src_l := fposmod((camx * 0.6 - float(g.vtravel) * 0.25) / SC - src_w / 2.0, PERIOD)
	if top > 0:
		# langit di atas gambar: tarik baris paling atas gambar supaya menyambung mulus
		draw_texture_rect_region(LAND, Rect2(0, 0, sz.x, top + 1), Rect2(src_l, 0, src_w, 1), tint)
	draw_texture_rect_region(LAND, Rect2(0, top, sz.x, bottom - top), Rect2(src_l, 0, src_w, 492), tint)
	if bottom < sz.y:
		draw_rect(Rect2(0, bottom, sz.x, sz.y - bottom), Color("8fa05a") * tint)
	var horizon := top + 200.0 * s
	# bintang
	if nt > 0.3:
		for k in 60:
			var sx := fposmod(k * 173.7 + g.vtravel * 0.002, sz.x)
			var sy := fposmod(k * 91.3, maxf(horizon, 50))
			draw_circle(Vector2(sx, sy), 1.5 + (k % 3), Color(1, 1, 0.9, (nt - 0.3) * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 500.0 + k))))
	# bulan di malam hari (siang hari matahari sudah ada di gambar)
	var h := m / 60.0
	if h < 5.5 or h > 18.5:
		var mt := fposmod(h - 18.5, 24.0) / 11.0
		var p2 := Vector2(sz.x * (0.1 + 0.8 * mt), maxf(horizon, 200) - sin(mt * PI) * (maxf(horizon, 200) * 0.7) + 40)
		draw_circle(p2, 70, Color(1, 1, 0.85, 0.12 * nt))
		draw_circle(p2, 40, Color("f6eec8"))
		draw_circle(p2 + Vector2(16, -10), 34, Color(0.42, 0.5, 0.78).lerp(Color("1c2448"), 0.5))
