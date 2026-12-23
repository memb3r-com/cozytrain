extends CanvasLayer
## HUD (rating, level, jam & rute, uang, diamond), tombol bawah, panel menu, toast & popup.

var g
var theme_ui: Theme
var root: Control
var lb_rating: Label
var lb_lv: Label
var bar_xp: ProgressBar
var lb_time: Label
var ic_time: TextureRect
var lb_status: Label
var lb_banner: Label
var pill_banner: PanelContainer
var lb_money: Label
var lb_dia: Label
var route_box: HBoxContainer
var btn_speed: Button
var nav := {}
var nav_badge := {}
var toast_box: VBoxContainer
var sheet: Control = null
var sheet_kind := ""
var sheet_arg := 0
var sheet_tab := "kru"
var _banner_t := 0.0
var _portraits := {}
var joy_ctl: Control
var act_btn: Button
var menu_btn: Button
var run_held := false
var punch_btn: Button
var act_icon: TextureRect
var act_lbl: Label
var kick_btn: Button
var sheet_sc: ScrollContainer
var _sdrag := false
var _sdrag_y := 0.0
var _sdrag_moved := 0.0
var tray: Control
var tray_ghost: TextureRect
const TrayCard := preload("res://scripts/tray_card.gd")
var _act_t := 0.0
const JoyDraw := preload("res://scripts/joystick.gd")
const DecorUi := preload("res://scripts/decor_ui.gd")
var decor: Control = null


## Di iPhone landscape layar dipakai penuh (viewport-fit=cover), jadi HUD digeser menjauhi notch.
func _apply_safe_area() -> void:
	if not OS.has_feature("web"):
		return
	var js := "(function(){var d=document.createElement('div');d.style.cssText='position:fixed;left:0;top:0;padding-left:env(safe-area-inset-left);padding-right:env(safe-area-inset-right);padding-bottom:env(safe-area-inset-bottom);padding-top:env(safe-area-inset-top);visibility:hidden';document.body.appendChild(d);var s=getComputedStyle(d);var r=[parseFloat(s.paddingLeft)||0,parseFloat(s.paddingRight)||0,parseFloat(s.paddingBottom)||0,window.innerWidth,parseFloat(s.paddingTop)||0,window.innerHeight];d.remove();return r.join(',');})()"
	var r = JavaScriptBridge.eval(js, true)
	if r == null:
		return
	var v := str(r).split(",")
	if v.size() < 6 or float(v[3]) <= 0:
		return
	var iw := float(v[3])
	var ih := float(v[5])
	if ih > iw * 1.05:
		# layar tegak: game diputar 90°, notch atas/bawah HP jadi kiri/kanan game
		var k2 := get_viewport().get_visible_rect().size.x / ih
		root.offset_left = float(v[4]) * k2
		root.offset_right = -float(v[2]) * k2
		root.offset_bottom = -float(v[0]) * k2 * 0.5
		return
	var k := get_viewport().get_visible_rect().size.x / iw
	root.offset_left = float(v[0]) * k
	root.offset_right = -float(v[1]) * k
	root.offset_bottom = -float(v[2]) * k * 0.5


## Lapisan gelap selalu menutup seluruh layar (tidak ikut dipersempit area aman notch).
func _full(c: Control) -> void:
	c.offset_left = -root.offset_left
	c.offset_right = -root.offset_right
	c.offset_top = -root.offset_top
	c.offset_bottom = -root.offset_bottom


func build() -> void:
	layer = 5
	theme_ui = Theme.new()
	theme_ui.default_font = g.font_b
	theme_ui.default_font_size = 30
	theme_ui.set_color("font_color", "Label", D.C_TEXT)
	theme_ui.set_color("font_color", "Button", D.C_TEXT)
	theme_ui.set_color("font_hover_color", "Button", D.C_TEXT)
	theme_ui.set_color("font_pressed_color", "Button", D.C_TEXT)
	theme_ui.set_color("font_disabled_color", "Button", Color(0.45, 0.38, 0.32, 0.6))
	theme_ui.set_color("font_focus_color", "Button", D.C_TEXT)
	root = Control.new()
	root.theme = theme_ui
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_build_top()
	_build_nav()
	_build_controls()
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_box.position = Vector2(-500, -260)
	toast_box.size = Vector2(1000, 10)
	toast_box.alignment = BoxContainer.ALIGNMENT_END
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)
	toast_box.anchor_left = 0.5
	toast_box.anchor_right = 0.5
	toast_box.anchor_top = 1
	toast_box.anchor_bottom = 1
	toast_box.offset_left = -520
	toast_box.offset_right = 520
	toast_box.offset_top = -330
	toast_box.offset_bottom = -170
	toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN


# ---------------------------------------------------------------- gaya
func sb(c: Color, rad := 26, border := 4, shadow := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(rad)
	s.border_color = D.C_LINE
	s.set_border_width_all(border)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	if shadow:
		s.shadow_color = Color(0.35, 0.24, 0.16, 0.35)
		s.shadow_offset = Vector2(0, 5)
		s.shadow_size = 1
	s.anti_aliasing = true
	return s


func pill(c := D.C_CREAM) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(c))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func lbl(t: String, size := 30, col := D.C_TEXT, medium := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if medium:
		l.add_theme_font_override("font", g.font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func icon_rect(id: String, s := 46) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Spr.icon(id, s * 2)
	t.custom_minimum_size = Vector2(s, s)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func btn(t: String, c: Color, cb: Callable, disabled := false, size := 28) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "focus"]:
		b.add_theme_stylebox_override(st, sb(c, 22, 4))
	b.add_theme_stylebox_override("hover", sb(c.lightened(0.12), 22, 4))
	b.add_theme_stylebox_override("pressed", sb(c.darkened(0.1), 22, 4, false))
	b.add_theme_stylebox_override("disabled", sb(c.lerp(Color("d8cfc0"), 0.7), 22, 4, false))
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _bar(h: float, col := Color("e0614a")) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, h)
	b.show_percentage = false
	var bg := sb(Color("e8dcc6"), 8, 2, false)
	bg.content_margin_top = 0
	bg.content_margin_bottom = 0
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", sb(col, 8, 0, false))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


# ---------------------------------------------------------------- HUD atas
var mis_btn: Button
var mis_icon: TextureRect
var mis_lbl: Label
var mis_num: Label
var mis_bar: ProgressBar
var _mis_key := ""


## Pil misi di kiri atas: kemajuan misi, atau XP yang masih kurang kalau misinya sudah selesai.
func _refresh_mission() -> void:
	var L: Dictionary = g.level_def()
	var need := D.xp_need(int(g.S.lv))
	var done: bool = g.mission_done()
	mis_btn.visible = not L.is_empty()
	if L.is_empty(): return
	var c := int(g.mis().c)
	var k := "%d|%d|%s|%d" % [int(g.S.lv), c, done, int(g.S.xp) if done else 0]
	if k == _mis_key: return
	var up := _mis_key != "" and _mis_key.begins_with("%d|" % int(g.S.lv)) and not done
	_mis_key = k
	mis_icon.texture = Spr.icon(L.icon if not done else "star", 112)
	if done:
		var pc := int(clampf(100.0 * float(g.S.xp) / need, 0, 100))
		mis_lbl.text = "Misi selesai! Kumpulkan XP" if pc < 100 else "Naik level di stasiun berikutnya"
		mis_num.text = "%d%%" % pc if pc < 100 else ""
		mis_bar.max_value = need
		mis_bar.value = float(g.S.xp)
	else:
		mis_lbl.text = L.hud
		mis_num.text = "%d/%d" % [c, int(L.n)]
		mis_bar.max_value = int(L.n)
		mis_bar.value = c
	if up:
		mis_icon.pivot_offset = mis_icon.size / 2
		var tw := create_tween()
		tw.tween_property(mis_icon, "scale", Vector2.ONE * 1.25, 0.12)
		tw.tween_property(mis_icon, "scale", Vector2.ONE, 0.2)


