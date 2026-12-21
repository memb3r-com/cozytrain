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


func _draw() -> void:
	if g == null:
		return
	var sz := get_viewport_rect().size
	var m: float = g.S.min
	var sky := _sky(m)
	var nt: float = g.night
	# gradasi langit
	var cols := PackedColorArray([sky[0], sky[0], sky[1], sky[1]])
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(0, sz.y)]), cols)
	var horizon: float = g.world_to_screen(Vector2(0, 560)).y
	# bintang
	if nt > 0.3:
		for k in 60:
			var sx := fposmod(k * 173.7 + g.travel * 0.002, sz.x)
			var sy := fposmod(k * 91.3, maxf(horizon, 50))
			draw_circle(Vector2(sx, sy), 1.5 + (k % 3), Color(1, 1, 0.9, (nt - 0.3) * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 500.0 + k))))
	# matahari / bulan melintas
	var h := m / 60.0
	var sun_t := clampf((h - 6.0) / 12.0, 0, 1)
	if h >= 5.5 and h <= 18.5:
		var p := Vector2(sz.x * (0.1 + 0.8 * sun_t), horizon - sin(sun_t * PI) * (horizon * 0.75) + 40)
		draw_circle(p, 70, Color(1, 0.95, 0.7, 0.25))
		draw_circle(p, 46, Color("fff1a8"))
	else:
		var mt := fposmod(h - 18.5, 24.0) / 11.0
		var p2 := Vector2(sz.x * (0.1 + 0.8 * mt), horizon - sin(mt * PI) * (horizon * 0.7) + 40)
		draw_circle(p2, 40, Color("f6eec8"))
		draw_circle(p2 + Vector2(16, -10), 34, sky[0].lerp(sky[1], 0.2))
	# awan
	var tv: float = g.travel
	var camx: float = g.cam.position.x
	for k in 7:
		var cx := fposmod(k * 420.0 + tv * 0.03 + Time.get_ticks_msec() * 0.004 - camx * 0.02, sz.x + 600) - 300
		var cy := 80.0 + (k % 3) * 70
		var cc := Color(1, 1, 1, 0.85).lerp(Color(0.55, 0.6, 0.8, 0.6), nt)
		for b in 4:
			draw_circle(Vector2(cx + b * 50, cy + (b % 2) * 12), 40 + (b % 2) * 14, cc)
	# gunung jauh
	_layer(sz, horizon - 40, 0.05, 160, 900.0, Color("9bb8d0").lerp(Color("2a3558"), nt), 11)
	# bukit
	_layer(sz, horizon + 30, 0.18, 110, 620.0, Color("9fcf8a").lerp(Color("2f4a4a"), nt), 5)
	# kebun teh / pepohonan & tiang listrik dekat
	var near_y := horizon + 120
	var off := fposmod(tv * 0.55 - camx * 0.3, 260.0)
	draw_rect(Rect2(0, near_y, sz.x, sz.y - near_y), Color("86bf6e").lerp(Color("24403a"), nt))
	var tc := Color("5f9e58").lerp(Color("1d3330"), nt)
	for k in int(sz.x / 260.0) + 3:
		var x := k * 260.0 + off - 260
		draw_circle(Vector2(x, near_y - 30), 56, tc)
		draw_circle(Vector2(x + 50, near_y - 10), 44, tc.lightened(0.08))
		draw_rect(Rect2(x - 6, near_y - 10, 12, 40), Color("7a5a3a").lerp(Color("2a2420"), nt))
	var poff := fposmod(tv * 0.8 - camx * 0.5, 700.0)
	for k in int(sz.x / 700.0) + 3:
		var px := k * 700.0 + poff - 700
		draw_line(Vector2(px, near_y - 170), Vector2(px, near_y + 40), Color("8a6a4a").lerp(Color("2a2420"), nt), 8)
		draw_line(Vector2(px - 30, near_y - 150), Vector2(px + 30, near_y - 150), Color("8a6a4a").lerp(Color("2a2420"), nt), 6)
		draw_line(Vector2(px, near_y - 150), Vector2(px + 700, near_y - 150), Color(0.2, 0.15, 0.1, 0.4), 2)


func _layer(sz: Vector2, base: float, fac: float, amp: float, period: float, c: Color, seed: int) -> void:
	var tv: float = g.travel
	var camx: float = g.cam.position.x
	var off := tv * fac - camx * fac * 0.3
	var pts := PackedVector2Array()
	pts.append(Vector2(0, sz.y))
	var n := 48
	for k in n + 1:
		var x := sz.x * k / float(n)
		var u := (x - off) / period
		var y := base - amp * (0.55 + 0.3 * sin(u * TAU + seed) + 0.15 * sin(u * TAU * 2.7 + seed * 2))
		pts.append(Vector2(x, y))
	pts.append(Vector2(sz.x, sz.y))
	draw_colored_polygon(pts, c)
