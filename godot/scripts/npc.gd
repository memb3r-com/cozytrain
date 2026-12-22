class_name Npc
extends Node2D
## Satu karakter: penumpang, kru, pengacau atau pemain. Gerak 1 dimensi (sepanjang lorong / peron)
## lewat daftar titik `go()`, lalu duduk / tidur / bekerja.

const K := 0.86            # skala karakter di dunia (berdiri ±160 px)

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
var pivot: Node2D          # titik kaki: dipakai untuk goyang/napas/langkah
var art := ""              # peran yang punya sprite ilustrasi (assets/chars/<peran>)
var _t := 0.0
var _wave_t := 0.0
var _idle_wave := randf_range(6, 14)
var _idle_pose := "bekerja"

const ART_H := 168.0       # tinggi berdiri sprite ilustrasi di dunia
static var ART := {}
static var _art_tex := {}
static var _cloth_sh: Shader
var _cloth_mat: ShaderMaterial


static func art_role(L: Dictionary) -> String:
	if ART.is_empty():
		var f := FileAccess.open("res://assets/chars/anchors.json", FileAccess.READ)
		if f:
			ART = JSON.parse_string(f.get_as_text())
		if ART.is_empty(): ART = {"_": {}}
	if L.get("art", "") != "" and ART.has(L.art):
		return L.art
	var r: String = L.get("role", "")
	if r == "pramugari": r = "pemain"
	return r if ART.has(r) and L.get("kacau", "") == "" else ""


static func art_tex(role: String, pose: String) -> Texture2D:
	var k := role + "/" + pose
	if not _art_tex.has(k):
		var path := "res://assets/chars/%s/%s.png" % [role, pose]
		_art_tex[k] = load(path) if ResourceLoader.exists(path) else null
	return _art_tex[k]

# data permainan (diisi game.gd)
var d := {}                # penumpang: budget, legs, mood, wagon, seat, lug, req ...
var busy := false          # kru/pemain sedang mengerjakan tugas
var job := {}
var work_t := 0.0
var work_dur := 0.0
var bubble := ""           # ikon gelembung di atas kepala
var bubble_t := 0.0        # 0..1 kesabaran (untuk cincin)
var bubble_ready := false  # pesanan sudah dibuat barista/koki, tinggal diantar
var tag := ""              # label kecil (mis. kelas yang diinginkan di peron)
var tag_col := Color.WHITE
var alert := false
var fade := 1.0
var dead := false
var held := false
var air := 0.0             # tinggi loncatan
var vy := 0.0
var punch_t := 0.0         # sedang memukul
var kick_t := 0.0          # sedang menendang
var work_art := ""         # pose khusus saat bekerja (mis. "siram")
var hurt_t := 0.0          # baru kena pukul
var anim_k := 1.0          # <1 = langkah lebih cepat (lari)
var say_text := ""         # obrolan (gelembung teks)
var say_t := 0.0
var _talk: Node2D          # sedang diangkat pemain (hold & drop)
var _over: Node2D          # barang di nampan (di depan sprite)
var _rd_t := 0.0
var _ap := ""              # pose ilustrasi yang sedang tampil
static var _item_tex := {}
static var _bub_sb := StyleBoxFlat.new()
## titik di gambar pose (piksel sumber): alas barang di nampan / bawah tas yang diangkat
const TRAY := {"pemain": Vector2(121, 131), "pramugara": Vector2(111, 121)}
const BAG_HOLD := {"pemain": Vector2(136, 132)}


func setup(p_game, p_kind: String, look: Dictionary, p_name := "") -> void:
	g = p_game
	kind = p_kind
	L = look
	nm = p_name
	pivot = Node2D.new()
	add_child(pivot)
	spr = Sprite2D.new()
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pivot.add_child(spr)
	# lapisan di depan sprite: barang pesanan di atas nampan
	_over = Node2D.new()
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pivot.add_child(_over)
	_over.draw.connect(_draw_over)
	art = art_role(L)
	_refresh()


