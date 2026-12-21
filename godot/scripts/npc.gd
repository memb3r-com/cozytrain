class_name Npc
extends Node2D
## Satu karakter: penumpang, kru, pengacau atau pemain. Gerak 1 dimensi (sepanjang lorong / peron)
## lewat daftar titik `go()`, lalu duduk / tidur / bekerja.

const K := 0.86            # skala karakter di dunia

var g
var kind := "pass"         # pass | crew | kacau | player
var L := {}                # penampilan
var nm := ""
var pose := "stand"
var face := "happy"
var facing := 1
var path: Array = []
var on_done := Callable()
var speed_mul := 1.0
var _anim := 0.0
var _frame := 0
var spr: Sprite2D

# data permainan (diisi game.gd)
var d := {}                # penumpang: budget, legs, mood, wagon, seat, lug, req ...
var busy := false          # kru/pemain sedang mengerjakan tugas
var job := {}
var work_t := 0.0
var work_dur := 0.0
var bubble := ""           # ikon gelembung di atas kepala
var bubble_t := 0.0        # 0..1 kesabaran (untuk cincin)
var tag := ""              # label kecil (mis. kelas yang diinginkan di peron)
var tag_col := Color.WHITE
var alert := false
var fade := 1.0
var dead := false


func setup(p_game, p_kind: String, look: Dictionary, p_name := "") -> void:
	g = p_game
	kind = p_kind
	L = look
	nm = p_name
	spr = Sprite2D.new()
	spr.centered = false
	add_child(spr)
	_refresh()


func _refresh() -> void:
	var t: Texture2D = Spr.tex(L, pose, _frame, face)
	spr.texture = t
	var s := K / Spr.RES
	spr.scale = Vector2(s * facing, s)
	var w := t.get_width() * s
	var h := t.get_height() * s
	if pose == "lie":
		# viewBox -95..95, -75..5 → titik (0,0) = kasur
		spr.position = Vector2(-95 * K * facing, -75 * K)
	else:
		spr.position = Vector2(-60 * K * facing, -190 * K)
	var _u := Vector2(w, h)


func set_pose(p: String, f := "") -> void:
	if f != "":
		face = f
	if p != pose or f != "":
		pose = p
		_refresh()


func set_face(f: String) -> void:
	if f != face:
		face = f
		_refresh()


func go(pts: Array, done := Callable()) -> void:
	path = pts.duplicate()
	on_done = done
	if not path.is_empty():
		set_pose("walk")


func is_moving() -> bool:
	return not path.is_empty()


func work(dur: float, done: Callable) -> void:
	work_t = 0.0
	work_dur = dur
	on_done = done
	path.clear()
	set_pose("work")


func _process(dt: float) -> void:
	var sp: float = g.speed if g else 1.0
	dt *= sp
	if fade < 1.0 and dead:
		fade -= dt * 1.5
		modulate.a = maxf(fade, 0)
		if fade <= 0:
			queue_free()
			return
	if not path.is_empty():
		var tgt: Vector2 = path[0]
		var dv := tgt - position
		var step := D.WALK * speed_mul * dt
		if absf(dv.y) > 2 and absf(dv.x) < 2:
			step *= 1.6
		if dv.length() <= step:
			position = tgt
			path.pop_front()
			if path.is_empty():
				set_pose("stand")
				var cb := on_done
				on_done = Callable()
				if cb.is_valid():
					cb.call()
		else:
			position += dv.normalized() * step
			if absf(dv.x) > 1:
				var nf := 1 if dv.x > 0 else -1
				if nf != facing:
					facing = nf
					_refresh()
			_anim += dt
			if _anim > 0.18:
				_anim = 0
				_frame = 1 - _frame
				_refresh()
	elif pose == "work" and work_dur > 0:
		work_t += dt
		if work_t >= work_dur:
			work_dur = 0
			set_pose("stand")
			var cb2 := on_done
			on_done = Callable()
			if cb2.is_valid():
				cb2.call()
	queue_redraw()


func _draw() -> void:
	var top := -200.0 * K if pose != "lie" else -80.0
	if pose == "sit":
		top = -205.0 * K
	if L.get("age", "") == "kid":
		top += 30
	if bubble != "":
		var c := Vector2(0, top - 46)
		draw_circle(c + Vector2(0, 30), 9, Color.WHITE)
		draw_circle(c, 40, Color.WHITE)
		draw_arc(c, 40, 0, TAU, 32, D.C_LINE, 4, true)
		if bubble_t > 0:
			var col := Color("8cc084").lerp(D.C_RED, bubble_t)
			draw_arc(c, 46, -PI / 2, -PI / 2 + TAU * (1.0 - bubble_t), 32, col, 6, true)
		var ic := Spr.icon(bubble, 52)
		draw_texture(ic, c - Vector2(26, 26))
	if alert:
		var a := Spr.icon("alert", 50)
		var bob := sin(Time.get_ticks_msec() / 160.0) * 5
		draw_texture(a, Vector2(-25, top - 60 + bob))
	if tag != "" and g:
		var f: Font = g.font
		var w := f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 24
		var r := Rect2(-w / 2, top - 36, w, 34)
		var sb := StyleBoxFlat.new()
		sb.bg_color = tag_col
		sb.set_corner_radius_all(14)
		sb.border_color = D.C_LINE
		sb.set_border_width_all(3)
		draw_style_box(sb, r)
		draw_string(f, Vector2(-w / 2 + 12, top - 10), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, D.C_TEXT)
	if pose == "work" and work_dur > 0:
		var c2 := Vector2(46, top + 30)
		draw_circle(c2, 18, Color(1, 1, 1, 0.9))
		draw_arc(c2, 16, -PI / 2, -PI / 2 + TAU * clampf(work_t / work_dur, 0, 1), 24, Color("5fa36a"), 6, true)
	if kind == "player":
		draw_colored_polygon(PackedVector2Array([Vector2(-12, top - 4), Vector2(12, top - 4), Vector2(0, top + 12)]), D.C_YELLOW)


## Kotak sentuh (koordinat lokal).
func hit(p: Vector2) -> bool:
	var lp := p - global_position
	if pose == "lie":
		return Rect2(-90, -70, 180, 80).has_point(lp)
	return Rect2(-46, -190 * K, 92, 190 * K).has_point(lp)


func hit_bubble(p: Vector2) -> bool:
	if bubble == "" and not alert:
		return false
	var top := -200.0 * K if pose != "lie" else -80.0
	if pose == "sit": top = -205.0 * K
	return (p - global_position - Vector2(0, top - 46)).length() < 56