# ---------------------------------------------------------------- antrean popup: satu per satu, tidak menumpuk
var _pop_open := false
var _pop_q: Array = []


## true kalau popup lain masih terbuka (popup ini masuk antrean dulu).
func _pop_wait(again: Callable) -> bool:
	if _pop_open:
		_pop_q.append(again)
		return true
	_pop_open = true
	return false


func _pop_done() -> void:
	_pop_open = false
	if not _pop_q.is_empty(): (_pop_q.pop_front() as Callable).call()


## Kerangka popup bergambar: kiri kartu gambar, kanan isi. Mengembalikan {dim, card, vb, was}.
func _pop_frame(bg: Color, half := Vector2(600, 320)) -> Dictionary:
	var dim := ColorRect.new()
	dim.color = Color(0.15, 0.1, 0.06, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	_full(dim)
	var pn := PanelContainer.new()
	var pst: StyleBoxFlat = sb(D.C_CREAM, 34, 6)
	pst.set_content_margin_all(30)
	pn.add_theme_stylebox_override("panel", pst)
	pn.set_anchors_preset(Control.PRESET_CENTER)
	pn.offset_left = -half.x
	pn.offset_right = half.x
	pn.offset_top = -half.y
	pn.offset_bottom = half.y
	dim.add_child(pn)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 34)
	pn.add_child(hb)
	var card := PanelContainer.new()
	var cst: StyleBoxFlat = sb(bg, 28, 4, false)
	cst.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", cst)
	card.custom_minimum_size = Vector2(330, 0)
	hb.add_child(card)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	hb.add_child(vb)
	var was: bool = g.paused
	g.paused = true
	return {"dim": dim, "card": card, "vb": vb, "was": was}


func _tag(t: String, col: Color) -> Label:
	var tag := lbl("  %s  " % t, 22, Color.WHITE)
	tag.add_theme_stylebox_override("normal", sb(col, 18, 0, false))
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return tag


func _crew_card(card: PanelContainer, role: String, note: String) -> void:
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)
	var tr := TextureRect.new()
	tr.texture = _portrait("pemain" if role == "pramugari" else role)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cv.add_child(tr)
	for x in [[D.CREW[role].name, 30, D.C_TEXT, false], [note, 22, Color("7a6050"), true]]:
		var l := lbl(x[0], x[1], x[2], x[3])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 290
		cv.add_child(l)


## Awal level: masalah baru, kru yang datang, dan misinya. info = dibuka lagi dari pil misi.
func level_popup(lv: int, info := false) -> void:
	if not D.LEVELS.has(lv) or _pop_wait(level_popup.bind(lv, info)): return
	var L: Dictionary = D.LEVELS[lv]
	var f := _pop_frame(Color("dcebd3"))
	var here: bool = L.get("start", false) or g.mission_done()
	_crew_card(f.card, L.crew, ("Itu kamu!" if g.prole() == L.crew else "Bergabung di kereta") if here else "Bergabung setelah misi selesai")
	var vb: VBoxContainer = f.vb
	vb.add_child(_tag("LEVEL %d" % lv, Color("5f9a5b")))
	vb.add_child(lbl(L.title, 54, Color("a0522d")))
	for t in L.news:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", sb(D.C_YELLOW, 9, 3, false))
		dot.custom_minimum_size = Vector2(18, 18)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var tl := lbl(t, 27, D.C_TEXT, true)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tl)
		vb.add_child(row)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	vb.add_child(gap)
	# kotak misi
	var mp := PanelContainer.new()
	var ms: StyleBoxFlat = sb(Color("fff0c8"), 22, 3, false)
	ms.set_content_margin_all(12)
	mp.add_theme_stylebox_override("panel", ms)
	vb.add_child(mp)
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 16)
	mp.add_child(mh)
	mh.add_child(icon_rect(L.icon, 72))
	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	mv.add_theme_constant_override("separation", 0)
	mh.add_child(mv)
	mv.add_child(lbl("Misi", 22, Color("a0522d")))
	var mt := lbl(L.task + ("" if int(L.n) == 1 else "  ·  %d/%d" % [int(g.mis().c), int(L.n)]), 28)
	mt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mv.add_child(mt)
	_pop_ok(f, "Oke" if info else "Mulai!")


## Misi selesai: kru level ini bergabung + bonus uang.
func mission_popup(lv: int, joined: bool, bonus: float) -> void:
	if _pop_wait(mission_popup.bind(lv, joined, bonus)): return
	var L: Dictionary = D.LEVELS[lv]
	var cd: Dictionary = D.CREW[L.crew]
	var f := _pop_frame(Color("ffe6a8"), Vector2(560, 270))
	_crew_card(f.card, L.crew, "Siap bekerja!" if joined else "Kerja bagus!")
	var vb: VBoxContainer = f.vb
	vb.add_child(_tag("MISI SELESAI", Color("d98a2b")))
	var t := lbl("%s bergabung!" % cd.name if joined else L.task, 46, Color("a0522d"))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(t)
	if joined:
		var m := lbl(cd.desc + " Perannya juga bisa kamu mainkan (Pengaturan).", 26, D.C_TEXT, true)
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(m)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	bh.add_child(icon_rect("coin", 48))
	bh.add_child(lbl("+" + D.rp(bonus), 34))
	vb.add_child(bh)
	if int(g.S.xp) < D.xp_need(int(g.S.lv)):
		vb.add_child(lbl("Penuhi XP untuk naik ke Level %d" % (lv + 1), 24, Color("7a6050"), true))
	_pop_ok(f, "Lanjut")


func _pop_ok(f: Dictionary, t: String) -> void:
	var ok := btn(t, D.C_GREEN, func():
		g.paused = f.was
		f.dim.queue_free()
		_pop_done())
	ok.custom_minimum_size = Vector2(220, 74)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	f.vb.add_child(ok)