func _art_pose() -> String:
	if kick_t > 0 and ART[art].has("tendang"): return "tendang"
	if punch_t > 0 and ART[art].has("pukul"): return "pukul"
	if punch_t > 0 and ART[art].has("marah"): return "marah"
	if hurt_t > 0 and pose in ["stand", "walk"]: return "marah" if ART[art].has("marah") else "datar"
	if air > 0 and pose in ["stand", "walk"]: return "loncat" if ART[art].has("loncat") else "jalan1"
	if _wave_t > 0 and pose == "stand": return _idle_pose
	match pose:
		"walk":
			# pelayan berilustrasi troli: dorong troli (2 frame)
			if _pushes_trolley():
				return "dorongb" if _frame % 2 == 1 and ART[art].has("dorongb") else "dorong"
			# lari: pose lari <-> kaki rapat, dengan sedikit pantulan badan
			if anim_k < 0.9 and ART[art].has("lari"):
				if kind == "kacau": return "lari"     # kabur: pose lari + pantulan badan
				return "lari" if _frame % 2 == 0 else ("jalan1b" if ART[art].has("jalan1b") else "lari")
			# siklus langkah tanpa melambai: jalan1 (kaki terbuka) <-> jalan1b (kaki rapat, tools/walk_mid.py)
			if _frame % 2 == 1 and ART[art].has("jalan1b"):
				return "jalan1b"
			return "jalan1"
		"work":
			if face == "angry": return "marah"
			if work_art != "" and ART[art].has(work_art): return work_art
			var jt: String = job.get("t", "")
			if jt == "greet" and ART[art].has("jalan2"): return "jalan2"      # melambai menyapa
			if jt in ["guide", "call"] and ART[art].has("arah"): return "arah"
			# ngobrol: gerakan tangan menjelaskan (bukan pose memegang nampan)
			if jt == "chat":
				if ART[art].has("arah"): return "arah"
				return "datar" if ART[art].has("datar") else "diam"
			if jt == "req" and is_instance_valid(job.get("o")):
				var rq: String = job.o.d.get("req", "")
				# mengangkat koper ke rak: tas milik penumpang itu yang digambar (angkat_kosong + tas)
				if rq == "koper":
					if ART[art].has("angkat_kosong") and job.o.d.get("bag", "") != "": return "angkat_kosong"
					if ART[art].has("angkat"): return "angkat"
				# menyajikan: nampan kosong + barang pesanan di atasnya
				elif D.ITEMS.has(rq) and D.ITEMS[rq].get("kind", "") in ["minum", "camilan", "makan"] and ART[art].has("bekerja_kosong"):
					return "bekerja_kosong"
			return "bekerja"
		"sit": return "duduk"
		"lie": return "tidur"
	if face == "angry": return "marah"
	if _holds_trolley(): return "dorong"        # berdiri memegang pegangan troli
	if face == "neutral": return "datar"
	return "diam"


func _holds_trolley() -> bool:
	if art == "" or not ART[art].has("dorong") or g == null:
		return false
	var t = g.trolley_of(self)
	return t != null and t.holding()


func _pushes_trolley() -> bool:
	return art != "" and ART[art].has("dorong") and g != null and g.is_server(self) and g.carrying(self)


const CREW_K := 1.2          # skala orang berdiri (penumpang duduk tetap 1.0)


func _art_scale() -> float:
	# berdiri/berjalan: semua orang (kru, penumpang, pengacau) seukuran kru;
	# duduk/rebahan: semua seukuran penumpang yang duduk
	return ART_H / float(ART[art]["diam"]["h"]) * (1.0 if pose in ["sit", "lie"] else CREW_K)


func _refresh() -> void:
	if art != "":
		var ap := _art_pose()
		if ap != _ap: queue_redraw()
		_ap = ap
		var a: Dictionary = ART[art][ap]
		var sc := _art_scale() * (1.3 if ap == "tidur" else 1.0)
		var tex_name := ap
		if ap == "duduk" and (art.begins_with("penumpang_") or (art == "masinis" and Train.art_key(0) != "")):
			tex_name = "duduk_tanpa_kursi"     # kursi sudah ada di gambar gerbong / digambar kode
		spr.texture = art_tex(art, tex_name)
		spr.scale = Vector2(sc * facing, sc)
		spr.position = Vector2(-float(a.ax) * sc * facing, -float(a.ay) * sc)
		_apply_cloth(tex_name)
		return
	var t: Texture2D = Spr.tex(L, pose, _frame % 2, face)
	spr.texture = t
	var s := K / Spr.RES
	spr.scale = Vector2(s * facing, s)
	var b: Array = Spr.BOX[pose]
	spr.position = Vector2(b[0] * K * facing, b[1] * K)


