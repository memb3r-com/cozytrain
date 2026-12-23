extends Control
## Mode Decor: hias satu gerbong. Ketuk kartu untuk memasang (atau tahan & tarik ke atas), geser item
## di gerbong untuk memindahkan, ketuk item untuk membalik / menyimpan ke gudang. Waktu permainan dijeda.
var g
var ui
var wi := 1                  # nomor gerbong (1..n)
var cat := "kursi"
var sel: Array = []          # item terpilih (elemen w.decor.items)
var _drag := false
var _off := Vector2.ZERO
var _moved := false
var _press := Vector2.ZERO
var _hidden: Array = []
var _frozen: Array = []
var _cam0 := Vector2.ZERO
var _zoom0 := Vector2.ONE
var _paused0 := false
var _mod0 := Color.WHITE
var _new_from := ""          # item baru yang sedang ditarik dari kartu
var panel: PanelContainer
var lb_name: Label
var lb_cozy: Label
var lb_money: Label
var tabs_box: HBoxContainer
var sc: ScrollContainer
var cards: HBoxContainer
var bar: HBoxContainer
var _cd := ""                # kartu yang sedang ditekan
var _cp := Vector2.ZERO
var _sx0 := 0.0
var _cmode := 0              # 0 ketuk, 1 geser daftar, 2 menarik item
const PANEL_H := 336.0


func open(i: int) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = ui.theme_ui
	mouse_filter = Control.MOUSE_FILTER_STOP
	_paused0 = g.paused
	g.paused = true
	_cam0 = g.cam.position
	_zoom0 = g.cam.zoom
	_mod0 = g.cmod.color
	g.cmod.color = Color.WHITE
	# orang, troli, sampah & bola lampu malam disembunyikan supaya gerbongnya terlihat jelas
	for n in g.root.get_children() + g.waiting + g.passengers + g.crew + g.kacau + [g.player]:
		if is_instance_valid(n) and n.is_processing() and not (n in [g.tb, g.tm, g.tf]):
			n.set_process(false)
			_frozen.append(n)
	for n in g.root.get_children() + g.waiting + g.passengers + [g.world_fx, g.fx_node]:
		if is_instance_valid(n) and n is Node2D and n.visible and not (n in [g.tb, g.tm, g.tf]):
			n.visible = false
			_hidden.append(n)
	_build()
	go_wagon(i, true)


func close() -> void:
	for n in _hidden:
		if is_instance_valid(n): n.visible = true
	for n in _frozen:
		if is_instance_valid(n): n.set_process(true)
	g.cmod.color = _mod0
	g.cam.zoom = _zoom0
	g.cam.position = _cam0
	g.paused = _paused0
	g.save()
	ui.root.visible = true
	ui.decor = null
	queue_free()


func _w() -> Dictionary: return g.S.wagons[wi - 1]
func _d() -> Dictionary: return Decor.of(_w())
func _k() -> String: return Decor.key(wi)


## Gerbong yang bisa dihias
func _list() -> Array:
	var out := []
	for i in g.S.wagons.size():
		if Decor.key(i + 1) != "": out.append(i + 1)
	return out


func go_wagon(i: int, now := false) -> void:
	var l := _list()
	if l.is_empty(): return
	if not (i in l):
		var b: int = l[0]
		for v in l:
			if absi(v - i) < absi(b - i): b = v
		i = b
	wi = i
	sel = []
	if not Decor.has_seats(_k()) and cat in ["kursi", "meja"]: cat = "lampu"
	if now: _place_cam(1.0)
	refresh()


func _place_cam(t: float) -> void:
	var vs := get_viewport_rect().size
	var z := minf((vs.x - 90.0) / (D.CAR_W + 30.0), (vs.y - PANEL_H - 150.0) / 500.0)
	var sy := 118.0 + (vs.y - PANEL_H - 130.0) / 2.0
	var p := Vector2(Train.car_x(wi) + Train.car_w(wi) / 2.0, 547.0 + (vs.y / 2.0 - sy) / z)
	g.cam.zoom = g.cam.zoom.lerp(Vector2(z, z), t)
	g.cam.position = g.cam.position.lerp(p, t)