# ---------------------------------------------------------------- isi HUD atas
func _sep() -> Control:
	var c := ColorRect.new()
	c.color = Color("d9c4a4")
	c.custom_minimum_size = Vector2(3, 46)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _build_top() -> void:
	# kiri: rating | level + XP
	var pr := pill()
	pr.position = Vector2(24, 18)
	root.add_child(pr)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pr.add_child(hb)
	hb.add_child(icon_rect("star", 54))
	lb_rating = lbl("4.0", 44)
	hb.add_child(lb_rating)
	hb.add_child(_sep())
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb_lv = lbl("Lv. 1", 34)
	vb.add_child(lb_lv)
	bar_xp = _bar(14)
	bar_xp.custom_minimum_size.x = 160
	vb.add_child(bar_xp)
	hb.add_child(vb)
	# di bawahnya: misi level ini (ketuk untuk melihat penjelasannya)
	mis_btn = Button.new()
	mis_btn.position = Vector2(24, 128)
	mis_btn.custom_minimum_size = Vector2(430, 92)
	mis_btn.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus"]:
		mis_btn.add_theme_stylebox_override(st, sb(Color("fff6df") if st != "pressed" else Color("f3e3bd"), 24, 4))
	mis_btn.pressed.connect(func(): level_popup(int(g.S.lv), true))
	root.add_child(mis_btn)
	var mhb := HBoxContainer.new()
	mhb.set_anchors_preset(Control.PRESET_FULL_RECT)
	mhb.offset_left = 16
	mhb.offset_right = -20
	mhb.offset_top = 8
	mhb.offset_bottom = -10
	mhb.add_theme_constant_override("separation", 12)
	mhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mis_btn.add_child(mhb)
	mis_icon = icon_rect("star", 56)
	mhb.add_child(mis_icon)
	var mvb := VBoxContainer.new()
	mvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mvb.alignment = BoxContainer.ALIGNMENT_CENTER
	mvb.add_theme_constant_override("separation", 6)
	mvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mhb.add_child(mvb)
	var mtop := HBoxContainer.new()
	mtop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mvb.add_child(mtop)
	mis_lbl = lbl("", 24, D.C_TEXT, true)
	mis_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mis_lbl.clip_text = true
	mis_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mtop.add_child(mis_lbl)
	mis_num = lbl("", 26, Color("a0522d"))
	mtop.add_child(mis_num)
	mis_bar = _bar(14)
	mvb.add_child(mis_bar)
	# tengah: jam + rute, lalu dua baris pesan
	var mid := VBoxContainer.new()
	mid.anchor_left = 0.5
	mid.anchor_right = 0.5
	mid.offset_left = -480
	mid.offset_right = 480
	mid.offset_top = 16
	mid.add_theme_constant_override("separation", 10)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)
	var trow := HBoxContainer.new()
	trow.alignment = BoxContainer.ALIGNMENT_CENTER
	trow.add_theme_constant_override("separation", 10)
	trow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(trow)
	btn_speed = btn("1x", D.C_YELLOW, func(): _cycle_speed(), false, 26)
	btn_speed.custom_minimum_size = Vector2(70, 60)
	trow.add_child(btn_speed)
	var pt := pill()
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic_time = icon_rect("sun", 46)
	th.add_child(ic_time)
	lb_time = lbl("07:00 - Sunshine Route", 36)
	th.add_child(lb_time)
	pt.add_child(th)
	trow.add_child(pt)
	pill_banner = pill(Color("fffaf0"))
	pill_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lb_banner = lbl("", 28, D.C_TEXT, true)
	pill_banner.add_child(lb_banner)
	mid.add_child(pill_banner)
	pill_banner.modulate.a = 0
	var ps := pill(Color("f8e9c6"))
	ps.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lb_status = lbl("", 28, D.C_TEXT, true)
	ps.add_child(lb_status)
	mid.add_child(ps)
	# kanan: uang | diamond, strip rute, pengaturan
	var right := HBoxContainer.new()
	right.anchor_left = 1
	right.anchor_right = 1
	right.offset_left = -900
	right.offset_right = -24
	right.offset_top = 18
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 14)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right)
	var pm := pill()
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 10)
	mh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mh.add_child(icon_rect("coin", 48))
	lb_money = lbl("0", 36)
	mh.add_child(lb_money)
	mh.add_child(_sep())
	mh.add_child(icon_rect("dia", 44))
	lb_dia = lbl("0", 36)
	mh.add_child(lb_dia)
	pm.add_child(mh)
	right.add_child(pm)
	var gear := btn("", D.C_CREAM, func(): open_sheet("settings"))
	gear.icon = Spr.icon("gear", 46)
	right.add_child(gear)
	var rp := pill()
	rp.anchor_left = 1
	rp.anchor_right = 1
	rp.offset_left = -560
	rp.offset_right = -24
	rp.offset_top = 112
	root.add_child(rp)
	route_box = HBoxContainer.new()
	route_box.add_theme_constant_override("separation", 6)
	route_box.alignment = BoxContainer.ALIGNMENT_CENTER
	route_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.add_child(route_box)


func _cycle_speed() -> void:
	var v: float = g.speed
	g.set_speed(2.0 if v < 1.5 else (3.0 if v < 2.5 else 1.0))


func refresh_speed() -> void:
	btn_speed.text = "%dx" % int(g.speed)


# ---------------------------------------------------------------- tombol bawah
func _build_nav() -> void:
	var hb := HBoxContainer.new()
	# lebar menyesuaikan layar: di antara joystick (kiri) & tombol aksi (kanan)
	hb.anchor_left = 0
	hb.anchor_right = 1
	hb.anchor_top = 1
	hb.anchor_bottom = 1
	hb.offset_left = 60
	hb.offset_right = -470
	hb.offset_top = -112
	hb.offset_bottom = -18
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hb)
	var items := [["serve", "Layani", D.C_GREEN], ["clean", "Bersih", D.C_BLUE], ["crew", "Kru", D.C_ORANGE], ["up", "Upgrade", D.C_YELLOW], ["wagon", "Gerbong", D.C_CREAM], ["decor", "Decor", D.C_PINK]]
	for it in items:
		var id: String = it[0]
		var b := btn(it[1], it[2], func(): _nav(id), false, 26)
		b.icon = Spr.icon(id if id != "clean" else "broom", 46)
		b.custom_minimum_size = Vector2(150, 90)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.add_theme_constant_override("h_separation", 8)
		b.expand_icon = false
		hb.add_child(b)
		nav[id] = b
		var badge := lbl("", 20, Color.WHITE)
		badge.add_theme_stylebox_override("normal", sb(D.C_RED, 14, 3, false))
		badge.anchor_left = 1
		badge.anchor_right = 1
		badge.offset_left = -34
		badge.offset_top = -14
		badge.visible = false
		b.add_child(badge)
		nav_badge[id] = badge


# ---------------------------------------------------------------- kontrol karakter utama
func _round(b: Button, r: int) -> void:
	for st in ["normal", "focus", "hover", "pressed", "disabled"]:
		var sbx: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		sbx.set_corner_radius_all(r)
		b.add_theme_stylebox_override(st, sbx)


## Tombol bulat di pojok kanan bawah (posisi relatif ke pojok, ikut area aman layar).
func _corner_btn(t: String, col: Color, cx: float, cy: float, w: float, h: float, fs: int) -> Button:
	var b: Button = btn(t, col, func(): pass, false, fs)
	b.anchor_left = 1
	b.anchor_right = 1
	b.anchor_top = 1
	b.anchor_bottom = 1
	b.offset_left = cx - w / 2
	b.offset_right = cx + w / 2
	b.offset_top = cy - h / 2
	b.offset_bottom = cy + h / 2
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = false
	_round(b, int(minf(w, h) / 2))
	root.add_child(b)
	return b


func _build_controls() -> void:
	# kiri bawah: joystick
	joy_ctl = Control.new()
	joy_ctl.set_script(JoyDraw)
	joy_ctl.g = g
	joy_ctl.anchor_top = 1
	joy_ctl.anchor_bottom = 1
	joy_ctl.offset_left = 40
	joy_ctl.offset_top = -380
	joy_ctl.offset_right = 280
	joy_ctl.offset_bottom = -140
	root.add_child(joy_ctl)
	# kanan bawah: satu tombol aksi besar + tombol kecil di sekelilingnya
	act_btn = _corner_btn("Aksi", D.C_GREEN, -150, -230, 220, 220, 28)
	act_btn.pressed.connect(func(): g.player_action())
	# isi tombol: gambar di atas, tulisan di bawah — semuanya di dalam lingkaran
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 34
	box.offset_right = -34
	box.offset_top = 30
	box.offset_bottom = -34
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_btn.add_child(box)
	act_icon = TextureRect.new()
	act_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	act_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	act_icon.custom_minimum_size = Vector2(0, 76)
	act_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(act_icon)
	act_lbl = Label.new()
	act_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	act_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	act_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	act_lbl.max_lines_visible = 2
	act_lbl.add_theme_font_size_override("font_size", 22)
	act_lbl.add_theme_color_override("font_color", act_btn.get_theme_color("font_color"))
	act_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(act_lbl)
	var jb := _corner_btn("Loncat", D.C_YELLOW, -355, -140, 120, 120, 22)
	jb.button_down.connect(func(): g.player_jump())
	var rb := _corner_btn("Lari", D.C_CREAM2, -370, -290, 120, 120, 22)
	rb.button_down.connect(func(): run_held = true)
	rb.button_up.connect(func(): run_held = false)
	punch_btn = _corner_btn("Pukul", D.C_PINK, -300, -425, 120, 100, 22)
	punch_btn.button_down.connect(func(): g.player_punch())
	kick_btn = _corner_btn("Tendang", D.C_ORANGE, -440, -425, 130, 100, 21)
	kick_btn.button_down.connect(func(): g.player_kick())
	menu_btn = _corner_btn("Troli", D.C_YELLOW, -115, -405, 170, 80, 22)
	# tidak sedang memegang troli: tombol ini = ambil troli; kalau sudah dipegang = buka menu troli
	menu_btn.pressed.connect(func():
		if g.trolley_of(g.player) != null and not g.carrying(g.player):
			g.take_trolley()
		else:
			open_tray())
	refresh_action()