## Warna baju beragam untuk penumpang ilustrasi (masker <pose>_mask.png dari tools/garment_masks.py).
func _apply_cloth(tex_name: String) -> void:
	var ci: int = L.get("cloth", -1)
	if ci < 0 or not art.begins_with("penumpang_"):
		spr.material = null
		return
	var m := art_tex(art, tex_name + "_mask")
	if m == null:
		spr.material = null
		return
	if _cloth_mat == null:
		if _cloth_sh == null: _cloth_sh = load("res://shaders/cloth.gdshader")
		_cloth_mat = ShaderMaterial.new()
		_cloth_mat.shader = _cloth_sh
		var c: Array = D.CLOTH[ci % D.CLOTH.size()]
		_cloth_mat.set_shader_parameter("hue", c[0])
		_cloth_mat.set_shader_parameter("sat_mul", c[1])
		_cloth_mat.set_shader_parameter("val_mul", c[2])
	_cloth_mat.set_shader_parameter("mask", m)
	spr.material = _cloth_mat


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


## dipanggil oleh scripts/talk.gd (lapisan atas)
func draw_say(c: CanvasItem) -> void:
	if say_t <= 0 or say_text == "" or g == null:
		return
	var top := _top() + pivot.position.y
	if true:
		var fnt: Font = g.font
		var fs := 22
		var tw := minf(fnt.get_string_size(say_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, 300.0)
		var lines := int(ceil(fnt.get_string_size(say_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 300.0))
		var bh := 16.0 + lines * 26.0
		var by := top - (110.0 if bubble != "" else 30.0) - bh
		var a := clampf(say_t / 0.3, 0, 1)
		var rr := Rect2(Vector2(-tw / 2 - 14, by), Vector2(tw + 28, bh))
		c.draw_colored_polygon(PackedVector2Array([Vector2(-8, by + bh - 1), Vector2(8, by + bh - 1), Vector2(0, by + bh + 14)]), Color(1, 0.98, 0.92, a))
		var sbx := StyleBoxFlat.new()
		sbx.bg_color = Color(1, 0.98, 0.92, a)
		sbx.set_corner_radius_all(16)
		sbx.border_color = Color(D.C_LINE, a)
		sbx.set_border_width_all(3)
		c.draw_style_box(sbx, rr)
		c.draw_multiline_string(fnt, Vector2(-tw / 2, by + 30), say_text, HORIZONTAL_ALIGNMENT_CENTER, tw, fs, -1, Color(D.C_TEXT, a))


func say(t: String, dur := 2.6) -> void:
	if _talk == null:
		_talk = Node2D.new()
		_talk.set_script(load("res://scripts/talk.gd"))
		_talk.n = self
		_talk.z_as_relative = false
		_talk.z_index = 60
		add_child(_talk)
	say_text = t
	say_t = dur


func _process(dt: float) -> void:
	if say_t > 0:
		say_t -= dt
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
			if _anim > 0.26 * anim_k:
				_anim = 0
				_frame = (_frame + 1) % 2
				_refresh()
	elif pose == "work" and work_dur > 0:
		work_t += dt
		if work_t >= work_dur:
			work_dur = 0
			work_art = ""
			face = "happy"
			set_pose("stand")
			var cb2 := on_done
			on_done = Callable()
			if cb2.is_valid():
				cb2.call()
	_animate(dt)
	_gap_fade(dt)
	_behind_counter()
	_fx(dt)
	# hemat: gambar ulang tiap frame hanya kalau ada yang bergerak di _draw (gelembung, loncat, diseret…)
	_rd_t -= dt
	if _rd_t <= 0 or air > 0 or bubble != "" or held or alert or kind == "player" or d.has("bag_drag") or _ap == "angkat_kosong":
		_rd_t = 0.3
		queue_redraw()
	if _over and _ap in ["bekerja_kosong"]: _over.queue_redraw()
	elif _over and _over.get_meta("on", false): _over.queue_redraw()


## Loncat, pukul & kena pukul
func jump() -> void:
	if air <= 0 and pose in ["stand", "walk"]:
		vy = 760.0
		air = 0.01
		_refresh()


func punch() -> void:
	punch_t = 0.32
	_refresh()


func kick() -> void:
	kick_t = 0.45
	_refresh()


func hurt() -> void:
	hurt_t = 0.5
	_refresh()


func _fx(dt: float) -> void:
	var was := [air > 0, punch_t > 0, hurt_t > 0, kick_t > 0]
	if air > 0:
		air += vy * dt
		vy -= 2300.0 * dt
		if air <= 0:
			air = 0
			vy = 0
	if punch_t > 0: punch_t -= dt
	if kick_t > 0: kick_t -= dt
	if hurt_t > 0: hurt_t -= dt
	if pivot:
		pivot.position.y -= air
		if punch_t > 0:
			pivot.position.x = facing * 22.0 * sin(clampf(1.0 - punch_t / 0.32, 0, 1) * PI)
		elif kick_t > 0:
			pivot.position.x = facing * 16.0 * sin(clampf(1.0 - kick_t / 0.45, 0, 1) * PI)
		elif pose == "walk" and anim_k < 0.9:
			pivot.position.y -= 7.0 if _frame % 2 == 0 else 0.0
		elif hurt_t > 0:
			pivot.position.x = 5.0 * sin(hurt_t * 70.0)
		else:
			pivot.position.x = 0.0
	if was != [air > 0, punch_t > 0, hurt_t > 0, kick_t > 0]:
		_refresh()


## Barista & koki berdiri di balik konter Gerbong Makan (kakinya tertutup konter).
func _behind_counter() -> void:
	if kind != "crew" or g == null or not g.STATION_CREW.has(d.get("role", "")):
		return
	var wi: int = g.station_wagon(d.role)
	if wi < 0 or Train.kind_of(g.S.wagons[wi - 1]) != "makan":
		return
	var cx := Train.counter_x(wi)
	if position.x > cx.x and position.x < cx.y:
		pivot.position.y += Train.counter_floor_y(wi) - position.y
		z_index = 1
	else:
		z_index = 3


## Saat berjalan melewati sambungan antargerbong, karakter memudar (seolah lewat pintu/bordes).
func _gap_fade(dt: float) -> void:
	var tgt := 1.0
	if g and is_moving() and position.y < D.CAR_BOT and position.y > D.CAR_TOP and not held:
		var n: int = g.S.wagons.size()
		var x := position.x
		for i in n:
			var a: float = Train.car_x(i) + Train.car_w(i)    # ujung gerbong i
			var b: float = Train.car_x(i + 1)                 # awal gerbong berikutnya
			var d := 0.0
			if x > a and x < b: d = 1.0
			else: d = 1.0 - clampf(minf(absf(x - a), absf(x - b)) / 70.0, 0.0, 1.0)
			tgt = minf(tgt, 1.0 - 0.8 * d)
	pivot.modulate.a = move_toward(pivot.modulate.a, tgt, dt * 4.0) if tgt > pivot.modulate.a else tgt


func _animate(dt: float) -> void:
	_t += dt
	var hs := 1.12 if held else 1.0
	scale = scale.lerp(Vector2(hs, hs), clampf(dt * 14.0, 0, 1))
	if held:
		pivot.position = Vector2(0, -26 + 4 * sin(_t * 6.0))
		pivot.rotation = 0.05 * sin(_t * 5.0)
		return
	if art == "":
		pivot.position = Vector2.ZERO
		pivot.rotation = 0
		pivot.scale = Vector2.ONE
		return
	match pose:
		"walk":
			# jalan: hanya bergantian gambar jalan1 <-> jalan2, tanpa goyang/loncat
			pivot.position = Vector2.ZERO
			pivot.rotation = 0
			pivot.scale = Vector2.ONE
			pivot.scale = Vector2.ONE
		"work":
			pivot.position.y = -2.0 * absf(sin(_t * 5.0))
			pivot.rotation = 0.03 * sin(_t * 6.0) * facing
			pivot.scale = Vector2(1, 1.0 + 0.01 * sin(_t * 6.0))
		"lie":
			pivot.position = Vector2.ZERO
			pivot.rotation = 0
			pivot.scale = Vector2(1, 1.0 + 0.02 * sin(_t * 1.8))
		_:
			pivot.position.y = 0
			pivot.rotation = 0
			pivot.scale = Vector2(1, 1.0 + 0.012 * sin(_t * 2.4))
	# kru yang menganggur sesekali melambai; penumpang di peron melambai / memanggil petugas
	if (kind == "crew" or kind == "player" or (kind == "pass" and d.get("state", "") == "plat")) and pose == "stand" and path.is_empty() and not busy and face != "angry":
		_idle_wave -= dt
		if _idle_wave <= 0 and _wave_t <= 0:
			_wave_t = 1.4 if kind == "crew" else 1.8
			_idle_pose = "jalan2" if (kind == "crew" or randf() < 0.6) else "bekerja"
			if kind != "pass" and art != "" and ART[art].has("arah") and (g.S.phase == "stop" or randf() < 0.5):
				_idle_pose = "arah"         # menunjukkan arah / mempersilakan penumpang
			_idle_wave = randf_range(14, 28) if kind == "crew" else randf_range(8, 16)
			_refresh()
	if _wave_t > 0:
		_wave_t -= dt
		if _wave_t <= 0 or pose != "stand":
			_wave_t = 0
			_refresh()


func _top() -> float:
	if art != "":
		var ap := _art_pose()
		return -float(ART[art][ap]["ay"]) * _art_scale() * (1.3 if ap == "tidur" else 1.0) - 6.0
	var top := -186.0 * K
	if pose == "sit": top = -112.0 * K
	if pose == "lie": top = -58.0
	if L.get("age", "") == "kid" and pose != "lie": top *= 0.8
	return top


func _draw() -> void:
	var top := _top()
	_draw_bag()
	# hati kesabaran (ala Diner Dash) untuk penumpang yang duduk
	if kind == "pass" and d.get("state", "") == "seated" and g and d.get("req", "") == "":
		var hn := int(ceil(float(d.get("mood", 60)) / 20.0))
		for k in 5:
			var hc := Vector2((k - 2) * 17.0, top - 12.0)
			var col := Color("e0614a") if k < hn else Color(1, 1, 1, 0.55)
			draw_circle(hc + Vector2(-3.5, 0), 4.6, col)
			draw_circle(hc + Vector2(3.5, 0), 4.6, col)
			draw_colored_polygon(PackedVector2Array([hc + Vector2(-8, 1.5), hc + Vector2(8, 1.5), hc + Vector2(0, 10)]), col)
	if held:
		draw_set_transform(Vector2(0, 2), 0, Vector2(1, 0.28))
		draw_circle(Vector2.ZERO, 46, Color(0, 0, 0, 0.22))
		draw_set_transform(Vector2.ZERO)
	if bubble != "":
		var c := Vector2(10 * facing, top - 38)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 22), c + Vector2(8, 22), c + Vector2(-6 * facing, 40)]), Color.WHITE)
		var sb := _bub_sb
		sb.bg_color = Color.WHITE
		sb.set_corner_radius_all(18)
		sb.border_color = Color("4f9a4a") if bubble_ready else D.C_LINE
		sb.set_border_width_all(5 if bubble_ready else 3)
		draw_style_box(sb, Rect2(c - Vector2(34, 26), Vector2(68, 52)))
		if bubble_ready:
			draw_circle(c + Vector2(30, -22), 11, Color("5fa36a"))
			draw_polyline(PackedVector2Array([c + Vector2(24, -22), c + Vector2(29, -17), c + Vector2(36, -27)]), Color.WHITE, 3)
		if bubble_t > 0:
			var col := Color("8cc084").lerp(D.C_RED, bubble_t)
			draw_line(c + Vector2(-26, 30), c + Vector2(-26 + 52 * (1.0 - bubble_t), 30), col, 5)
		var ic := Spr.icon(bubble, 44)
		draw_texture(ic, c - Vector2(22, 22))
	if alert:
		var a := Spr.icon("alert", 50)
		var bob := sin(Time.get_ticks_msec() / 160.0) * 5
		draw_texture(a, Vector2(-25, top - 56 + bob))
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
		var c2 := Vector2(40 * facing, top + 20)
		draw_circle(c2, 18, Color(1, 1, 1, 0.9))
		draw_arc(c2, 16, -PI / 2, -PI / 2 + TAU * clampf(work_t / work_dur, 0, 1), 24, Color("5fa36a"), 6, true)
	pass
	if kind == "player":
		draw_colored_polygon(PackedVector2Array([Vector2(-12, top - 4), Vector2(12, top - 4), Vector2(0, top + 12)]), D.C_YELLOW)