func _process(dt: float) -> void:
	_place_cam(clampf(dt * 9.0, 0, 1))
	queue_redraw()


# ---------------------------------------------------------------- koordinat
func _to_img(p: Vector2) -> Vector2:
	var k := _k()
	var a: Dictionary = Train.WART[k]
	var w: Vector2 = g.get_viewport().get_canvas_transform().affine_inverse() * p - g.root.position
	return (w - Train.art_pt(wi, k, float(a.ox), float(a.oy))) / Train.art_scale(wi, k)


func _to_scr(p: Vector2) -> Vector2:
	var k := _k()
	var a: Dictionary = Train.WART[k]
	return g.get_viewport().get_canvas_transform() * (Train.art_pt(wi, k, float(a.ox), float(a.oy)) + p * Train.art_scale(wi, k) + g.root.position)


## Item teratas di titik p (karpet dipilih paling akhir)
func _pick(p: Vector2) -> Array:
	var best := []
	var bz := -1.0
	for it in _d().items:
		if not Decor.ITEMS.has(it[0]): continue
		var r := Decor.rect(it)
		if not r.grow(7).has_point(p): continue
		var o: float = Decor.ORDER[Decor.ITEMS[it[0]].zone] * 1000.0 + float(it[2])
		if o >= bz:
			bz = o
			best = it
	return best


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			var p := _to_img(ev.position)
			_press = ev.position
			_moved = false
			sel = _pick(p)
			_drag = not sel.is_empty()
			if _drag: _off = Vector2(float(sel[1]), float(sel[2])) - p
			_bar()
		else:
			_drag = false
			if _moved: _score()
		accept_event()
	elif ev is InputEventMouseMotion and _drag and not sel.is_empty():
		if ev.position.distance_to(_press) > 8: _moved = true
		if _moved: _move(ev.position)
		accept_event()


func _move(sp: Vector2) -> void:
	var p := _to_img(sp) + _off
	sel[1] = p.x
	sel[2] = p.y
	Decor.snap(_k(), _d(), sel)
	if sel[0] == "rak_buku": _resnap()
	Decor.touch()


## Barang di atas meja / rak / kursi ikut menyesuaikan setelah rak digeser atau kursi diganti
func _resnap() -> void:
	for it in _d().items:
		if Decor.ITEMS[it[0]].zone in ["table", "pillow"]: Decor.snap(_k(), _d(), it)


func _draw() -> void:
	if sel.is_empty(): return
	var r := Decor.rect(sel)
	var a := _to_scr(r.position)
	var b := _to_scr(r.end)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1, 0.93, 0.6, 0.14)
	st.border_color = Color("fff4b0")
	st.set_border_width_all(5)
	st.set_corner_radius_all(14)
	var o: StyleBoxFlat = st.duplicate()
	o.bg_color = Color(0, 0, 0, 0)
	o.border_color = D.C_LINE
	o.set_border_width_all(9)
	draw_style_box(o, Rect2(a, b - a).grow(11))
	draw_style_box(st, Rect2(a, b - a).grow(9))