# ---------------------------------------------------------------- menu troli: tahan & geser makanan ke meja
func open_tray() -> void:
	close_tray()
	var items: Dictionary = g.cart(g.player)
	tray = PanelContainer.new()
	tray.add_theme_stylebox_override("panel", sb(D.C_CREAM, 34, 5))
	tray.anchor_left = 0.5
	tray.anchor_right = 0.5
	tray.anchor_top = 1
	tray.anchor_bottom = 1
	tray.offset_left = -900
	tray.offset_right = 900
	tray.offset_top = -470
	tray.offset_bottom = -14
	root.add_child(tray)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	tray.add_child(vb)
	var hd := HBoxContainer.new()
	vb.add_child(hd)
	var tl := lbl("Troli — tahan & geser ke meja penumpang", 32)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hd.add_child(tl)
	if g.carrying(g.player):
		hd.add_child(btn("Tinggalkan troli", D.C_CREAM2, func():
			close_tray()
			g.leave_trolley(), false, 24))
	else:
		hd.add_child(btn("Ambil troli", D.C_GREEN, func():
			close_tray()
			g.take_trolley(), false, 24))
	hd.add_child(btn("Atur isi", D.C_YELLOW, func():
		close_tray()
		open_sheet("troli"), false, 24))
	hd.add_child(btn("Tutup", D.C_PINK, func(): close_tray(), false, 24))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)
	var any := false
	for it in D.CART_ITEMS:
		var n := int(items.get(it, 0))
		if n <= 0: continue
		any = true
		var card := PanelContainer.new()
		card.set_script(TrayCard)
		card.ui = self
		card.item = it
		card.add_theme_stylebox_override("panel", sb(Color("fff3d6"), 24, 3, false))
		card.custom_minimum_size = Vector2(186, 330)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(card)
		var cv := VBoxContainer.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(cv)
		var tr := TextureRect.new()
		tr.texture = Spr.icon(it, 160)
		tr.custom_minimum_size = Vector2(160, 170)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(tr)
		var nm := lbl(D.ITEMS[it].name, 22)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.custom_minimum_size.x = 172
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(nm)
		var cn := lbl("x%d" % n, 28, Color("a0522d"))
		cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(cn)
	if not any:
		var e := lbl("Troli kosong. Isi dulu di Gerbong Restorasi (tombol aksi \"Isi keranjang\").", 28, Color("7a6050"), true)
		row.add_child(e)


func close_tray() -> void:
	if tray and is_instance_valid(tray):
		tray.queue_free()
	tray = null
	if tray_ghost and is_instance_valid(tray_ghost):
		tray_ghost.queue_free()
	tray_ghost = null


func tray_drag_start(item: String) -> void:
	if tray_ghost and is_instance_valid(tray_ghost):
		tray_ghost.queue_free()
	tray_ghost = TextureRect.new()
	tray_ghost.texture = Spr.icon(item, 160)
	tray_ghost.size = Vector2(150, 150)
	tray_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tray_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tray_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray_ghost.visible = false
	root.add_child(tray_ghost)


func tray_drag_move(p: Vector2) -> void:
	if tray_ghost == null:
		return
	tray_ghost.visible = true
	tray_ghost.position = p - root.global_position - tray_ghost.size / 2
	if tray: tray.modulate.a = 0.25          # menu memudar supaya meja terlihat


func tray_drag_end(item: String, p: Vector2) -> void:
	var moved := tray_ghost != null and tray_ghost.visible
	if tray_ghost and is_instance_valid(tray_ghost):
		tray_ghost.queue_free()
	tray_ghost = null
	if tray: tray.modulate.a = 1.0
	if not moved:
		toast("Tahan & geser %s ke meja penumpang" % D.ITEMS[item].name)
		return
	var wp: Vector2 = g.get_canvas_transform().affine_inverse() * p
	g.drop_item(item, wp)
	if tray: open_tray()          # perbarui jumlah


func refresh_action() -> void:
	if act_btn == null or g == null or g.player == null:
		return
	var h: String = g.action_hint()
	# tombol adaptif: hanya muncul kalau ada yang bisa dilakukan
	act_btn.text = ""
	act_btn.visible = h != ""
	var ic: Texture2D = g.action_icon() if h != "" else null
	act_icon.texture = ic
	act_icon.visible = ic != null
	act_lbl.text = h
	act_lbl.add_theme_font_size_override("font_size", 28 if ic == null and h.length() < 12 else (22 if h.length() < 16 else 19))
	act_btn.disabled = h == "Bekerja..." or h == "Isi di Restorasi"
	if punch_btn:
		punch_btn.text = "Lempar" if g.held_prop else "Pukul"
		punch_btn.visible = g.held_prop != null or g.someone_near(g.player, 230.0)
		if kick_btn: kick_btn.visible = g.someone_near(g.player, 260.0)
	if menu_btn:
		menu_btn.visible = g.is_server(g.player) and g.supply_wagon() > 0
		var tr = g.trolley_of(g.player)
		if tr != null and not g.carrying(g.player):
			menu_btn.text = "Ambil troli"
		else:
			menu_btn.text = "Troli %d/%d" % [g.cart_count(g.player), g.cart_cap(g.player)]


func _nav(id: String) -> void:
	match id:
		"serve":
			g.S.auto_serve = not g.S.auto_serve
			toast("Melayani otomatis: " + ("NYALA — kamu mendatangi pesanan terdekat" if g.S.auto_serve else "MATI — ketuk gelembung pesanan sendiri"))
			_nav_style()
		"clean":
			g.S.auto_clean = not g.S.auto_clean
			toast("Bersih-bersih otomatis: " + ("NYALA" if g.S.auto_clean else "MATI — ketuk sampah untuk menyapu"))
			_nav_style()
		"crew": open_sheet("crew")
		"up": open_sheet("upgrade")
		"wagon": open_sheet("wagons")
		"decor": open_decor()


## Mode hias gerbong. idx = gerbong ke- (mulai 1); 0 = gerbong tempat kamera berada.
func open_decor(idx := 0) -> void:
	if decor: return
	close_sheet()
	if tray: close_tray()
	run_held = false
	if idx <= 0:
		idx = 1
		for i in range(1, g.S.wagons.size() + 1):
			if g.cam.position.x > Train.car_x(i): idx = i
	decor = DecorUi.new()
	decor.g = g
	decor.ui = self
	add_child(decor)
	decor.open(idx)


func _nav_style() -> void:
	for id in ["serve", "clean"]:
		var on: bool = g.S.auto_serve if id == "serve" else g.S.auto_clean
		var b: Button = nav[id]
		var c: Color = D.C_GREEN if id == "serve" else D.C_BLUE
		var s := sb(c.lightened(0.15) if on else c, 22, 7 if on else 4)
		if on: s.border_color = Color("fff4b0")
		b.add_theme_stylebox_override("normal", s)
		b.text = ("Layani" if id == "serve" else "Bersih") + (" · A" if on else "")


# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	if g == null or root == null:
		return
	_act_t -= dt
	if _act_t <= 0:
		_act_t = 0.2
		refresh_action()
	var S: Dictionary = g.S
	lb_rating.text = ("%.1f" % float(S.rating))
	lb_lv.text = "Lv. %d" % int(S.lv)
	bar_xp.max_value = D.xp_need(int(S.lv))
	bar_xp.value = float(S.xp)
	_refresh_mission()
	nav.clean.visible = int(S.lv) >= D.LV_TRASH
	var m := int(S.min)
	lb_time.text = "%02d:%02d - %s" % [m / 60, m % 60, g.route().name]
	ic_time.texture = Spr.icon("sun" if g.night < 0.5 else "moon", 92)
	if S.phase == "stop":
		lb_status.text = "Berhenti di %s · berangkat %d mnt · %d menunggu" % [g.station_name(), maxi(0, int(ceil(D.STOP_MIN - float(S.pt)))), g.waiting.size()]
	else:
		lb_status.text = ("Menuju %s · %d mnt" if int(S.lv) < D.LV_FOOD else "Menuju %s · %d mnt · Target %s / %s") % ([g.station_name(1), maxi(0, int(ceil(g.leg_len() - float(S.pt))))] if int(S.lv) < D.LV_FOOD else [g.station_name(1), maxi(0, int(ceil(g.leg_len() - float(S.pt)))), D.short(float(S.get("leg_earn", 0.0))), D.short(g.trip_target())])
	lb_money.text = D.short(float(S.money)) if absf(float(S.money)) >= 1e6 else D.rp(float(S.money)).replace("Rp ", "")
	lb_money.add_theme_color_override("font_color", D.C_RED if float(S.money) < 0 else D.C_TEXT)
	lb_dia.text = str(int(S.dia))
	if _banner_t > 0:
		_banner_t -= dt
		pill_banner.modulate.a = clampf(_banner_t, 0, 1)
	# badge jumlah tugas
	var reqs := 0
	for p in g.passengers:
		if p.d.req != "": reqs += 1
	_badge("serve", reqs)
	_badge("clean", g.trash.size())
	_badge("crew", g.kacau.size())
	_route_strip()


func _badge(id: String, n: int) -> void:
	var b: Label = nav_badge[id]
	b.visible = n > 0
	b.text = " %d " % n


var _route_key := ""
func _route_strip() -> void:
	var k := "%s|%d|%s" % [g.route().name, int(g.S.si), g.S.phase]
	if k == _route_key:
		return
	_route_key = k
	for c in route_box.get_children():
		c.queue_free()
	var stop: bool = g.S.phase == "stop"
	route_box.add_child(icon_rect("dot_on" if stop else "dot", 22))
	route_box.add_child(lbl(g.station_name(0), 22, D.C_RED if stop else D.C_TEXT, true))
	route_box.add_child(lbl("- - - >" if not stop else "- - - -", 22, Color("b9a690")))
	route_box.add_child(icon_rect("dot" if stop else "dot_on", 22))
	route_box.add_child(lbl(g.station_name(1), 22, D.C_TEXT if stop else D.C_RED, true))


func set_banner(t: String) -> void:
	lb_banner.text = t
	# teks panjang diperkecil supaya tidak menabrak misi (kiri) & rute (kanan)
	var tw: float = g.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	lb_banner.add_theme_font_size_override("font_size", clampi(int(28.0 * 740.0 / maxf(tw, 1.0)), 18, 28))
	_banner_t = 5.0
	pill_banner.modulate.a = 1


func toast(t: String) -> void:
	var p := pill(Color("fff4dc"))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := lbl(t, 28, D.C_TEXT, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(min(900, g.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 10), 0)
	p.add_child(l)
	toast_box.add_child(p)
	while toast_box.get_child_count() > 3:
		toast_box.get_child(0).queue_free()
		toast_box.remove_child(toast_box.get_child(0))
	var tw := create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


# ---------------------------------------------------------------- panel (sheet)
func open_sheet(kind: String, arg := 0) -> void:
	close_sheet()
	sheet_kind = kind
	sheet_arg = arg
	var dim := ColorRect.new()
	dim.color = Color(0.15, 0.1, 0.06, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: close_sheet())
	root.add_child(dim)
	_full(dim)
	sheet = dim
	var pn := PanelContainer.new()
	pn.add_theme_stylebox_override("panel", sb(D.C_CREAM, 34, 6))
	pn.anchor_left = 0.5
	pn.anchor_right = 0.5
	pn.anchor_top = 0.5
	pn.anchor_bottom = 0.5
	pn.offset_left = -760
	pn.offset_right = 760
	pn.offset_top = -470
	pn.offset_bottom = 470
	pn.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.add_child(pn)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	pn.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := lbl("", 48)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var info := lbl("", 28, D.C_TEXT, true)
	head.add_child(info)
	head.add_child(btn("Tutup", D.C_PINK, func(): close_sheet()))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	vb.add_child(tabs)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	sheet_sc = sc
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	sc.add_child(list)
	match kind:
		"crew": _sheet_crew(title, info, tabs, list)
		"upgrade": _sheet_upgrade(title, info, list)
		"wagons": _sheet_wagons(title, info, list)
		"wagon": _sheet_wagon(title, info, list, arg)
		"settings": _sheet_settings(title, info, list)
		"role": _sheet_role(title, info, list)
		"troli": _sheet_troli(title, info, list)
	g.tf.focus = arg + 1 if kind == "wagon" else -1


## Geser daftar panel dengan jari (seret ke atas/bawah), juga roda mouse.
func _input(ev: InputEvent) -> void:
	if sheet == null or sheet_sc == null or not is_instance_valid(sheet_sc):
		return
	var r := sheet_sc.get_global_rect()
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed and r.has_point(ev.position):
			_sdrag = true
			_sdrag_y = ev.position.y
			_sdrag_moved = 0.0
		elif not ev.pressed:
			if _sdrag and _sdrag_moved > 18:
				get_viewport().set_input_as_handled()      # seret, bukan ketuk tombol
			_sdrag = false
	elif ev is InputEventMouseMotion and _sdrag:
		var dy: float = ev.position.y - _sdrag_y
		_sdrag_y = ev.position.y
		_sdrag_moved += absf(dy)
		sheet_sc.scroll_vertical -= int(dy)
		if _sdrag_moved > 18:
			get_viewport().set_input_as_handled()


func close_sheet() -> void:
	if sheet:
		sheet.queue_free()
		sheet = null
	sheet_kind = ""
	if g and g.tf:
		g.tf.focus = -1


func _reopen() -> void:
	var k := sheet_kind
	var a := sheet_arg
	if k != "":
		open_sheet(k, a)


func open_wagon(idx: int) -> void:
	open_sheet("wagon", idx)


func _row(list: VBoxContainer, tex: Texture2D, title: String, desc: String, right: Array, locked := false) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sb(Color("fffaf0") if not locked else Color("ece3d3"), 22, 3, false))
	list.add_child(pc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	pc.add_child(hb)
	if tex:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(96, 110)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if locked: tr.modulate = Color(0.4, 0.4, 0.4, 0.7)
		hb.add_child(tr)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(lbl(title, 32))
	var d := lbl(desc, 24, Color("7a6050"), true)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(d)
	hb.add_child(vb)
	var rv := VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 6)
	for r in right:
		rv.add_child(r)
	hb.add_child(rv)


func _section(list: VBoxContainer, t: String) -> void:
	var l := lbl(t, 34, Color("a0522d"))
	list.add_child(l)


func _portrait(role: String, kacau := "") -> Texture2D:
	var k := role + "|" + kacau
	if not _portraits.has(k):
		# pengacau berilustrasi: pakai gambar aslinya
		if kacau != "" and Npc.ART.has("kacau_" + kacau):
			_portraits[k] = Npc.art_tex("kacau_" + kacau, "diam")
			return _portraits[k]
		var L := Spr.random_look(role, kacau)
		var ar := Npc.art_role(L)
		_portraits[k] = Npc.art_tex(ar, "diam") if ar != "" else Spr.tex(L, "stand")
	return _portraits[k]