static var _bag_tex := {}


## Koper / tas penumpang: ditarik di belakang saat berjalan, diletakkan di lantai saat duduk.
## Kotak koper di lantai (lokal), untuk tahan & lepas ke rak.
func bag_rect() -> Rect2:
	var b: String = d.get("bag", "")
	if b == "" or not _bag_tex.has(b) or _bag_tex[b] == null:
		return Rect2()
	var t: Texture2D = _bag_tex[b]
	var h: float = D.BAG_H.get(b, 44.0)
	var w := h * t.get_width() / float(t.get_height())
	var foot := (D.FLOOR_Y - position.y) if position.y < D.FLOOR_Y else 0.0
	return Rect2(-facing * 46.0 - w / 2, foot - h, w, h)


## titik piksel pose → koordinat lokal pivot
func _pose_pt(p: Vector2) -> Vector2:
	var sc := spr.scale.y
	return spr.position + Vector2(p.x * sc * facing, p.y * sc)


func _draw_over() -> void:
	_over.set_meta("on", _ap == "bekerja_kosong")
	if _ap != "bekerja_kosong" or not is_instance_valid(job.get("o")):
		return
	var it: String = job.o.d.get("req", "")
	var t := item_tex(it)
	if t == null or not TRAY.has(art):
		return
	var base := _pose_pt(TRAY[art])
	var hh := 30.0
	var ww := hh * t.get_width() / float(t.get_height())
	_over.draw_texture_rect(t, Rect2(base.x - ww / 2, base.y - hh + 4, ww, hh), false)