# ---------------------------------------------------------------- tampilan
func _build() -> void:
	var m: Vector4 = Vector4(ui.root.offset_left, ui.root.offset_top, -ui.root.offset_right, -ui.root.offset_bottom)     # area aman layar
	# baris atas: pindah gerbong, nilai kenyamanan, uang, selesai
	var top := HBoxContainer.new()
	top.anchor_right = 1
	top.offset_left = 24 + m.x
	top.offset_right = -24 - m.z
	top.offset_top = 18 + m.y
	top.offset_bottom = 98 + m.y
	top.add_theme_constant_override("separation", 14)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	top.add_child(_mini("<", D.C_CREAM, func(): _step(-1), 76))
	var np: PanelContainer = ui.pill()
	lb_name = ui.lbl("", 30)
	lb_name.custom_minimum_size.x = 420
	lb_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	np.add_child(lb_name)
	top.add_child(np)
	top.add_child(_mini(">", D.C_CREAM, func(): _step(1), 76))
	var cp: PanelContainer = ui.pill()
	var ch := HBoxContainer.new()
	ch.add_child(ui.icon_rect("heart", 44))
	lb_cozy = ui.lbl("", 28)
	ch.add_child(lb_cozy)
	cp.add_child(ch)
	top.add_child(cp)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(sp)
	var mp: PanelContainer = ui.pill()
	var mh := HBoxContainer.new()
	mh.add_child(ui.icon_rect("coin", 44))
	lb_money = ui.lbl("", 28)
	mh.add_child(lb_money)
	mp.add_child(mh)
	top.add_child(mp)
	top.add_child(_mini("Selesai", D.C_GREEN, func(): close(), 190))
	# tombol untuk item terpilih, tepat di atas panel
	bar = HBoxContainer.new()
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1
	bar.anchor_bottom = 1
	bar.offset_left = -420
	bar.offset_right = 420
	bar.offset_top = -PANEL_H - m.w - 86
	bar.offset_bottom = -PANEL_H - m.w - 12
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 12)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	# panel bawah: kategori + kartu item
	panel = PanelContainer.new()
	var st: StyleBoxFlat = ui.sb(D.C_CREAM, 34, 5)
	st.corner_radius_bottom_left = 0
	st.corner_radius_bottom_right = 0
	st.content_margin_left = 24 + m.x
	st.content_margin_right = 24 + m.z
	st.content_margin_top = 16
	st.content_margin_bottom = 12 + m.w
	panel.add_theme_stylebox_override("panel", st)
	panel.anchor_right = 1
	panel.anchor_top = 1
	panel.anchor_bottom = 1
	panel.offset_top = -PANEL_H - m.w
	panel.offset_bottom = 6
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	tabs_box = HBoxContainer.new()
	tabs_box.add_theme_constant_override("separation", 10)
	vb.add_child(tabs_box)
	sc = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	vb.add_child(sc)
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(cards)
	ui.root.visible = false


func _mini(t: String, c: Color, cb: Callable, w := 0) -> Button:
	var b: Button = ui.btn(t, c, cb, false, 28)
	b.custom_minimum_size = Vector2(w, 72)
	return b


func _step(d: int) -> void:
	var l := _list()
	go_wagon(l[posmod(l.find(wi) + d, l.size())])


func _score() -> void:
	lb_cozy.text = "Nyaman +%d" % Decor.cozy(_w())
	lb_money.text = D.short(float(g.S.money)) if absf(float(g.S.money)) >= 1e6 else D.rp(float(g.S.money)).replace("Rp ", "")


func refresh(keep_scroll := false) -> void:
	lb_name.text = "%d. %s" % [wi, D.wagon_name(_w())]
	_score()
	_bar()
	var x := sc.scroll_horizontal
	for c in tabs_box.get_children(): c.queue_free()
	for ct in Decor.CATS:
		if ct[0] in ["kursi", "meja"] and not Decor.has_seats(_k()): continue
		var id: String = ct[0]
		var b: Button = ui.btn(ct[1], D.C_ORANGE if id == cat else D.C_CREAM2, func():
			cat = id
			refresh(), false, 26)
		b.custom_minimum_size = Vector2(150, 60)
		tabs_box.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_box.add_child(sp)
	tabs_box.add_child(ui.btn("Susunan awal", D.C_CREAM2, func(): _reset(), false, 24))
	for c in cards.get_children(): c.queue_free()
	if cat in ["kursi", "meja"]:
		var tbl: Dictionary = Decor.SEATS if cat == "kursi" else Decor.TABLES
		for id in tbl: _card(id, tbl[id])
	else:
		var ids := []
		for id in Decor.ITEMS:
			if Decor.ITEMS[id].cat == cat and Decor.allowed(_k(), id): ids.append(id)
		# yang ada di gudang tampil paling depan
		ids.sort_custom(func(a, b):
			var sa: bool = g.decor_stock(a) > 0
			var sb2: bool = g.decor_stock(b) > 0
			return sa and not sb2 if sa != sb2 else Decor.ITEMS.keys().find(a) < Decor.ITEMS.keys().find(b))
		for id in ids: _card(id, Decor.ITEMS[id])
	if keep_scroll: sc.set_deferred("scroll_horizontal", x)
	else: sc.set_deferred("scroll_horizontal", 0)