func _wagon_icon(w: Dictionary) -> Texture2D:
	var c := "e07a5f"
	var t: String = w.get("type", "penumpang")
	if t == "penumpang":
		c = D.TIERS[w.get("tier", "eko")].seat
	elif D.SPECIAL.has(t):
		c = D.SPECIAL[t].col
	elif D.WAGONS[t].has("col"):
		c = D.WAGONS[t].col
	elif t == "makan":
		c = "c96a5a"
	elif t == "restorasi":
		c = "b9835a"
	return Spr.icon("wagon:" + c, 120)


# ---------- Karyawan
func _sheet_crew(title: Label, info: Label, tabs: HBoxContainer, list: VBoxContainer) -> void:
	title.text = "Karyawan"
	var pay := 0
	for c in g.S.crew: pay += int(D.CREW[c.role].pay)
	info.text = "Gaji/hari: %s   " % D.rp(pay)
	for t in [["kru", "Kru Kereta"], ["kacau", "Daftar Pengacau"]]:
		var id: String = t[0]
		tabs.add_child(btn(t[1], D.C_ORANGE if sheet_tab == id else D.C_CREAM2, func():
			sheet_tab = id
			_reopen()))
	if sheet_tab == "kru":
		for role in D.CREW_ORDER:
			var cd: Dictionary = D.CREW[role]
			var have: int = g.crew_count(role)
			var locked: bool = not g.role_open(role)
			var right := []
			right.append(lbl(("Kamu + %d / %d" if role in D.HOSTS and g.prole() == role else "%d / %d") % [have, g.crew_max(role)], 28))
			if role == "masinis":
				right.append(lbl("Lv. masinis %d" % int(g.S.masinis_lv), 22, D.C_TEXT, true))
				var mc := 300000 * int(g.S.masinis_lv)
				right.append(btn("Latih (%s)" % D.short(mc), D.C_YELLOW, func():
					if int(g.S.masinis_lv) >= 5:
						toast("Masinis sudah paling senior")
					elif g.spend(mc):
						g.S.masinis_lv = int(g.S.masinis_lv) + 1
						toast("Perjalanan lebih cepat!")
					_reopen(), int(g.S.masinis_lv) >= 5))
			elif locked:
				right.append(lbl(_role_lock(role), 24, D.C_RED))
			else:
				right.append(btn("Rekrut %s" % D.short(cd.cost), D.C_GREEN, func():
					g.hire(role)
					_reopen(), have >= g.crew_max(role)))
				if have > 0:
					right.append(btn("Pecat", D.C_PINK, func():
						g.fire(role)
						_reopen(), false, 22))
			var desc: String = cd.desc + ("  · Gaji %s/hari" % D.rp(cd.pay) if int(cd.pay) > 0 else "")
			_row(list, _portrait(role), cd.name, desc, right, locked)
	else:
		list.add_child(lbl("Ketuk pengacau (tanda !) untuk menanganinya sendiri, atau rekrut kru yang tepat.", 24, Color("7a6050"), true))
		for id in D.KACAU_ORDER:
			var kd: Dictionary = D.KACAU[id]
			var seen: bool = id in g.S.seen
			var by := []
			for role in D.CREW_ORDER:
				for c in D.CREW[role].cat:
					if c in kd.by and not (D.CREW[role].name in by):
						by.append(D.CREW[role].name)
			var desc: String = (kd.desc if seen else "Belum pernah muncul.") + "\nDitangani: " + ", ".join(by) + " · Denda %s" % D.rp(kd.fine)
			_row(list, _portrait("", id), kd.name if seen else "??? (Lv. %d)" % kd.lv, desc, [lbl("Lv. %d" % kd.lv, 26)], not seen)


# ---------- Upgrade (daftar gerbong terpasang)
func _sheet_upgrade(title: Label, info: Label, list: VBoxContainer) -> void:
	title.text = "Upgrade Gerbong"
	info.text = "Slot %d / %d   " % [g.S.wagons.size(), g.max_wagons()]
	for i in g.S.wagons.size():
		_wagon_row(list, i)


func _wagon_row(list: VBoxContainer, i: int) -> void:
	var w: Dictionary = g.S.wagons[i]
	var right := []
	var desc := ""
	var k := Train.kind_of(w)
	if k == "seat" or k == "special":
		var ti := D.tier_info(w)
		desc = "Kursi %d/%d · Tarif %s per stasiun · Kenyamanan +%d" % [g._occupied(i + 1), Train.seats(i + 1, w).size(), D.rp(ti.fare), ti.comfort]
	else:
		desc = D.WAGONS[w.type].desc
		if int(D.WAGONS[w.type].get("income", 0)) > 0:
			desc += " · %s per stasiun" % D.rp(float(D.WAGONS[w.type].income) * (1.0 + 0.5 * (int(w.get("lvl", 1)) - 1)))
	var tr := 0
	var dm := 0
	for t in g.trash:
		if t.wi == i + 1: tr += 1
	for d in g.dmg:
		if d.wi == i + 1: dm += 1
	if tr > 0 or dm > 0:
		desc += "\nSampah %d · Kerusakan %d" % [tr, dm]
	var nt: String = g.next_tier(w)
	if w.type == "penumpang":
		if nt != "":
			var td: Dictionary = D.TIERS[nt]
			if int(g.S.lv) < int(td.lv):
				right.append(lbl("%s: Lv. %d" % [td.name, td.lv], 22, D.C_RED))
			else:
				right.append(btn("→ %s %s" % [td.name, D.short(td.up)], D.C_YELLOW, func():
					g.upgrade_wagon(i)
					_reopen()))
		else:
			right.append(lbl("Kelas tertinggi", 22))
	elif k == "cargo" or k == "makan" or k == "restorasi" or k == "special":
		var lv := int(w.get("lvl", 1))
		if lv < 3:
			right.append(btn("Lv.%d → %d  %s" % [lv, lv + 1, D.short(float(D.WAGONS[w.type].cost) * 0.8 * lv)], D.C_YELLOW, func():
				g.upgrade_wagon(i)
				_reopen()))
		else:
			right.append(lbl("Level maks", 22))
	if Decor.key(i + 1) != "":
		desc += "\nDekorasi: kenyamanan +%d" % Decor.cozy(w)
		right.append(btn("Decor", D.C_ORANGE, func(): open_decor(i + 1), false, 22))
	right.append(btn("Lihat", D.C_BLUE, func():
		close_sheet()
		g.cam.position.x = Train.car_x(i + 1) + Train.car_w(i + 1) / 2
		g._clamp_cam(), false, 22))
	right.append(btn("Jual", D.C_PINK, func():
		g.sell_wagon(i)
		_reopen(), false, 22))
	_row(list, _wagon_icon(w), "%d. %s" % [i + 1, D.wagon_name(w)], desc, right)


func _sheet_wagon(title: Label, info: Label, list: VBoxContainer, idx: int) -> void:
	if idx >= g.S.wagons.size():
		close_sheet()
		return
	var w: Dictionary = g.S.wagons[idx]
	title.text = D.wagon_name(w)
	info.text = "Gerbong %d   " % (idx + 1)
	_wagon_row(list, idx)
	var k := Train.kind_of(w)
	if k == "seat" or k == "special":
		_section(list, "Penumpang")
		for p in g.passengers:
			if p.d.wi == idx + 1:
				var st := "Mood %d%%" % int(p.d.mood)
				if p.d.req != "": st += " · minta " + D.ITEMS[p.d.req].name
				st += " · turun %d stasiun lagi" % int(p.d.legs)
				_row(list, Npc.art_tex(p.art, "diam") if p.art != "" else Spr.tex(p.L, "stand", 0, p.face), p.nm, st, [])