static func item_tex(it: String) -> Texture2D:
	if not _item_tex.has(it):
		var p := "res://assets/items/%s.png" % it
		_item_tex[it] = load(p) if ResourceLoader.exists(p) else null
	return _item_tex[it]


## tas penumpang yang sedang diangkat pramugari (digambar di belakang tangannya)
func _draw_lift_bag() -> void:
	if _ap != "angkat_kosong" or not is_instance_valid(job.get("o")) or not BAG_HOLD.has(art):
		return
	var o: Npc = job.o
	var b: String = o.d.get("bag", "")
	if b == "": return
	if not _bag_tex.has(b):
		_bag_tex[b] = load("res://assets/bags/%s.png" % b)
	var t: Texture2D = _bag_tex[b]
	if t == null: return
	o.d.lift_ms = Time.get_ticks_msec()
	var base := pivot.position + _pose_pt(BAG_HOLD[art])
	var hh: float = D.BAG_H.get(b, 60.0)
	var ww := hh * t.get_width() / float(t.get_height())
	draw_set_transform(base, 0.28 * facing, Vector2.ONE)
	draw_texture_rect(t, Rect2(-ww / 2, -hh, ww, hh), false)
	draw_set_transform(Vector2.ZERO)


func _draw_bag() -> void:
	_draw_lift_bag()
	var b: String = d.get("bag", "")
	if b == "" or kind != "pass" or held:
		return
	# sedang diangkat pramugari: tasnya ikut di tangan pramugari
	if Time.get_ticks_msec() - int(d.get("lift_ms", -99999)) < 250:
		return
	if pose == "lie" and not d.get("bag_up", false):
		return
	if not _bag_tex.has(b):
		_bag_tex[b] = load("res://assets/bags/%s.png" % b)
	var t: Texture2D = _bag_tex[b]
	if t == null:
		return
	var h: float = D.BAG_H.get(b, 44.0)
	var w := h * t.get_width() / float(t.get_height())
	var suit := b.begins_with("koper")
	var foot := 0.0
	var x := 0.0
	if pose == "sit":
		foot = (D.FLOOR_Y - position.y) if get_parent() != null and position.y < D.FLOOR_Y else 0.0
		x = -facing * 46.0
	else:
		x = -facing * (34.0 if suit else 26.0)
		if not suit:
			foot = -54.0          # tas kecil dijinjing di samping badan
	# sedang diangkat pemain ke rak
	if d.has("bag_drag"):
		var dp: Vector2 = d.bag_drag
		draw_texture_rect(t, Rect2(dp.x - w * 0.55, dp.y - h * 0.6, w * 1.1, h * 1.1), false, Color(1, 1, 1, 0.92))
		return
	# sudah dinaikkan ke rak bagasi di atas kursinya
	if d.get("bag_up", false) and d.get("state", "") == "seated" and g:
		var rk := Train.rack(int(d.get("wi", -1)))
		if not rk.is_empty():
			var sc := minf(1.0, rk.h * 1.4 / h)
			var bw := w * sc
			var bh := h * sc
			var wx := Train.rack_x(rk, float(d.get("bag_x", position.x - facing * 20.0)), bw)
			var lp := Vector2(wx, rk.y) - position
			draw_texture_rect(t, Rect2(lp.x - bw / 2, lp.y - bh, bw, bh), false)
			return
	var r := Rect2(x - w / 2, foot - h, w, h)
	# koper menunggu dinaikkan: penanda panah naik yang berkedip, bisa ditahan & digeser ke rak
	if d.get("req", "") == "koper" and d.get("state", "") == "seated" and g:
		# tempat tujuan di papan rak di atas kursinya
		var rk2 := Train.rack(int(d.get("wi", -1)))
		if not rk2.is_empty():
			var sc2 := minf(1.0, rk2.h * 1.4 / h)
			var tx := Train.rack_x(rk2, position.x, w * sc2)
			var tr := Rect2(Vector2(tx - w * sc2 / 2, rk2.y - h * sc2) - position, Vector2(w * sc2, h * sc2))
			var al := 0.35 + 0.25 * sin(Time.get_ticks_msec() / 220.0)
			draw_rect(tr.grow(3), Color(1, 0.85, 0.3, al * 0.5), true)
			draw_rect(tr.grow(3), Color(0.95, 0.7, 0.15, al + 0.3), false, 3.0)
			draw_line(Vector2(tr.position.x - 6, tr.end.y + 2), Vector2(tr.end.x + 6, tr.end.y + 2), Color("f1c74e"), 4.0)
		var bob := 5.0 * sin(Time.get_ticks_msec() / 220.0)
		draw_rect(r.grow(4), Color(1, 0.85, 0.3, 0.35 + 0.2 * sin(Time.get_ticks_msec() / 220.0)), true)
		var tip := Vector2(r.get_center().x, r.position.y - 30 + bob)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-16, 18), tip + Vector2(-6, 18), tip + Vector2(-6, 30), tip + Vector2(6, 30), tip + Vector2(6, 18), tip + Vector2(16, 18)]), Color("f1c74e"))
		draw_polyline(PackedVector2Array([tip, tip + Vector2(-16, 18), tip + Vector2(-6, 18), tip + Vector2(-6, 30), tip + Vector2(6, 30), tip + Vector2(6, 18), tip + Vector2(16, 18), tip]), D.C_LINE, 2.5)
	if not suit and pose != "sit" and facing < 0:
		draw_texture_rect(t, r, false)
	else:
		draw_texture_rect(t, r, false)