func _card(id: String, inf: Dictionary) -> void:
	var locked := int(g.S.lv) < int(inf.get("lv", 1))
	var used := false
	var price := ""
	if cat == "kursi" or cat == "meja":
		used = _d()["seat" if cat == "kursi" else "table"] == id
		price = "Dipakai" if used else ("Punya" if g.decor_owned(cat, id) else D.short(float(inf.price)))
	else:
		var n: int = g.decor_stock(id)
		price = "Gudang: %d" % n if n > 0 else D.short(float(inf.price))
	if locked: price = "Level %d" % int(inf.lv)
	var c := PanelContainer.new()
	var st: StyleBoxFlat = ui.sb(Color("fffaf0") if not used else Color("e3f3d6"), 22, 6 if used else 4, false)
	if used: st.border_color = Color("5fa36a")
	st.set_content_margin_all(10)
	c.add_theme_stylebox_override("panel", st)
	c.custom_minimum_size = Vector2(196, 0)
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(e): _card_input(e, id, locked, c))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(v)
	var t := TextureRect.new()
	t.texture = Decor.icon("kursi_" + id if cat == "kursi" else (inf.top if cat == "meja" else id))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if locked: t.modulate = Color(0.55, 0.5, 0.45, 0.6)
	v.add_child(t)
	if cat == "meja":
		var lg := TextureRect.new()
		lg.texture = Decor.icon(inf.leg)
		lg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lg.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lg.size_flags_stretch_ratio = 3.0
		lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lg.modulate = t.modulate
		v.add_child(lg)
	var nm: Label = ui.lbl(inf.name, 20, D.C_TEXT, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(nm)
	var pr: Label = ui.lbl(price, 24, D.C_RED if locked else (Color("4c8a4f") if price.begins_with("Gudang") or price in ["Punya", "Dipakai"] else D.C_TEXT))
	pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pr)
	cards.add_child(c)


## Kartu: ketuk = pasang di tengah gerbong; tarik ke atas = langsung ditaruh di tempat jari dilepas; geser samping = gulir
func _card_input(e: InputEvent, id: String, locked: bool, card: Control) -> void:
	if not (e is InputEventMouse): return
	# posisi dihitung dari kartu: tetap benar saat tampilan diputar (HP dipegang tegak)
	var gp: Vector2 = card.get_global_transform() * (e as InputEventMouse).position
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_cd = id
			_cp = gp
			_sx0 = sc.scroll_horizontal
			_cmode = 0
		elif _cd != "":
			_cd = ""
			if _cmode == 0:
				if locked: _note("%s terbuka di Level %d" % [_inf(id).name, int(_inf(id).lv)])
				elif cat in ["kursi", "meja"]: _style(id)
				else: _add(id, _free_x(id))
			elif _cmode == 2 and not sel.is_empty():
				if gp.y > panel.global_position.y:
					_store(true)               # dilepas lagi di panel: batal
				else:
					_new_from = ""
					refresh(true)
	elif e is InputEventMouseMotion and _cd != "":
		var d: Vector2 = gp - _cp
		if _cmode == 0:
			if -d.y > 26 and absf(d.y) > absf(d.x) * 0.7 and not locked and not (cat in ["kursi", "meja"]):
				if _add(id, 700.0, false):
					_cmode = 2
					_new_from = id
					_off = Vector2(0, Decor.reg(id).size.y * (0.5 if Decor.ITEMS[id].zone != "ceil" else -0.5))
				else: _cd = ""
			elif absf(d.x) > 14: _cmode = 1
		if _cmode == 1: sc.scroll_horizontal = int(_sx0 - d.x)
		elif _cmode == 2: _move(gp)