# ---------- Gerbong (beli)
func _sheet_wagons(title: Label, info: Label, list: VBoxContainer) -> void:
	title.text = "Gerbong"
	info.text = "Slot %d / %d   " % [g.S.wagons.size(), g.max_wagons()]
	_section(list, "1. Tipe Layanan Penumpang")
	for it in D.SERVICE_MENU:
		var type: String = it.w
		var tier: String = it.get("t", "eko")
		var wd: Dictionary = D.WAGONS[type]
		var need := int(wd.lv)
		var desc := ""
		if type == "penumpang":
			need = maxi(need, int(D.TIERS[tier].lv))
			var td: Dictionary = D.TIERS[tier]
			desc = "%d kursi · Tarif %s per stasiun · Kenyamanan +%d" % [td.seats, D.rp(td.fare), td.comfort]
		elif D.SPECIAL.has(type):
			var sd: Dictionary = D.SPECIAL[type]
			desc = "%s · %d kursi · Tarif %s" % [wd.desc, sd.seats, D.rp(sd.fare)]
		else:
			desc = wd.desc
		_buy_row(list, it.name, desc, type, tier, need)
	_section(list, "2. Jenis Gerbong Berdasarkan Fungsi")
	var wo := D.WAGON_ORDER.duplicate()
	var ix := D.WAGON_ORDER
	wo.sort_custom(func(a, b): return int(D.WAGONS[a].lv) * 100 + ix.find(a) < int(D.WAGONS[b].lv) * 100 + ix.find(b))
	for type in wo:
		var wd2: Dictionary = D.WAGONS[type]
		var desc2: String = wd2.desc
		if int(wd2.get("income", 0)) > 0:
			desc2 += " · %s per stasiun" % D.rp(wd2.income)
		_buy_row(list, wd2.name, desc2, type, "eko", int(wd2.lv))


func _buy_row(list: VBoxContainer, nm: String, desc: String, type: String, tier: String, need: int) -> void:
	var locked := int(g.S.lv) < need
	var wd: Dictionary = D.WAGONS[type]
	var right := []
	if locked:
		right.append(lbl("Terbuka Lv. %d" % need, 24, D.C_RED))
	else:
		var cost: float = g.wagon_cost(type, tier)
		var t := "Beli %s" % D.short(cost)
		if int(wd.get("dia", 0)) > 0:
			t = "Beli %s + %d Dia" % [D.short(cost), int(wd.dia)]
		var full: bool = g.S.wagons.size() >= g.max_wagons()
		var maxed: bool = wd.has("max") and g.count_wagon(type) >= int(wd.max)
		right.append(btn(t, D.C_GREEN, func():
			g.buy_wagon(type, tier)
			_reopen(), full or maxed))
		if maxed:
			right.append(lbl("Sudah punya", 20, D.C_TEXT, true))
	_row(list, _wagon_icon({"type": type, "tier": tier}), nm, desc, right, locked)


# ---------- Pengaturan
func _sheet_settings(title: Label, info: Label, list: VBoxContainer) -> void:
	title.text = "Pengaturan"
	var st: Dictionary = g.S.stats
	list.add_child(lbl("Hari ke-%d · Penumpang %d · Pesanan dilayani %d · Pengacau ditangani %d · Total pendapatan %s" % [int(g.S.day), int(st.pass), int(st.served), int(st.caught), D.rp(float(st.earned))], 26, D.C_TEXT, true))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	for v in [1, 2, 3]:
		hb.add_child(btn("Kecepatan x%d" % v, D.C_YELLOW if int(g.speed) == v else D.C_CREAM2, func():
			g.set_speed(float(v))
			_reopen()))
	list.add_child(hb)
	var hb2 := HBoxContainer.new()
	hb2.add_theme_constant_override("separation", 12)
	hb2.add_child(btn("Jeda" if not g.paused else "Lanjutkan", D.C_BLUE, func():
		g.paused = not g.paused
		_reopen()))
	hb2.add_child(btn("Layar penuh", D.C_BLUE, func():
		var m := DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if m == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)))
	hb2.add_child(btn("Simpan", D.C_GREEN, func():
		g.save()
		toast("Tersimpan")))
	list.add_child(hb2)
	list.add_child(btn("Peranmu: %s — ganti peran" % D.CREW[g.prole()].name, D.C_ORANGE, func(): open_sheet("role")))
	var on: bool = g.comfort()
	list.add_child(btn("Mode Nyaman: " + ("AKTIF" if on else "MATI"), D.C_GREEN if on else D.C_CREAM2, func():
		g.set_comfort(not g.comfort())
		toast("Mode Nyaman aktif" if g.comfort() else "Mode Nyaman mati: efek gerak penuh")
		_reopen()))
	var cl := lbl("Mode Nyaman mengurangi gerakan yang bisa bikin pusing: tanpa getaran kereta, rel & pemandangan bergeser pelan, zoom berubah pelan (dekat saat melaju, jauh saat di stasiun).", 24, Color("7a6050"), true)
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cl.custom_minimum_size.x = 400
	list.add_child(cl)
	list.add_child(lbl("Kontrol PC: seret untuk geser · roda mouse untuk zoom · A/D atau panah · 1/2/3 kecepatan · Spasi jeda", 24, Color("7a6050"), true))
	list.add_child(lbl("HP: geser dengan satu jari · cubit untuk zoom · tahan & seret penumpang ke gerbong", 24, Color("7a6050"), true))
	list.add_child(btn("Mulai ulang dari awal", D.C_PINK, func():
		popup("Hapus progress?", "Semua gerbong, kru & uang akan hilang.", "Ya, mulai ulang", func(): g.reset_game())))


func _sheet_troli(title: Label, info: Label, list: VBoxContainer) -> void:
	title.text = "Menu Troli"
	info.text = "Isi %d / %d   " % [g.loadout_total(), D.TROLLEY_CAP]
	var tip := lbl("Pilih makanan & minuman yang dibawa troli. Isi troli diambil di Gerbong Restorasi (tombol aksi \"Isi keranjang\"), lalu antar ke penumpang. Pesanan yang tidak ada di troli harus diambil lagi.", 24, Color("7a6050"), true)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 400
	list.add_child(tip)
	var groups := [["minum", "Minuman"], ["camilan", "Camilan"], ["makan", "Makanan Berat"]]
	for gr in groups:
		if not g.item_open("nasi" if gr[0] == "makan" else "kopi"):
			list.add_child(lbl("%s  ·  terbuka Lv. %d" % [gr[1], D.LV_FOOD if gr[0] == "makan" else D.LV_DRINK], 28, Color("a9917c")))
			continue
		list.add_child(lbl(gr[1], 32))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		list.add_child(grid)
		for it in D.CART_ITEMS:
			var idt: Dictionary = D.ITEMS[it]
			if idt.get("kind", "") != gr[0]:
				continue
			var n: int = int(g.loadout().get(it, 0))
			var pc := PanelContainer.new()
			pc.add_theme_stylebox_override("panel", sb(Color("fffaf0") if n == 0 else Color("fff0c8"), 20, 3, false))
			pc.custom_minimum_size = Vector2(470, 0)
			grid.add_child(pc)
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			pc.add_child(hb)
			var tr := TextureRect.new()
			tr.texture = Spr.icon(it, 96)
			tr.custom_minimum_size = Vector2(84, 84)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			hb.add_child(tr)
			var vb := VBoxContainer.new()
			vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vb.alignment = BoxContainer.ALIGNMENT_CENTER
			hb.add_child(vb)
			var nm := lbl(idt.name, 24)
			nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(nm)
			vb.add_child(lbl(D.rp(float(idt.price)), 22, Color("7a6050"), true))
			hb.add_child(btn("-", D.C_CREAM2, func():
				g.set_loadout(it, -1)
				_reopen(), n == 0, 28))
			hb.add_child(lbl(str(n), 30))
			hb.add_child(btn("+", D.C_GREEN, func():
				g.set_loadout(it, 1)
				_reopen(), g.loadout_total() >= D.TROLLEY_CAP, 28))


func _role_lock(role: String) -> String:
	var need := int(D.CREW[role].lv)
	return "Terbuka Lv. %d" % need if int(g.S.lv) < need else "Selesaikan misi Lv. %d" % need