## Troli pramugari berilustrasi: rangka digambar di belakang sprite "dorong", isi rak = isi keranjang.
func _trolley_art() -> void:
	var sp := pivot.position + spr.position
	var sx: float = spr.scale.x
	var sy: float = spr.scale.y
	var P := func(px: float, py: float) -> Vector2: return sp + Vector2(px * sx, py * sy)
	var steel := Color("9aa1aa")
	var steel_d := Color("5d6470")
	var ln := D.C_LINE
	var lw := 3.0 * absf(sy) / 0.5
	# tiang
	for px in [96.0, 165.0, 193.0]:
		draw_line(P.call(px, 186.0 if px < 100 else 196.0), P.call(px, 318.0), steel_d, lw * 1.6)
		draw_line(P.call(px, 186.0 if px < 100 else 196.0), P.call(px, 318.0), steel, lw)
	draw_line(P.call(138.0, 188.0), P.call(193.0, 196.0), steel, lw)
	# rak + isi
	var items: Array = g.cart_list(self) if g else []
	var shelves := [201.0, 251.0, 300.0]
	var k := 0
	for si in 3:
		var y: float = shelves[si]
		for slot in 3:
			if k >= items.size(): break
			var cx: float = 113.0 + slot * 31.0
			var ic := Spr.icon(items[k], 64)
			var a: Vector2 = P.call(cx - 15.0, y - 30.0)
			var b: Vector2 = P.call(cx + 15.0, y)
			draw_texture_rect(ic, Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs()), false)
			k += 1
		var r0: Vector2 = P.call(94.0, y)
		var r1: Vector2 = P.call(197.0, y + 7.0)
		var rr := Rect2(Vector2(minf(r0.x, r1.x), minf(r0.y, r1.y)), (r1 - r0).abs())
		draw_rect(rr, Color("c9ced3"))
		draw_rect(rr, ln, false, 1.5)
	# roda
	for px in [102.0, 188.0]:
		draw_circle(P.call(px, 326.0), 7.0 * absf(sy) / 0.5, Color("3a3a40"))
		draw_circle(P.call(px, 326.0), 3.0 * absf(sy) / 0.5, Color("8a9098"))