func _inf(id: String) -> Dictionary:
	return Decor.SEATS[id] if cat == "kursi" else (Decor.TABLES[id] if cat == "meja" else Decor.ITEMS[id])


## Cari tempat kosong untuk item baru
func _free_x(id: String) -> float:
	var k := _k()
	var z: String = Decor.ITEMS[id].zone
	var cand := []
	if z == "table":
		for s in Decor.surfaces(k, _d()): cand.append(s[0])
	elif z == "pillow":
		for s in Decor.seat_spots(k, _d().seat): cand.append(s.pass)
	else:
		for n in 40: cand.append(690.0 + (n / 2 + n % 2) * 32.0 * (1 if n % 2 == 0 else -1))
	for x in cand:
		var it := [id, x, 200.0 if z != "floor" else 390.0, 0]
		Decor.snap(k, _d(), it)
		var r := Decor.rect(it).grow(-3)
		var ok := true
		for o in _d().items:
			if Decor.ITEMS[o[0]].zone == z and Decor.rect(o).intersects(r):
				ok = false
				break
		if ok: return x
	return 690.0 if cand.is_empty() else float(cand[0])


func _add(id: String, x: float, rf := true) -> bool:
	if _d().items.size() >= Decor.MAX_ITEMS:
		_note("Gerbong ini sudah penuh hiasan")
		return false
	if not g.decor_take(id):
		_note("Uang tidak cukup (%s)" % D.rp(float(Decor.ITEMS[id].price)))
		return false
	var z: String = Decor.ITEMS[id].zone
	var it := [id, x, {"floor": 390.0, "rug": 414.0, "ceil": 48.0, "wall": 180.0}.get(z, 200.0), 0]
	Decor.snap(_k(), _d(), it)
	_d().items.append(it)
	Decor.touch()
	sel = it
	if rf: refresh(true)
	else: _score()
	return true


func _style(id: String) -> void:
	var f := "seat" if cat == "kursi" else "table"
	if _d()[f] == id: return
	if not g.decor_buy_style(cat, id):
		_note("Uang tidak cukup (%s)" % D.rp(float(_inf(id).price)))
		return
	_d()[f] = id
	_resnap()
	Decor.touch()
	refresh(true)


## Item terpilih kembali ke gudang (bisa dipasang lagi gratis, di gerbong mana pun)
func _store(quiet := false) -> void:
	if sel.is_empty(): return
	var id: String = sel[0]
	for i in _d().items.size():
		if is_same(_d().items[i], sel):
			_d().items.remove_at(i)
			break
	g.decor_store(id)
	sel = []
	if id == "rak_buku": _resnap()
	Decor.touch()
	if not quiet: _note("%s disimpan di gudang" % Decor.ITEMS[id].name)
	refresh(true)


func _reset() -> void:
	g.decor_reset(_w())
	sel = []
	_note("Susunan awal dipasang lagi")
	refresh()


func _bar() -> void:
	for c in bar.get_children(): c.queue_free()
	if sel.is_empty():
		var h: PanelContainer = ui.pill()
		h.add_child(ui.lbl("Geser item untuk memindahkan · ketuk kartu untuk memasang", 24, D.C_TEXT, true))
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(h)
		return
	var p: PanelContainer = ui.pill()
	p.add_child(ui.lbl(Decor.ITEMS[sel[0]].name, 26))
	bar.add_child(p)
	if Decor.ITEMS[sel[0]].zone != "pillow":
		bar.add_child(_mini("Balik", D.C_BLUE, func():
			sel[3] = 1 - int(sel[3])
			Decor.touch(), 130))
	bar.add_child(_mini("Simpan ke gudang", D.C_PINK, func(): _store(), 260))


var _note_l: Control = null
func _note(t: String) -> void:
	if _note_l and is_instance_valid(_note_l): _note_l.queue_free()
	var p: PanelContainer = ui.pill()
	p.add_child(ui.lbl(t, 28))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = 122
	_note_l = p
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)