func _sheet_role(title: Label, info: Label, list: VBoxContainer) -> void:
	title.text = "Pilih Peranmu"
	info.text = ""
	list.add_child(lbl("Jalankan karakter utama dengan joystick kiri (PC: A/D), tekan tombol aksi (PC: E) untuk mengerjakan tugas di dekatmu. Kamu hanya bisa mengerjakan job desk peranmu; tugas lain dikerjakan kru yang kamu rekrut.", 24, Color("7a6050"), true))
	list.get_child(list.get_child_count() - 1).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for r in g.PLAY_ROLES:
		var cd: Dictionary = D.CREW[r]
		var cur: bool = g.prole() == r
		var jobs := []
		for it in D.ITEMS:
			if r in D.ITEMS[it].roles: jobs.append(D.ITEMS[it].name.to_lower())
		if "clean" in cd.cat: jobs.append("menyapu sampah & muntahan")
		if "repair" in cd.cat: jobs.append("memperbaiki kerusakan")
		if "kacau" in cd.cat: jobs.append("menangani semua pengacau")
		elif "kacau_tiket" in cd.cat: jobs.append("menangkap penumpang gelap & pemalsu tiket")
		elif "kacau_bagasi" in cd.cat: jobs.append("menangkap pencuri bagasi & penyelundup")
		if r in D.HOSTS: jobs = D.HOST_TASKS.map(func(t2): return t2.to_lower())
		if g.STATION_CREW.has(r): jobs = ["membuat " + ", ".join(g.STATION_CREW[r].map(func(i): return D.ITEMS[i].name.to_lower())) + " di Gerbong Restorasi"]
		var desc: String = cd.desc + "\nJob desk: " + ", ".join(jobs)
		if not g.role_open(r):
			_row(list, _portrait(r), cd.name, cd.desc, [lbl(_role_lock(r), 24, D.C_RED)], true)
			continue
		var right := [btn("Dipakai" if cur else "Pilih", D.C_YELLOW if cur else D.C_GREEN, func():
			g.set_player_role(r)
			close_sheet(), cur)]
		_row(list, _portrait("pemain" if r == "pramugari" else r), cd.name, desc, right)


# ---------------------------------------------------------------- popup
func popup(t: String, msg: String, ok_text := "Oke", ok_cb := Callable(), tex: Texture2D = null) -> void:
	if _pop_wait(popup.bind(t, msg, ok_text, ok_cb, tex)): return
	var dim := ColorRect.new()
	dim.color = Color(0.15, 0.1, 0.06, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	_full(dim)
	var pn := PanelContainer.new()
	var pst: StyleBoxFlat = sb(D.C_CREAM, 34, 6)
	pst.set_content_margin_all(44)
	pn.add_theme_stylebox_override("panel", pst)
	pn.anchor_left = 0.5
	pn.anchor_right = 0.5
	pn.anchor_top = 0.5
	pn.anchor_bottom = 0.5
	pn.offset_left = -480
	pn.offset_right = 480
	pn.offset_top = -280
	pn.offset_bottom = 280
	dim.add_child(pn)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 24)
	pn.add_child(hb)
	if tex:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(220, 340)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(tr)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 16)
	hb.add_child(vb)
	var tl := lbl(t, 54, Color("a0522d"))
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tl)
	var m := lbl(msg, 32, D.C_TEXT, true)
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(m)
	var was_paused: bool = g.paused
	g.paused = true
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 12)
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(bh)
	bh.add_child(btn(ok_text, D.C_GREEN, func():
		g.paused = was_paused
		dim.queue_free()
		if ok_cb.is_valid(): ok_cb.call()
		_pop_done()))
	if ok_cb.is_valid():
		bh.add_child(btn("Batal", D.C_CREAM2, func():
			g.paused = was_paused
			dim.queue_free()
			_pop_done()))


func kacau_intro(id: String) -> void:
	if _pop_wait(kacau_intro.bind(id)): return
	var kd: Dictionary = D.KACAU[id]
	var roles := []
	for role in D.CREW_ORDER:
		for c in D.CREW[role].cat:
			if c in kd.by and not (role in roles):
				roles.append(role)
	var dim := ColorRect.new()
	dim.color = Color(0.15, 0.1, 0.06, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	_full(dim)
	var pn := PanelContainer.new()
	var pst: StyleBoxFlat = sb(D.C_CREAM, 34, 6)
	pst.set_content_margin_all(30)
	pn.add_theme_stylebox_override("panel", pst)
	pn.anchor_left = 0.5
	pn.anchor_right = 0.5
	pn.anchor_top = 0.5
	pn.anchor_bottom = 0.5
	pn.offset_left = -560
	pn.offset_right = 560
	pn.offset_top = -300
	pn.offset_bottom = 300
	dim.add_child(pn)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 34)
	pn.add_child(hb)
	# kiri: kartu gambar pengacau (pose beraksi) berlatar merah muda + tanda !
	var card := PanelContainer.new()
	var cst: StyleBoxFlat = sb(Color("f8d9cf"), 28, 4, false)
	cst.set_content_margin_all(14)
	card.add_theme_stylebox_override("panel", cst)
	card.custom_minimum_size = Vector2(330, 0)
	hb.add_child(card)
	var tr := TextureRect.new()
	var ak := "kacau_" + id
	tr.texture = Npc.art_tex(ak, "bekerja") if Npc.ART.has(ak) else _portrait("", id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.add_child(tr)
	var bang := lbl("!", 46, Color.WHITE)
	bang.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bang.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bang.add_theme_stylebox_override("normal", sb(D.C_RED, 30, 4, false))
	bang.custom_minimum_size = Vector2(60, 60)
	bang.size_flags_horizontal = Control.SIZE_SHRINK_END
	bang.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.add_child(bang)
	# kanan: label, nama, deskripsi, siapa yang bisa menangani, tombol
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	hb.add_child(vb)
	var tag := lbl("  PENGACAU BARU  ", 22, Color.WHITE)
	tag.add_theme_stylebox_override("normal", sb(D.C_RED, 18, 0, false))
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(tag)
	vb.add_child(lbl(kd.name, 56, Color("a0522d")))
	var m := lbl(kd.desc, 28, D.C_TEXT, true)
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(m)
	var sep := ColorRect.new()
	sep.color = Color(D.C_LINE, 0.25)
	sep.custom_minimum_size = Vector2(0, 3)
	vb.add_child(sep)
	vb.add_child(lbl("Cara menangani", 26, Color("a0522d")))
	if kd.has("fix"): roles.append(kd.fix)
	var how := lbl("Ketuk tanda ! di atas kepalanya untuk menangkapnya sendiri. Kru yang bisa membantu:", 24, D.C_TEXT, true)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(how)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 8)
	vb.add_child(chips)
	for r in roles:
		var chip := PanelContainer.new()
		var chs: StyleBoxFlat = sb(D.C_CREAM2, 22, 3, false)
		chs.set_content_margin_all(6)
		chs.content_margin_right = 14
		chip.add_theme_stylebox_override("panel", chs)
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 6)
		chip.add_child(ch)
		var ft := TextureRect.new()
		ft.texture = _portrait(r)
		ft.custom_minimum_size = Vector2(40, 52)
		ft.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ft.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ch.add_child(ft)
		# pengacau yang merusak gerbong: jelas siapa yang menangkap & siapa yang memperbaiki
		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", -4)
		tv.add_child(lbl(D.CREW[r].name, 22))
		if kd.has("fix"): tv.add_child(lbl("memperbaiki" if r == kd.fix else "menangkap", 18, Color("7a6050"), true))
		ch.add_child(tv)
		chips.add_child(chip)
	var was_paused: bool = g.paused
	g.paused = true
	var ok := btn("Siap!", D.C_GREEN, func():
		g.paused = was_paused
		dim.queue_free()
		_pop_done())
	ok.custom_minimum_size = Vector2(220, 74)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	vb.add_child(ok)