func _trolley(o: Vector2, n_items := 9) -> void:
	var w := 70.0
	var x0 := o.x - w / 2
	var ln := D.C_LINE
	draw_line(Vector2(x0, -96), Vector2(x0, -8), Color("8a9098"), 4)
	draw_line(Vector2(x0 + w, -96), Vector2(x0 + w, -8), Color("8a9098"), 4)
	for k in 3:
		var y := -96.0 + k * 40
		draw_rect(Rect2(x0 - 2, y, w + 4, 6), Color("c9ced3"))
		draw_line(Vector2(x0 - 2, y), Vector2(x0 + w + 2, y), ln, 2)
		for n in 3:
			if (2 - k) * 3 + n >= n_items: continue      # isi troli = isi keranjang
			var lst: Array = g.cart_list(self) if g else []
			var idx := (2 - k) * 3 + n
			if idx < lst.size():
				draw_texture_rect(Spr.icon(lst[idx], 64), Rect2(x0 + 2 + n * 22, y - 22, 22, 22), false)
	var hx := x0 if facing > 0 else x0 + w
	draw_line(Vector2(hx, -96), Vector2(hx - 14 * facing, -110), Color("8a9098"), 4)
	draw_circle(Vector2(x0 + 8, -4), 6, Color("3a3a40"))
	draw_circle(Vector2(x0 + w - 8, -4), 6, Color("3a3a40"))


## Kotak sentuh (koordinat lokal).
func hit(p: Vector2) -> bool:
	var lp := p - global_position
	if art != "":
		var a: Dictionary = ART[art][_art_pose()]
		var sc := _art_scale()
		return Rect2(-float(a.ax) * sc, -float(a.ay) * sc, float(a.w) * sc, float(a.h) * sc).has_point(Vector2(lp.x * facing, lp.y))
	if pose == "lie":
		return Rect2(-90, -60, 180, 70).has_point(lp)
	if pose == "sit":
		return Rect2(-30, -112 * K, 80, 150 * K).has_point(Vector2(lp.x * facing, lp.y))
	return Rect2(-32, -186 * K, 64, 190 * K).has_point(lp)


func hit_bubble(p: Vector2) -> bool:
	if bubble == "" and not alert:
		return false
	return (p - global_position - Vector2(10 * facing, _top() - 38)).length() < 50
