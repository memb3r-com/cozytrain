extends Node2D
## Inti Cozy Train: waktu & rute, ekonomi, otak penumpang/kru/pengacau, input, simpan.

const TrainDraw := preload("res://scripts/train.gd")
const GroundDraw := preload("res://scripts/ground.gd")
const BgDraw := preload("res://scripts/bg.gd")
const UiScript := preload("res://scripts/ui.gd")

var S := {}
var font: Font
var font_b: Font
var speed := 1.0
var paused := false
var night := 0.0
var travel := 0.0
var vtravel := 0.0        # jarak untuk gambar (rel, pemandangan, roda); lebih pelan di Mode Nyaman
var plat_off := 0.0
var plat_back: Node2D
var view_l := 0.0
var view_r := 1920.0

var cam: Camera2D
var root: Node2D            # isi kereta (ikut bergoyang)
var tb: Node2D              # lapis belakang
var tm: Node2D              # lapis tengah
var tf: Node2D              # lapis depan
var plat_node: Node2D
var world_fx: Node2D
var cmod: CanvasModulate
var ui
var lights: Array = []

var passengers: Array = []  # di dalam kereta
var waiting: Array = []     # di peron
var crew: Array = []
var kacau: Array = []
var trash: Array = []       # {x, wi, node, claim, vomit}
var dmg: Array = []         # {x, wi, claim, sab}
var seat_occ := {}          # "wi:si" -> Npc
var player: Npc
var player_q: Array = []

var _spawn_left := 0
var _spawn_t := 0.0
var _board_t := 0.0
var _save_t := 0.0
var _last_banner := ""
var _intro_queue: Array = []
var _fresh := false
var _args := {}

# input
var _touches := {}
var _pinch_d := 0.0
var _press := false
var _press_pos := Vector2.ZERO
var _press_t := 0
# geser kamera halus: kecepatan lempar (inersia) & waktu sejak terakhir digeser manual
var _pan_vel := 0.0
var _pan_t := 0
var _pan_idle := 99.0
var _moved := false
var _drag_p: Npc = null        # penumpang yang sedang diangkat (hold & drop)
var _drag_home := Vector2.ZERO
var _drag_seat := false        # diangkat dari kursinya di dalam kereta
var _hold_p: Npc = null        # calon diangkat: ditekan, menunggu tahan / geser
const HOLD_MS := 280
# zoom otomatis: dekat saat kereta melaju, jauh saat masuk stasiun
var auto_zoom := true
var _zoom_tgt := 0.9
var _zoom_manual_t := 0.0
const ZOOM_RUN := 2.1        # saat melaju: dalam gerbong memenuhi layar (rel & langit tidak terlihat)
const ZOOM_STATION := 1.0
var _mouse_w := Vector2.ZERO
var _last_mouse := Vector2.ZERO
const TrolleyNode := preload("res://scripts/trolley.gd")
var trolleys := {}             # Npc -> troli miliknya
var _bag_p: Npc = null         # penumpang yang tasnya sedang diangkat ke rak
var _bgl: CanvasLayer


# ================================================================ siap
func _ready() -> void:
	randomize()
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_fresh = _args.has("fresh")
	font = load("res://assets/fonts/Fredoka-Medium.woff2")
	font_b = load("res://assets/fonts/Fredoka-SemiBold.woff2")
	_build_scene()
	if not _fresh and _load():
		pass
	else:
		_new_game()
	if _args.has("at"):
		var hm: PackedStringArray = str(_args.at).split(":")
		S.min = float(hm[0]) * 60 + (float(hm[1]) if hm.size() > 1 else 0.0)
	if _args.has("speed"):
		speed = float(_args.speed)
	Train.ws = S.wagons
	if _args.has("sheets"):
		_bgl.visible = false
		RenderingServer.set_default_clear_color(Color("fbf3e4"))
		S.min = 12 * 60.0
		_export_sheets.call_deferred(str(_args.sheets))
		return
	if _args.has("lv"): _setup_level(int(_args.lv))
	if _args.has("role"): S.prole = str(_args.role)
	if _order() != range(S.wagons.size()):
		S.wagons = _sorted_wagons()
		S.lights_off = {}
		S.doors = {}
	Train.ws = S.wagons
	_ensure_staff()
	_rebuild_lights()
	_spawn_crew_all()
	trim_hosts()
	_spawn_player()
	_setup_play()
	# kereta tidak pernah kosong (min. 70% kursi terisi); hari pertama penumpangnya naik dari peron
	if S.tut.get("hello", false) or int(S.lv) > 1: _ensure_fill()
	if S.phase == "stop":
		_spawn_left = _plat_count()
	ui = UiScript.new()
	ui.g = self
	add_child(ui)
	ui.build()
	cam.position = Vector2(1100, 600)
	_clamp_cam()
	if not S.tut.get("hello", false):
		S.tut.hello = true
		banner("Selamat datang! Sapa penumpang & tunjukkan kursinya.")
		if not _args.has("nointro"): ui.level_popup(int(S.lv))
	if _args.has("demo"):
		_demo()
	if _args.has("auto"):
		S.auto_serve = true
		S.auto_clean = true
	ui.refresh_speed()
	ui._nav_style()
	if _old_save and not _args.has("nointro"): ui.level_popup(int(S.lv))
	if _args.has("lvlog"): _lvlog()
	if _args.has("arrtest"): _arrtest()
	if _args.has("taptest"): _taptest()
	if _args.has("poptest"): _poptest()
	if _args.has("lvpop"): ui.level_popup(int(_args.lvpop))
	if _args.has("mispop"): ui.mission_popup(int(_args.mispop), true, 25000.0 * int(_args.mispop))
	if _args.has("lamptest"): _lamp_fail()
	if _args.has("sheet"):
		ui.open_sheet(str(_args.sheet), int(_args.get("arg", "0")))
	if _args.has("joytest"):
		var x0 := player.position.x
		joy = 1.0
		await get_tree().create_timer(2.0).timeout
		joy = 0.0
		print("JOY moved ", player.position.x - x0, " cam ", cam.position.x, " hint ", action_hint(), " role ", prole())
	if _args.has("carttest"):
		player.position.x = supply_x() + 40
		await get_tree().create_timer(0.5).timeout
		print("CART hint ", action_hint(), " sup ", supply_wagon())
		player_action()
		await get_tree().create_timer(4.0).timeout
		print("CART after ", cart(player), " hint ", action_hint())
		joy = -1.0
		await get_tree().create_timer(float(_args.get("walkt", "0.7"))).timeout
		if not _args.has("keepwalk"): joy = 0.0
	if _args.has("bagdbg"):
		await get_tree().create_timer(float(_args.bagdbg)).timeout
		for p in passengers:
			print("BAG ", p.nm, " ", p.d.get("bag", ""), " up ", p.d.get("bag_up"), " st ", p.d.state, " wi ", p.d.wi, " rack ", Train.rack(int(p.d.wi)), " pos ", p.position, " par ", p.get_parent().name)
	if _args.has("traytest"):
		await get_tree().create_timer(float(_args.traytest)).timeout
		var c := cart(player)
		for k in loadout(): c[k] = int(loadout()[k])
		var tp: Npc = null
		for p in passengers:
			if p.d.state == "seated": tp = p
		if tp:
			_clear_req(tp)
			tp.d.req = "kopi"
			tp.bubble = "kopi"
			player.position.x = tp.position.x - 200
			cam.position.x = tp.position.x
			cam_follow = false
			await get_tree().create_timer(0.5).timeout
			ui.open_tray()
			var m0 := money_int()
			drop_item("kopi", tp.global_position + Vector2(0, -100))
			print("TRAY served money +", money_int() - m0, " req ", tp.d.req, " cart ", cart(player))
		for p in passengers:
			if p != tp and p.d.state == "seated":
				_clear_req(p)
				p.d.bag = "koper_besar"
				p.d.bag_up = false
				p.d.req = "koper"
				p.bubble = "koper"
				cam.position.x = p.position.x
				break
	if _args.has("hosttest"):
		for r in ["pramugari", "pramugari", "pramugara", "pramugara"]:
			var c := {"role": r, "name": "X", "look": Spr.random_look(r)}
			S.crew.append(c)
			_spawn_crew(c)
		print("HOST before ", crew_count("pramugari"), crew_count("pramugara"))
		trim_hosts()
		print("HOST after ", crew_count("pramugari"), crew_count("pramugara"), " nodes ", crew.filter(func(c): return c.d.role in D.HOSTS).size())
	if _args.has("leavetest"):
		await get_tree().create_timer(2.0).timeout
		leave_trolley()
		joy = 1.0
		await get_tree().create_timer(1.2).timeout
		joy = 0.0
		print("LEAVE carrying ", carrying(player), " dist ", trolley_of(player).position.x - player.position.x)
	if _args.has("idletest"):
		var x0 := player.position.x
		await get_tree().create_timer(float(_args.idletest)).timeout
		print("IDLE moved ", absf(player.position.x - x0), " busy ", player.busy)
	if _args.has("saytest"):
		await get_tree().create_timer(1.0).timeout
		someone_say_test()
	if _args.has("scrolltest"):
		ui.open_sheet("crew")
		await get_tree().create_timer(0.5).timeout
		var r: Rect2 = ui.sheet_sc.get_global_rect()
		var p0 := r.get_center()
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = p0
		get_viewport().push_input(e)
		for k in 10:
			var m := InputEventMouseMotion.new()
			m.position = p0 - Vector2(0, 30 * (k + 1))
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			get_viewport().push_input(m)
			await get_tree().process_frame
		var u := InputEventMouseButton.new()
		u.button_index = MOUSE_BUTTON_LEFT
		u.position = p0 - Vector2(0, 300)
		get_viewport().push_input(u)
		await get_tree().process_frame
		print("SCROLL ", ui.sheet_sc.scroll_vertical, " open ", ui.sheet != null)
		someone_say_test()
	if _args.has("propdbg"):
		for pr in props: print("PROP ", pr.kind, " ", pr.position)
	if _args.has("decortest"):
		# foto mode Decor + uji: pasang, geser, tarik dari kartu, simpan, ganti kursi, susunan awal
		await get_tree().create_timer(2.0).timeout
		S.money = 900000.0
		S.lv = 7
		var shot := func(nm: String):
			await get_tree().create_timer(0.25).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/v/decor_%s.png" % nm)
		for wn in S.wagons: Decor.of(wn)
		for extra in str(_args.decortest).split(","):
			if extra == "sleeper" or extra == "restorasi" or extra == "panoramic": S.wagons.append({"type": extra, "lvl": 1})
			elif extra != "eko" and extra != "true": S.wagons.append({"type": "penumpang", "tier": extra, "lvl": 1})
		ui.open_decor(2)
		var du = ui.decor
		await shot.call("eko")
		var click := func(p: Vector2, q: Vector2):
			for st in [[p, true], [q, false]]:
				if not st[1]:
					for f in range(1, 9):
						var mm := InputEventMouseMotion.new()
						mm.position = _to_root(p.lerp(q, f / 8.0))
						mm.global_position = mm.position
						mm.relative = (q - p) / 8.0
						mm.button_mask = MOUSE_BUTTON_MASK_LEFT
						Input.parse_input_event(mm)
						await get_tree().process_frame
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = st[1]
				e.position = _to_root(st[0])
				e.global_position = e.position
				Input.parse_input_event(e)
				await get_tree().process_frame
		var its: Array = Decor.of(S.wagons[1]).items
		var pl: Array = its[-1]
		var p0: Vector2 = du._to_scr(Decor.rect(pl).get_center())
		await click.call(p0, p0 + Vector2(500, 10))
		print("DECOR geser ", 132, " -> ", pl[1], " y ", pl[2])
		await shot.call("geser")
		du.cat = "tanaman"
		du.refresh()
		await get_tree().create_timer(0.2).timeout
		var c0: Control = du.cards.get_child(4)
		var n0 := its.size()
		var cc := c0.get_global_rect().get_center()
		await click.call(cc, cc)
		print("DECOR ketuk kartu: ", n0, " -> ", its.size(), " ", its[-1], " uang ", S.money)
		await get_tree().create_timer(0.2).timeout
		cc = du.cards.get_child(6).get_global_rect().get_center()
		await click.call(cc, Vector2(cc.x - 100, 560))
		print("DECOR tarik kartu: ", its.size(), " ", its[-1], " uang ", S.money)
		await shot.call("tarik")
		du._store()
		print("DECOR simpan: ", its.size(), " gudang ", S.decor_inv)
		await get_tree().create_timer(0.2).timeout
		var sx: int = du.sc.scroll_horizontal
		cc = du.cards.get_child(4).get_global_rect().get_center()
		await click.call(cc, cc - Vector2(400, 0))
		print("DECOR gulir ", sx, " -> ", du.sc.scroll_horizontal)
		du.cat = "kursi"
		du._style("biru")
		du.cat = "meja"
		du._style("putih")
		await shot.call("gaya")
		du._reset()
		print("DECOR awal: ", Decor.of(S.wagons[1]).items.size(), " kursi ", Decor.of(S.wagons[1]).seat, " gudang ", S.decor_inv)
		for i in range(1, S.wagons.size() + 1):
			if i == 2 or Decor.key(i) == "": continue
			du.go_wagon(i, true)
			await shot.call("w%d" % i)
		du.close()
		await shot.call("tutup")
		print("DECOR json ", JSON.parse_string(JSON.stringify(S)).wagons[1].decor.items.size(), " jeda ", paused, " ui ", ui.root.visible)
		get_tree().quit()
	if _args.has("introtest"):
		await get_tree().create_timer(3.0).timeout
		ui.kacau_intro(str(_args.introtest))
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/intro.png")
		get_tree().quit()
	if _args.has("icontest"):
		await get_tree().create_timer(float(_args.icontest)).timeout
		auto_zoom = false
		var ps := passengers.filter(func(q): return q.d.state == "seated" and q.get_parent() == root)
		var q1: Npc = ps[0]
		q1.d.req = D.MEALS[0]
		q1.d.prep = ""
		if trolley_of(player): leave_trolley()
		for nm in ["req", "koper"]:
			if nm == "koper":
				_clear_req(q1)
				q1.d.req = "koper"
				q1.d.bag = "koper_besar"
				q1.d.bag_up = false
			player.position.x = q1.position.x - 60
			cam.position.x = q1.position.x
			_clamp_cam()
			await get_tree().create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/icon_%s.png" % nm)
		get_tree().quit()
	if _args.has("servetest"):
		# foto: nampan berisi pesanan, tas penumpang diangkat, barang di meja
		await get_tree().create_timer(float(_args.servetest)).timeout
		auto_zoom = false
		var ps := passengers.filter(func(q): return q.d.state == "seated" and q.get_parent() == root)
		var a1: Npc = ps[0]
		var a2: Npc = ps[1]
		a1.d.req = "nasi_goreng" if D.ITEMS.has("nasi_goreng") else D.MEALS[0]
		a2.d.req = "koper"
		a2.d.bag = "koper_besar"
		a2.d.bag_up = false
		for q in ps.slice(2, 8):
			q.d.tbl = D.CART_ITEMS.pick_random()
			q.d.tbl_until = float(S.min) + 999
		for pair in [[a1, "tray"], [a2, "bag"]]:
			var q: Npc = pair[0]
			player.position.x = q.position.x - 80
			player.facing = 1
			player.job = {"t": "req", "o": q}
			player.work(5.0, func(): pass)
			player._refresh()
			cam.position.x = q.position.x
			_clamp_cam()
			await get_tree().create_timer(0.4).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/serve_%s.png" % pair[1])
		get_tree().quit()
	if _args.has("kacautest"):
		# munculkan 4 pengacau di gerbong 1, foto; lalu tangkap satu (pose tertangkap + lari)
		await get_tree().create_timer(float(_args.kacautest)).timeout
		auto_zoom = false
		var xs := 0
		for id in D.KACAU_ORDER:
			_spawn_kacau(id)
			var k: Npc = kacau[kacau.size() - 1]
			k.d.wi = 1
			k.position = Vector2(Train.car_x(1) + 260 + xs * 230, D.FLOOR_Y)
			k.d.fx_t = 99.0
			xs += 1
		cam.position.x = Train.car_x(1) + 600
		_clamp_cam()
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/kac_walk.png")
		for k in kacau.duplicate():
			_kacau_leave(k, true)
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/kac_caught.png")
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/kac_run.png")
		get_tree().quit()
	if _args.has("posetest"):
		# foto tiap pose aksi karakter utama: loncat, pukul, tendang, siram, lari
		await get_tree().create_timer(float(_args.posetest)).timeout
		auto_zoom = false
		var P := player
		var snap := func(nm: String):
			cam.position.x = P.position.x
			_clamp_cam()
			await get_tree().create_timer(0.05).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/pose_%s.png" % nm)
		player_jump()
		await get_tree().create_timer(0.18).timeout
		await snap.call("loncat")
		await get_tree().create_timer(1.0).timeout
		player_punch()
		await get_tree().create_timer(0.1).timeout
		await snap.call("pukul")
		await get_tree().create_timer(0.6).timeout
		player_kick()
		await get_tree().create_timer(0.12).timeout
		await snap.call("tendang")
		await get_tree().create_timer(0.6).timeout
		P.work_art = "siram"
		P.work(1.4, func(): pass)
		await get_tree().create_timer(0.2).timeout
		await snap.call("siram")
		await get_tree().create_timer(1.5).timeout
		if carrying(P): leave_trolley()
		_key_run = true
		P.path = [P.position + Vector2(900, 0)]
		P.set_pose("walk")
		P.anim_k = 0.55
		await get_tree().create_timer(0.3).timeout
		await snap.call("lari")
		get_tree().quit()
	if _args.has("playtest"):
		await get_tree().create_timer(float(_args.playtest) if str(_args.playtest).is_valid_float() else 1.0).timeout
		var it := near_interact()
		print("PLAY near ", it.get("t"), " ", it.get("label"))
		player_jump()
		await get_tree().create_timer(0.15).timeout
		print("PLAY air ", player.air)
		# duduk
		for k in 30:
			it = near_interact()
			if it.get("t") == "sit": break
			player.position.x += 20
		print("PLAY sit? ", it.get("label"))
		if it.get("t") == "sit": do_interact(it)
		await get_tree().create_timer(0.5).timeout
		print("PLAY seat ", p_seat, " pose ", player.pose)
		player_stand_up()
		# pukul penumpang terdekat
		var tgt: Npc = null
		for p in passengers:
			if p.get_parent() == root: tgt = p
		if tgt:
			player.position.x = tgt.position.x - 60
			player.facing = 1
			var m0: float = float(tgt.d.mood)
			player_punch()
			await get_tree().create_timer(0.4).timeout
			print("PLAY punch mood ", m0, " -> ", tgt.d.mood)
		# angkat & lempar
		if not props.is_empty():
			var pr: Node2D = props[0]
			player.position.x = pr.position.x + 30
			do_interact({"t": "pick", "o": pr})
			await get_tree().create_timer(0.3).timeout
			player_punch()
			await get_tree().create_timer(1.2).timeout
			print("PLAY prop flew ", absf(pr.position.x - player.position.x), " flying ", pr.flying)
	if _args.has("popup"):
		ui.popup("Naik Level!", "Naik ke Level 2! +5 Diamond\nTerbuka: Gerbong Bagasi, Gerbong Barang, Kondektur, Barista Kereta, Petugas Keamanan, Petugas Tiket, Upgrade Ekonomi Premium")
	if _args.has("shot"):
		_shot_after(float(_args.get("wait", "3")))


func _build_scene() -> void:
	var bgl := CanvasLayer.new()
	_bgl = bgl
	bgl.layer = -10
	add_child(bgl)
	var bg := Control.new()
	bg.set_script(BgDraw)
	bg.g = self
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bgl.add_child(bg)
	cmod = CanvasModulate.new()
	add_child(cmod)
	cam = Camera2D.new()
	cam.zoom = Vector2(ZOOM_RUN, ZOOM_RUN)
	add_child(cam)
	plat_back = Node2D.new()
	var pback: Node2D = plat_back
	pback.set_script(GroundDraw)
	pback.g = self
	pback.mode = "back"
	pback.z_index = -3
	add_child(pback)
	var rail := Node2D.new()
	rail.set_script(GroundDraw)
	rail.g = self
	rail.mode = "rail"
	rail.z_index = -2
	add_child(rail)
	root = Node2D.new()
	add_child(root)
	tb = _layer("back", 0)
	var dl := DecorLayer.new()
	tb.add_child(dl)
	var ti := Node2D.new()
	ti.set_script(preload("res://scripts/table_items.gd"))
	ti.g = self
	ti.z_index = 0
	root.add_child(ti)
	tm = _layer("mid", 2)
	var dk := DecorLayer.new()
	dk.part = "konter"
	tm.add_child(dk)
	tf = _layer("front", 5)
	plat_node = Node2D.new()
	plat_node.set_script(GroundDraw)
	plat_node.g = self
	plat_node.mode = "plat"
	plat_node.z_index = 6
	add_child(plat_node)
	world_fx = Node2D.new()
	world_fx.z_index = 20
	add_child(world_fx)


func _layer(m: String, z: int) -> Node2D:
	var n := Node2D.new()
	n.set_script(TrainDraw)
	n.g = self
	n.layer = m
	n.z_index = z
	root.add_child(n)
	return n


func _new_game() -> void:
	S = {
		"ver": D.SAVE_VER, "money": D.START_MONEY, "dia": D.START_DIA, "xp": 0, "lv": 1, "rating": 4.0, "rn": 5,
		"day": 1, "min": 7 * 60.0, "phase": "stop", "pt": 0.0, "si": 0,
		"wagons": [], "crew": [], "stats": {"pass": 0, "served": 0, "caught": 0, "earned": 0},
		"seen": [], "tut": {}, "auto_serve": false, "auto_clean": false, "speed": 1.0,
		"player": Spr.random_look("pemain"), "sab": 0, "masinis_lv": 1,
	}
	S.player.fem = true
	S.player.style = "bun"
	for w in D.START_WAGONS:
		var nw := {"type": w.type, "lvl": 1}
		if w.has("tier"): nw.tier = w.tier
		S.wagons.append(nw)
	S.crew.append({"role": "masinis", "name": "Pak Darto", "look": Spr.random_look("masinis")})
	S.lvl_v2 = true


# ================================================================ simpan
func save() -> void:
	S.speed = speed
	var f := FileAccess.open(D.SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(S))


func _load() -> bool:
	if not FileAccess.file_exists(D.SAVE_PATH):
		return false
	var txt := FileAccess.get_file_as_string(D.SAVE_PATH)
	var v = JSON.parse_string(txt)
	if typeof(v) != TYPE_DICTIONARY or not v.has("wagons"):
		return false
	_new_game()
	for k in v.keys():
		S[k] = v[k]
	S.lv = int(S.lv)
	S.si = int(S.si)
	S.day = int(S.day)
	S.phase = "stop"     # penumpang tidak disimpan: lanjut dari stasiun
	S.pt = 0.0
	speed = float(S.get("speed", 1.0))
	# simpanan dari versi sebelum ada misi level: dapur pindah ke Gerbong Restorasi, minimal Level 4
	# (chef & barista sudah ada), kru yang terlewat ikut bergabung lewat _ensure_staff()
	if not v.has("lvl_v2"):
		_old_save = true
		S.lv = maxi(int(S.lv), 4)
		S.erase("mis")
	for c in S.crew:
		if c.role == "koki" and c.name == "Bu Sari": c.name = "Chef Rama"
	var kitchen := false
	for w in S.wagons:
		if w.type == "restorasi": kitchen = true
	for w in S.wagons:
		if w.type == "makan" and not kitchen and not v.has("lvl_v2"):
			for it in Decor.of(w).items: decor_store(it[0])
			w.erase("decor")
			w.type = "restorasi"
			kitchen = true
	if not kitchen and int(S.lv) >= D.LV_FOOD and not has_food():
		S.wagons.append({"type": "restorasi", "lvl": 1})
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not S.is_empty():
			save()


func reset_game() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(D.SAVE_PATH))
	get_tree().reload_current_scene()


# ================================================================ waktu & rute
func route() -> Dictionary:
	var h := int(S.min / 60.0)
	return D.ROUTES[0] if h >= 6 and h < 17 else D.ROUTES[1]


func station_name(offset := 0) -> String:
	var st: Array = route().stations
	return st[(int(S.si) + offset) % st.size()]


func leg_len() -> float:
	var l := D.LEG_MIN
	# dua level pertama tugasnya masih sedikit: perjalanannya lebih pendek
	if int(S.lv) == 1: l *= 0.5
	elif int(S.lv) == 2: l *= 0.7
	if has_wagon("perawatan"):
		l *= 0.85
	l *= 1.0 - 0.03 * (int(S.get("masinis_lv", 1)) - 1)
	l += 10.0 * mini(int(S.sab), 3)
	return l


func vel() -> float:
	## piksel per menit game
	if S.phase != "run":
		return 0.0
	var vmax := 900.0
	var t: float = S.pt
	var r := leg_len() - t
	if t < 5.0:
		return vmax * t / 5.0
	if r < 6.0:
		return vmax * maxf(r, 0.0) / 6.0
	return vmax


func _update_plat_off() -> void:
	if S.phase == "stop":
		plat_off = 0.0
		return
	var vmax := 900.0
	var t: float = S.pt
	var r := leg_len() - t
	if r < 6.0:
		plat_off = -vmax * r * r / 12.0           # datang dari kiri
	elif t < 5.0:
		plat_off = vmax * t * t / 10.0           # pergi ke kanan
	else:
		plat_off = 99999.0


func _process(dt: float) -> void:
	if S.is_empty() or ui == null:
		return
	_tick_pan(dt)
	_view()
	if paused:
		return
	var gm := dt * D.MIN_PER_SEC * speed
	var prev_h := int(S.min / 60.0)
	S.min += gm
	if S.min >= 1440.0:
		S.min -= 1440.0
		S.day += 1
	var h := int(S.min / 60.0)
	if prev_h != h and h == 6:
		_pay_salaries()
	S.pt += gm
	travel += vel() * gm
	vtravel += vel() * gm * (COMFORT_SCROLL if comfort() else 1.0)
	_update_plat_off()
	night = _night_f(S.min)
	cmod.color = Color.WHITE.lerp(Color(0.42, 0.46, 0.68), night * 0.85)
	for lt in lights:
		lt.energy = night * 0.65
	_sync_trolleys()
	_tick_play(dt)
	_tick_zoom(dt)
	_tick_hold(dt)
	_tick_joy(dt)
	cam.position.y = lerpf(cam.position.y, _cam_y(), clampf(dt * 2.0, 0, 1))
	root.position.y = 0.0 if comfort() else sin(Time.get_ticks_msec() / 90.0) * 1.6 * clampf(vel() / 900.0, 0, 1)
	if S.phase == "run":
		if S.pt >= leg_len():
			_arrive()
	else:
		_station_tick(gm)
		if S.pt >= D.STOP_MIN:
			_depart()
	_tick_passengers(gm)
	_tick_kacau(gm)
	_tick_workers()
	if _args.has("trackstation"):
		for n in crew:
			if STATION_CREW.has(n.d.role) or n.d.role == "masinis":
				var wi := wagon_at_x(n.position.x)
				var key: String = "trk_" + n.d.role
				var seen: Dictionary = _args.get(key, {})
				seen[wi] = true
				_args[key] = seen
		if S.pt < dt and S.phase == "run":
			for k in _args.keys():
				if str(k).begins_with("trk_"): print(k, " gerbong: ", _args[k].keys(), " makan=", station_wagon("barista"))
	_save_t += dt
	if _save_t > 15:
		_save_t = 0
		save()


## Zoom otomatis: saat melaju kamera mendekat, mulai mengerem menjelang stasiun kamera menjauh
## supaya peron & seluruh kereta terlihat. Zoom manual (cubit/scroll) menahan zoom otomatis 6 detik.
## Mode Nyaman (bawaan): tanpa getaran, rel & pemandangan bergeser pelan, tanpa zoom otomatis,
## kamera tidak mengikuti sendiri, lemparan geser pendek. Bisa dimatikan di Pengaturan.
const COMFORT_SCROLL := 0.25


func comfort() -> bool:
	return bool(S.get("comfort", true)) if not S.is_empty() else true


func set_comfort(on: bool) -> void:
	S.comfort = on
	save()


func _tick_zoom(dt: float) -> void:
	if not auto_zoom or _args.has("zoom"):
		return
	if _zoom_manual_t > 0:
		_zoom_manual_t -= dt
		return
	var near: bool = S.phase == "stop" or (S.phase == "run" and leg_len() - float(S.pt) < 3.0)
	var leaving: bool = S.phase == "run" and float(S.pt) < 1.5
	_zoom_tgt = ZOOM_STATION if (near or leaving) else ZOOM_RUN
	var z := cam.zoom.x
	if absf(z - _zoom_tgt) < 0.002:
		return
	# perubahan zoom pelan & halus (lebih pelan lagi di Mode Nyaman)
	var nz := lerpf(z, _zoom_tgt, clampf(dt * (0.9 if comfort() else 1.6), 0, 1))
	nz = move_toward(z, nz, dt * (0.35 if comfort() else 0.6))
	cam.zoom = Vector2(nz, nz)
	_clamp_cam()


## Lemparan kamera setelah jari diangkat, melambat halus.
func _tick_pan(dt: float) -> void:
	_pan_idle += dt
	if _press or absf(_pan_vel) < 8.0:
		if not _press: _pan_vel = 0.0
		return
	var before := cam.position.x
	cam.position.x += _pan_vel * dt
	_clamp_cam()
	if absf(cam.position.x - (before + _pan_vel * dt)) > 0.5:
		_pan_vel = 0.0        # mentok di ujung kereta
	_pan_vel *= exp((-7.0 if comfort() else -3.2) * dt)
	_pan_idle = 0.0


func _tick_hold(dt: float) -> void:
	if _hold_p and _press and _drag_p == null and Time.get_ticks_msec() - _press_t >= HOLD_MS:
		if is_instance_valid(_hold_p) and not _hold_p.dead:
			_lift(_hold_p)
		_hold_p = null
	if _drag_p:
		# geser kamera otomatis saat jari di tepi layar
		var vs := get_viewport_rect().size
		var sp := world_to_screen(_mouse_w)
		var edge := 140.0
		var v := 0.0
		if sp.x < edge: v = -(edge - sp.x) / edge
		elif sp.x > vs.x - edge: v = (sp.x - (vs.x - edge)) / edge
		if v != 0.0:
			cam.position.x += v * 1100.0 * dt / cam.zoom.x
			_clamp_cam()
			_view()
			_mouse_w = get_canvas_transform().affine_inverse() * _last_mouse
			_drag_move()


func _night_f(m: float) -> float:
	var h := m / 60.0
	if h >= 7 and h < 17.5: return 0.0
	if h >= 17.5 and h < 19.5: return (h - 17.5) / 2.0
	if h >= 5 and h < 7: return 1.0 - (h - 5) / 2.0
	return 1.0


func _view() -> void:
	var vs := get_viewport_rect().size
	var z := cam.zoom.x
	view_l = cam.position.x - vs.x / 2.0 / z
	view_r = cam.position.x + vs.x / 2.0 / z


## Titik layar game -> titik layar asli (kalau tampilan diputar oleh boot.gd). Untuk alat uji.
func _to_root(p: Vector2) -> Vector2:
	var c := get_viewport().get_parent()
	if c is SubViewportContainer:
		p = (c as SubViewportContainer).get_global_transform() * p
	return get_tree().root.get_final_transform() * p


func world_to_screen(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p


func _arrive() -> void:
	S.phase = "stop"
	S.pt = 0.0
	S.si = int(S.si) + 1
	var nm := station_name()
	banner("Tiba di %s" % nm)
	_trip_result()
	_check_level()
	# penumpang turun
	for p in passengers.duplicate():
		p.d.legs -= 1
		if p.d.legs <= 0:
			_alight(p)
	# pendapatan kargo
	var inc := 0.0
	var pos := Vector2.ZERO
	for i in S.wagons.size():
		var w: Dictionary = S.wagons[i]
		var wd: Dictionary = D.WAGONS[w.type]
		if wd.kind == "cargo" and wd.get("income", 0) > 0:
			var v: float = wd.income * (1.0 + 0.5 * (int(w.get("lvl", 1)) - 1))
			inc += v
			float_text(Vector2(Train.car_x(i + 1) + Train.car_w(i + 1) / 2, 520), "+" + D.rp(v), D.C_GREEN)
		if w.type == "pos" and randf() < 0.3:
			add_xp(15)
	if inc > 0:
		earn(inc, Vector2.ZERO, false)
	# pengacau yang lolos turun
	for k in kacau.duplicate():
		_kacau_leave(k, false)
	_spawn_left = _plat_count()
	_spawn_t = 0.0


func _plat_count() -> int:
	var free := 0
	for i in S.wagons.size():
		free += _free_seats(i + 1)
	var base := 2 + int(S.lv / 2) + int((float(S.rating) - 3.0) * 2.0)
	return clampi(maxi(base, free), 1, 60)  # penumpang dibuat penuh


func _depart() -> void:
	if _drag_p and not _drag_seat:
		_cancel_drag()
	_hold_p = null
	S.leg_earn = 0.0
	S.phase = "run"
	S.pt = 0.0
	for p in passengers:
		p.d.greet = false
	var left := waiting.size()
	for p in waiting.duplicate():
		_plat_leave(p, true)
	waiting.clear()
	_ensure_fill()
	for p in passengers:
		p.d.orders = roll_orders()
		p.d.cool = randf_range(0, 40)
	if _args.has("fillcheck"):
		for i in S.wagons.size():
			var ssz := Train.seats(i + 1, S.wagons[i]).size()
			print("FILL wagon ", i + 1, " ", S.wagons[i].type, " ", ssz - _free_seats(i + 1), "/", ssz)
	if left > 0:
		banner("%d penumpang tertinggal di peron" % left)
	else:
		banner("Berangkat menuju %s" % station_name(1))
	_maybe_kacau()
	_maybe_lamp()


func _pay_salaries() -> void:
	var tot := 0
	for c in S.crew:
		tot += int(D.CREW[c.role].pay)
	if tot > 0:
		S.money -= tot
		banner("Gaji kru hari ini: %s" % D.rp(tot))


# ================================================================ ekonomi & level
func earn(v: float, at: Vector2, show := true) -> void:
	S.money += v
	S.leg_earn = float(S.get("leg_earn", 0.0)) + v
	S.stats.earned += v
	if show:
		float_text(at, "+" + D.rp(v), Color("9fd08a"))


func spend(v: float) -> bool:
	if float(S.money) < v:
		toast("Uang tidak cukup (%s)" % D.rp(v))
		return false
	S.money -= v
	return true


func add_xp(v: int) -> void:
	S.xp += v
	_check_level()


# ================================================================ perjalanan level: misi, kru bergabung, gerbong hadiah
var _lv_q := false
var _old_save := false


func level_def() -> Dictionary:
	return D.LEVELS.get(int(S.lv), {})


## Kemajuan misi level ini: {lv, c: hitungan, done}
func mis() -> Dictionary:
	if not S.has("mis") or int(S.mis.get("lv", 0)) != int(S.lv):
		S.mis = {"lv": int(S.lv), "c": 0, "done": false}
	return S.mis


func mission_done() -> bool:
	return level_def().is_empty() or bool(mis().done)


## Dipanggil tiap ada kejadian yang bisa dihitung misi (guide, clean, meal, combo3, catch, star2, ticket, heal, repair).
func mission(ev: String, n := 1) -> void:
	var L := level_def()
	if L.is_empty() or L.ev != ev or mis().done:
		return
	mis().c = mini(int(mis().c) + n, int(L.n))
	if int(mis().c) >= int(L.n):
		mis().done = true
		_mission_finish.call_deferred(int(S.lv))


func _mission_finish(lv: int) -> void:
	var L: Dictionary = D.LEVELS[lv]
	var had := crew_count(L.crew) > 0
	var bonus := 25000.0 * lv
	S.money += bonus
	S.stats.earned += bonus
	_ensure_staff()
	if ui and not _args.has("nointro"): ui.mission_popup(lv, not L.get("start", false) and not had and crew_count(L.crew) > 0, bonus)
	banner("Misi selesai: %s!" % L.task)
	_check_level()
	save()


## Naik level butuh XP penuh DAN misi selesai. Ditunda ke akhir frame karena susunan gerbong bisa berubah.
func _check_level() -> void:
	var need := D.xp_need(int(S.lv))
	if int(S.xp) >= need and mission_done() and not wait_station():
		if not _lv_q:
			_lv_q = true
			_apply_levels.call_deferred()
	else:
		S.xp = mini(int(S.xp), int(need * 1.5))


## Gerbong hadiah dipasang di stasiun, jadi naik ke level itu menunggu kereta berhenti.
func wait_station() -> bool:
	return S.phase == "run" and D.LEVELS.get(int(S.lv) + 1, {}).has("gift")


func _apply_levels() -> void:
	_lv_q = false
	while int(S.xp) >= D.xp_need(int(S.lv)) and mission_done() and not wait_station():
		S.xp -= D.xp_need(int(S.lv))
		_level_up()
	save()


func _level_up() -> void:
	S.lv += 1
	S.dia += 5
	var L := level_def()
	mis()
	if int(S.lv) == D.LV_DRINK: S.loadout = D.DEFAULT_LOADOUT.duplicate()
	if L.has("gift"): _gift_wagon(L.gift)
	_ensure_staff()
	if ui == null or _args.has("nointro"):
		return
	if not L.is_empty():
		ui.level_popup(int(S.lv))
		return
	var unl := []
	for k in D.WAGON_ORDER:
		if int(D.WAGONS[k].lv) == int(S.lv): unl.append(D.WAGONS[k].name)
	for k in D.CREW_ORDER:
		if int(D.CREW[k].lv) == int(S.lv): unl.append(D.CREW[k].name)
	for t in D.TIER_ORDER:
		if int(D.TIERS[t].lv) == int(S.lv): unl.append("Upgrade " + D.TIERS[t].name)
	if D.LV_MAX_WAGON.has(int(S.lv)):
		unl.append("+1 slot gerbong")
	ui.popup("Naik Level!", "Naik ke Level %d! +5 Diamond" % S.lv + ("\nTerbuka: " + ", ".join(unl) if not unl.is_empty() else ""))


func _gift_wagon(gf: Dictionary) -> void:
	if gf.type == "restorasi" and has_wagon("restorasi"): return
	if gf.type == "penumpang" and _seat_wagons().size() >= 2: return
	var w := gf.duplicate()
	w.lvl = 1
	S.wagons.append(w)
	arrange_wagons()
	_rebuild_lights()
	if S.phase == "run": _ensure_fill()
	else: _spawn_left = maxi(_spawn_left, _plat_count() - waiting.size())


## Boleh direkrut & dimainkan? Kru level ini baru terbuka setelah misinya selesai (chef & barista: langsung).
func role_open(role: String) -> bool:
	var need := int(D.CREW[role].lv)
	if role in ["masinis", "pramugari"] or int(S.lv) > need or crew_count(role) > 0 or role == prole():
		return true
	if int(S.lv) < need:
		return false
	var L := level_def()
	return L.get("crew", "") != role or L.get("start", false) or mission_done()


## Kru dari level yang sudah dilewati bergabung otomatis (kecuali yang pernah kamu pecat).
func _ensure_staff() -> void:
	for lv in D.LEVELS:
		if int(lv) > int(S.lv): break
		var role: String = D.LEVELS[lv].crew
		if crew_count(role) > 0 or not role_open(role) or role in S.get("fired", []):
			continue
		if role in D.HOSTS and crew_max(role) <= 0:
			continue
		if STATION_CREW.has(role) and station_wagon(role) < 0:
			continue
		var L := Spr.random_look(role)
		var nm: String = {"koki": "Chef Rama", "barista": "Mas Bayu"}.get(role, (D.NAMES_F if L.fem else D.NAMES_M).pick_random())
		var c := {"role": role, "name": nm, "look": L}
		S.crew.append(c)
		if player and is_instance_valid(player):
			var n := _spawn_crew(c)
			if not STATION_CREW.has(role): n.position.x = clampf(player.position.x - 260.0, Train.car_x(1) + 60.0, Train.train_len(S.wagons.size()) - 60.0)


## Tugas kru yang belum bergabung / tidak ada dikerjakan karakter utama dulu.
func training(role: String) -> bool:
	return int(S.lv) >= int(D.CREW[role].lv) and crew_count(role) == 0


## Menu yang sudah terbuka: makanan berat mulai Level 3 (chef), minuman & camilan mulai Level 4 (barista).
func item_open(it: String) -> bool:
	return int(S.lv) >= (D.LV_FOOD if it in D.MEALS else D.LV_DRINK)


# ---------------------------------------------------------------- susunan rangkaian
func _order() -> Array:
	var o := range(S.wagons.size())
	o.sort_custom(func(a, b):
		var ra := D.train_rank(S.wagons[a])
		var rb := D.train_rank(S.wagons[b])
		return ra < rb if ra != rb else a < b)
	return o


func _sorted_wagons() -> Array:
	return _order().map(func(i): return S.wagons[i])


## Susun ulang rangkaian: Bagasi, Ekonomi, Restorasi, Bisnis, Eksekutif, ..., Pembangkit.
## Penumpang, kru, sampah, dll. ikut pindah bersama gerbongnya.
func arrange_wagons() -> void:
	var n: int = S.wagons.size()
	var o := _order()
	if o == range(n):
		Train.ws = S.wagons
		return
	player_stand_up()
	var ox := []
	for i in n + 1: ox.append(Vector2(Train.car_x(i), Train.car_w(i)))
	var to := {}
	var nw := []
	for k in n:
		nw.append(S.wagons[o[k]])
		to[int(o[k]) + 1] = k + 1
	S.wagons = nw
	Train.ws = S.wagons
	var mv := func(x: float) -> float:
		for i in range(1, n + 1):
			if x >= ox[i].x - D.GAP and x <= ox[i].x + ox[i].y:
				return Train.car_x(to[i]) + maxf(x - ox[i].x, 4.0)
		return x
	for t in trash:
		t.wi = to[int(t.wi)]
		t.x = mv.call(t.x)
		t.node.position.x = t.x
	for dd in dmg:
		dd.wi = to[int(dd.wi)]
		dd.x = mv.call(dd.x)
	var occ := {}
	for k in seat_occ:
		var ps: PackedStringArray = str(k).split(":")
		occ["%d:%s" % [to[int(ps[0])], ps[1]]] = seat_occ[k]
	seat_occ = occ
	var lo := {}
	for k in S.get("lights_off", {}): lo[str(to.get(int(k), int(k)))] = S.lights_off[k]
	S.lights_off = lo
	S.doors = {}
	for p in passengers:
		p.d.wi = to[int(p.d.wi)]
		if p.d.state in ["board", "lost"]:
			# masih mencari kursi: langsung duduk supaya tidak salah gerbong
			p.path.clear()
			p.on_done = Callable()
			p.bubble = ""
			if p.get_parent() != root: p.reparent(root)
		if p.d.state in ["board", "lost", "seated"]: _sit(p)
	for w in crew + [player]:
		if not is_instance_valid(w) or w.d.get("role", "") == "masinis": continue
		if w.busy: _release(w)
		w.busy = false
		w.work_dur = 0.0
		w.path.clear()
		w.on_done = Callable()
		w.set_pose("stand")
		w.position.x = mv.call(w.position.x)
	player_q.clear()
	for k in kacau:
		k.d.wi = to[int(k.d.wi)]
		k.d.claim = null
		k.busy = false
		k.path.clear()
		k.position.x = mv.call(k.position.x)
	for w in trolleys:
		if is_instance_valid(w) and is_instance_valid(trolleys[w]): trolleys[w].position.x = mv.call(trolleys[w].position.x)
	cam.position.x = player.position.x if cam_follow else cam.position.x
	_clamp_cam()
	Decor.touch()


## Untuk uji (--lvlog=detik): catat perkembangan level saat dimainkan otomatis.
func _lvlog() -> void:
	var t0 := Time.get_ticks_msec()
	if _args.has("ts"): Engine.time_scale = float(_args.ts)
	var last := ""
	var gt := 0.0
	while Time.get_ticks_msec() - t0 < int(_args.lvlog) * 1000:
		await get_tree().create_timer(1.0).timeout
		gt += 1.0
		var k := "LV%d mis %s/%s xp %d/%d" % [int(S.lv), mis().c, level_def().get("n", "-"), int(S.xp), D.xp_need(int(S.lv))]
		var roles := {}
		for c in S.crew: roles[c.role] = roles.get(c.role, 0) + 1
		var kk := "%d/%s" % [int(S.lv), mis().c]
		if kk != last or int(gt) % 120 == 0:
			last = kk
			print("%5d dtk | hari %d %02d:%02d %s | %s | uang %d rating %.1f | penumpang %d sampah %d rusak %d kacau %d | %s | %s" % [int(gt), int(S.day), int(S.min) / 60, int(S.min) % 60, S.phase, k, int(S.money), float(S.rating), passengers.size(), trash.size(), dmg.size(), kacau.size(), ",".join(S.wagons.map(func(w): return w.get("tier", w.type) if w.type == "penumpang" else w.type)), ",".join(roles.keys())])
		if player and not player.busy and int(gt) % 8 == 0:
			for k2 in kacau:
				if not k2.d.caught: player_do({"t": "kacau", "o": k2})
			for d2 in dmg: player_do({"t": "repair", "o": d2})
		if _args.has("lvbuy") and randf() < 0.02:
			for w in [["penumpang", "eksekutif"], ["penumpang", "bisnis"], ["pembangkit", ""], ["bagasi", ""], ["sleeper", ""], ["penumpang", "eko"]]:
				if S.wagons.size() < max_wagons() and int(S.lv) >= maxi(int(D.WAGONS[w[0]].lv), int(D.TIERS[w[1]].lv) if w[1] != "" else 0) and count_wagon(w[0]) < (4 if w[0] == "penumpang" else 1) and float(S.money) > wagon_cost(w[0], w[1] if w[1] != "" else "eko"):
					buy_wagon(w[0], w[1] if w[1] != "" else "eko")
					break
	print("LV dilayani ", S.stats.served, " bangkai tugas ", passengers.filter(func(p): return p.d.get("prep", "") == "need").size())
	print("SELESAI LV")
	get_tree().quit()


## Untuk uji (--arrtest): beli gerbong saat kereta penuh, lalu pastikan semua tetap di tempatnya.
func _arrtest() -> void:
	S.money = 9e6
	await get_tree().create_timer(4.0).timeout
	for w in [["penumpang", "eko"], ["bagasi", "eko"], ["penumpang", "bisnis"], ["pembangkit", "eko"]]:
		var who := {}
		for p in passengers:
			if p.d.state == "seated": who[p] = S.wagons[int(p.d.wi) - 1]
		var tw := trash.map(func(t): return S.wagons[int(t.wi) - 1])
		buy_wagon(w[0], w[1])
		var bad := 0
		for p in who:
			var s: Dictionary = Train.seats(int(p.d.wi), S.wagons[int(p.d.wi) - 1])[int(p.d.si)]
			if not is_same(who[p], S.wagons[int(p.d.wi) - 1]) or absf(p.position.x - s.pos.x) > 80 or seat_occ.get("%d:%d" % [p.d.wi, p.d.si]) != p: bad += 1
		for i in trash.size():
			if not is_same(tw[i], S.wagons[int(trash[i].wi) - 1]) or wagon_at_x(trash[i].x) != int(trash[i].wi): bad += 1
		print("LV arr ", w, " -> ", S.wagons.map(func(x): return x.get("tier", x.type) if x.type == "penumpang" else x.type), " penumpang ", who.size(), " sampah ", trash.size(), " salah ", bad, " kru ", crew.map(func(c): return "%s@%d" % [c.d.role, wagon_at_x(c.position.x)]))
		await get_tree().create_timer(1.5).timeout


## Untuk uji (--taptest): ketuk sampah, pencopet, penumpang sakit, lampu padam; karakter harus mendatangi & menyelesaikannya.
func _taptest() -> void:
	await get_tree().create_timer(1.0).timeout
	var w := func(p: Vector2) -> Vector2: return p + root.position
	spawn_trash(player.position.x + 300, wagon_at_x(player.position.x + 300), false)
	_tap(w.call(Vector2(trash[-1].x, D.FLOOR_Y + 4)))
	await get_tree().create_timer(9.0).timeout
	print("LV tap sampah: sisa ", trash.size(), " misi ", mis())
	if int(S.lv) >= 5:
		_spawn_kacau("pencopet")
		await get_tree().create_timer(0.5).timeout
		var k: Npc = kacau[0]
		k.position.x = player.position.x + 500
		_tap(k.global_position + Vector2(0, -100))
		await get_tree().create_timer(12.0 if training("keamanan") else 28.0).timeout
		print("LV tap pencopet: tertangkap ", not is_instance_valid(k) or k.d.caught or not kacau.has(k), " misi ", mis())
	if int(S.lv) >= 8:
		var p: Npc = passengers.filter(func(q): return q.d.state == "seated")[0]
		p.d.sick = true
		p.d.orders = -1
		_clear_req(p)
		_new_req(p, S.wagons[int(p.d.wi) - 1])
		print("LV sakit minta ", p.d.req)
		player.position.x = p.position.x + 400
		player_do({"t": "req", "o": p})
		await get_tree().create_timer(12.0).timeout
		print("LV obat: sakit ", p.d.sick, " misi ", mis())
	if int(S.lv) >= 9:
		_lamp_fail()
		var dd: Dictionary = dmg[-1]
		player.position.x = dd.x + 100
		cam_follow = true
		player.path.clear()
		player.busy = false
		player.job = {}
		print("LV lampu padam ", light_off(int(dd.wi)), " tombol: ", action_hint())
		for i in 8:
			if not dmg.has(dd): break
			player.position.x = float(dd.x) + 40
			await get_tree().create_timer(0.5).timeout
			print("LV   tombol ", action_hint())
			player_action()
			await get_tree().create_timer(5.0).timeout
		print("LV perbaikan: sisa ", dmg.size(), " lampu mati ", light_off(int(dd.wi)), " misi ", mis())
	print("LV selesai")
	get_tree().quit()


## Untuk uji (--poptest, tanpa --nointro): selesaikan misi & naik level, tutup popup satu per satu; game tidak boleh tertahan jeda.
func _poptest() -> void:
	await get_tree().create_timer(0.5).timeout
	S.xp = D.xp_need(int(S.lv))
	mission(level_def().ev, 99)
	_spawn_kacau("pencopet")
	for i in 8:
		await get_tree().create_timer(0.4).timeout
		var bs: Array = ui.root.find_children("*", "Button", true, false).filter(func(b): return b.text in ["Mulai!", "Lanjut", "Siap!", "Oke"] and not b.is_queued_for_deletion())
		print("LV popup ", i, " tombol ", bs.map(func(b): return b.text), " jeda ", paused, " antre ", ui._pop_q.size(), " level ", S.lv, " kru ", S.crew.size())
		if bs.is_empty(): break
		bs[-1].pressed.emit()
	get_tree().quit()


## Untuk uji (--lv=N): kereta seperti pemain yang baru sampai di level N.
func _setup_level(n: int) -> void:
	S.lv = n
	S.wagons = [{"type": "penumpang", "tier": "eko", "lvl": 1}]
	if n >= 2: S.wagons.append({"type": "penumpang", "tier": "eko", "lvl": 1})
	if n >= 3: S.wagons.append({"type": "restorasi", "lvl": 1})
	if n >= 6: S.wagons.append({"type": "bagasi", "lvl": 1})
	if n >= 7: S.wagons.append({"type": "penumpang", "tier": "bisnis" if n < 9 else "eksekutif", "lvl": 1})
	if n >= 10: S.wagons.append({"type": "pembangkit", "lvl": 1})


func max_wagons() -> int:
	var m := D.START_MAX_WAGONS
	for lv in D.LV_MAX_WAGON.keys():
		if int(S.lv) >= int(lv):
			m += int(D.LV_MAX_WAGON[lv])
	if has_wagon("pembangkit"):
		m += 2
	return mini(m, D.MAX_WAGONS_CAP)


func has_wagon(t: String) -> bool:
	for w in S.wagons:
		if w.type == t:
			return true
	return false


func count_wagon(t: String) -> int:
	var n := 0
	for w in S.wagons:
		if w.type == t: n += 1
	return n


func has_food() -> bool:
	return has_wagon("makan") or has_wagon("restorasi")


func crew_count(role: String) -> int:
	var n := 0
	for c in S.crew:
		if c.role == role: n += 1
	return n


# ================================================================ penumpang di peron
func _station_tick(gm: float) -> void:
	_spawn_t -= gm
	if _spawn_left > 0 and _spawn_t <= 0 and S.pt < D.STOP_MIN - 5:
		_spawn_t = randf_range(0.4, 1.4)
		_spawn_left -= 1
		_spawn_waiting()
	if S.pt > D.STOP_MIN - 4 and not S.tut.get("warn%d" % S.si, false):
		S.tut["warn%d" % S.si] = true
		if waiting.size() > 0:
			banner("Kereta segera berangkat! %d penumpang masih menunggu" % waiting.size())
	# penumpang naik sendiri ke gerbong yang sesuai tiketnya (lebih cepat kalau ada petugas tiket)
	if waiting.size() > 0:
		_board_t -= gm
		if _board_t <= 0:
			_board_t = 0.7 if crew_count("tiket") > 0 else 1.1
			for p in waiting:
				if p.is_moving(): continue
				var wi := best_wagon(p)
				if wi > 0:
					board(p, wi)
					break


func _rank_of_wagon(w: Dictionary) -> int:
	if w.type == "penumpang":
		return D.TIER_ORDER.find(w.get("tier", "eko"))
	match w.type:
		"sleeper", "panoramic": return 3
		"wisata": return 2
	return 99


func _spawn_waiting() -> void:
	var L := Spr.random_look()
	var nm: String = (D.NAMES_F if L.fem else D.NAMES_M).pick_random()
	var p := Npc.new()
	add_child(p)
	p.setup(self, "pass", L, nm)
	# kemampuan bayar: makin tinggi level & rating, makin banyak penumpang kaya
	var top_rank := 0
	for t in D.TIER_ORDER:
		if int(D.TIERS[t].lv) <= int(S.lv) + 2: top_rank = D.TIER_ORDER.find(t)
	var r := 0
	var roll := randf()
	var k := 1.0 + float(S.rating) / 5.0
	r = clampi(int(floor(pow(roll, 1.8 / k) * (top_rank + 1))), 0, top_rank)
	var want := ""
	var specials := []
	for t in ["sleeper", "panoramic", "wisata"]:
		if has_wagon(t): specials.append(t)
	if not specials.is_empty() and randf() < 0.3:
		want = specials.pick_random()
		r = maxi(r, _rank_of_wagon({"type": want}))
	p.d = {"budget": r, "want": want, "legs": randi_range(1, 3), "mood": 62.0, "lug": randf() < 0.35,
		"wi": -1, "si": -1, "req": "", "rt": 0.0, "rby": null, "cool": randf_range(5, 15), "state": "plat",
		"sick": int(S.lv) >= D.LV_SICK and randf() < (0.06 if mission_done() else 0.15), "fare": 0, "orders": roll_orders()}
	# bawaan penumpang (gambar assets/bags): koper untuk yang membawa bagasi, tas kecil untuk sebagian lainnya
	if p.d.lug:
		p.d.bag = D.SUITCASES.pick_random()
	elif randf() < 0.45:
		p.d.bag = (D.SMALL_BAGS + (["ransel_anak"] if p.L.get("age", "") == "kid" else [])).pick_random()
	p.tag = (D.SPECIAL[want].name if want != "" else D.TIERS[D.TIER_ORDER[r]].name) + " · %d st" % p.d.legs
	p.tag_col = Color(D.SPECIAL[want].col).lightened(0.45) if want != "" else Color(D.TIERS[D.TIER_ORDER[r]].seat).lightened(0.5)
	var tl := Train.train_len(S.wagons.size())
	var tx := randf_range(D.LOCO_W + 150, tl - 150)
	# hindari menumpuk
	for _i in 12:
		var ok := true
		for o in waiting:
			if absf(float(o.d.get("tx", o.position.x)) - tx) < 200: ok = false
		if ok: break
		tx = randf_range(D.LOCO_W + 150, tl - 150)
	p.d.tx = tx
	var from := tx + (900.0 if randf() < 0.5 else -900.0)
	p.position = Vector2(from, D.PLATFORM_Y + randf_range(-6, 18))
	p.z_index = 8
	p.go([Vector2(tx, p.position.y)])
	waiting.append(p)


const MIN_FILL := 0.7   # tiap gerbong penumpang minimal terisi 70% saat kereta berjalan


## Isi gerbong yang masih sepi langsung dengan penumpang yang sudah duduk (naik dari stasiun sebelumnya).
func _ensure_fill() -> void:
	for i in S.wagons.size():
		var wi: int = i + 1
		var w: Dictionary = S.wagons[i]
		var k := Train.kind_of(w)
		if k != "seat" and k != "special":
			continue
		var tot := Train.seats(wi, w).size()
		var need := int(ceil(tot * MIN_FILL)) - (tot - _free_seats(wi))
		for n in need:
			var before := waiting.size()
			_spawn_waiting()
			if waiting.size() <= before: break
			var p: Npc = waiting[waiting.size() - 1]
			p.d.budget = maxi(int(p.d.budget), _rank_of_wagon(w))
			if w.type in ["sleeper", "panoramic", "wisata"]: p.d.want = w.type
			board(p, wi)
			if p.d.wi != wi:
				waiting.erase(p)
				p.queue_free()
				break
			var ss := Train.seats(wi, w)
			p.path.clear()
			p.on_done = Callable()
			p.d.greet = false
			if p.get_parent() != root: p.reparent(root)
			p.z_index = 3
			p.position = Vector2(ss[int(p.d.si)].fx, D.FLOOR_Y)
			p.d.bag_up = true          # bawaannya sudah tersimpan di rak sejak naik
			_sit(p)


func _free_seats(wi: int) -> int:
	var w: Dictionary = S.wagons[wi - 1]
	var k := Train.kind_of(w)
	if k != "seat" and k != "special":
		return 0
	var n := 0
	var ss := Train.seats(wi, w)
	for si in ss.size():
		if not seat_occ.has("%d:%d" % [wi, si]): n += 1
	return n


## "" kalau boleh naik, selain itu alasan penolakan.
func can_board(p: Npc, wi: int) -> String:
	if wi < 1 or wi > S.wagons.size():
		return "Itu lokomotif"
	var w: Dictionary = S.wagons[wi - 1]
	var k := Train.kind_of(w)
	if k != "seat" and k != "special":
		return "%s bukan untuk penumpang" % D.wagon_name(w)
	if _free_seats(wi) == 0:
		return "Kursi %s penuh" % D.wagon_name(w)
	var rk := _rank_of_wagon(w)
	if rk > int(p.d.budget) and not (p.d.want == w.type):
		return "%s hanya mampu tiket %s" % [p.nm, D.TIERS[D.TIER_ORDER[int(p.d.budget)]].name]
	return ""


func best_wagon(p: Npc) -> int:
	var best := -1
	var bs := -999
	for i in S.wagons.size():
		var wi: int = i + 1
		if can_board(p, wi) != "":
			continue
		var w: Dictionary = S.wagons[i]
		var sc := _rank_of_wagon(w) * 10 + _free_seats(wi)
		if p.d.want == w.type: sc += 100
		if sc > bs:
			bs = sc
			best = wi
	return best


func wagon_at_x(x: float) -> int:
	for i in S.wagons.size() + 1:
		if x >= Train.car_x(i) and x <= Train.car_x(i) + Train.car_w(i):
			return i
	return -1


func board(p: Npc, wi: int) -> void:
	var w: Dictionary = S.wagons[wi - 1]
	var ss := Train.seats(wi, w)
	var si := -1
	var near := 1e9
	for k in ss.size():
		if not seat_occ.has("%d:%d" % [wi, k]):
			var dd := absf(ss[k].fx - p.position.x) + (0.0 if ss[k].get("pref", true) else 3000.0)
			if dd < near:
				near = dd
				si = k
	if si < 0:
		return
	seat_occ["%d:%d" % [wi, si]] = p
	waiting.erase(p)
	passengers.append(p)
	p.d.wi = wi
	p.d.si = si
	p.d.state = "board"
	p.tag = ""
	var info := D.tier_info(w)
	var fare: float = info.fare * p.d.legs
	if p.d.lug and has_wagon("bagasi"):
		fare += D.WAGONS.bagasi.per_lug
	# penumpang gelap: tidak membayar, baru ketahuan saat tiketnya diperiksa
	p.d.gelap = int(S.lv) >= D.LV_TICKET and randf() < 0.1
	if p.d.gelap: fare = 0.0
	p.d.fare = fare
	p.d.mood = clampf(60.0 + info.comfort + Decor.cozy(w) + (15.0 if p.d.want == w.type and p.d.want != "" else 0.0), 10, 100)
	if fare > 0: earn(fare, p.position + Vector2(0, -200))
	S.stats.pass += 1
	add_xp(2 + _rank_of_wagon(w))
	p.d.greet = true                     # pramugari menyapa penumpang yang naik
	var lost := randf() < (0.6 if int(S.lv) == 1 else 0.25)      # sebagian penumpang bingung mencari kursi
	var door := _door_x(wi, p.position.x)
	p.go([Vector2(door, D.PLATFORM_Y)], func():
		if not is_instance_valid(p): return
		p.reparent(root)
		p.z_index = 3
		if lost:
			var lx := clampf(door + (220.0 if door < Train.car_x(wi) + Train.car_w(wi) / 2 else -220.0), Train.car_x(wi) + 60, Train.car_x(wi) + Train.car_w(wi) - 60)
			p.go([Vector2(door, D.FLOOR_Y), Vector2(lx, D.FLOOR_Y)], func():
				if not is_instance_valid(p) or p.d.state != "board": return
				p.d.state = "lost"
				p.d.lt = 0.0
				p.bubble = "tanya"
				p.bubble_t = 0.0)
		else:
			p.go([Vector2(door, D.FLOOR_Y), Vector2(ss[si].fx, D.FLOOR_Y)], func(): _sit(p)))
	if not S.tut.get("board", false):
		S.tut.board = true
		banner("Bagus! Penumpang membayar tiket saat naik. Bantu yang bingung mencari kursi.")


## Penumpang (yang tadi bingung) berjalan ke kursinya.
func _go_seat(p: Npc) -> void:
	if not is_instance_valid(p):
		return
	p.d.state = "board"
	p.bubble = ""
	p.bubble_t = 0.0
	var s := _seat_of(p)
	if s.is_empty():
		return
	p.go([Vector2(s.fx, D.FLOOR_Y)], func(): _sit(p))


func _door_x(wi: int, near: float) -> float:
	var a := Train.car_x(wi) + D.DOOR * 0.5
	var b := Train.car_x(wi) + Train.car_w(wi) - D.DOOR * 0.5
	return a if absf(near - a) < absf(near - b) else b


func _seat_of(p: Npc) -> Dictionary:
	var wi: int = p.d.wi
	if wi < 1 or wi > S.wagons.size():
		return {}
	var ss := Train.seats(wi, S.wagons[wi - 1])
	if p.d.si < 0 or p.d.si >= ss.size():
		return {}
	return ss[p.d.si]


func _sit(p: Npc) -> void:
	if not is_instance_valid(p) or p.dead:
		return
	var s := _seat_of(p)
	if s.is_empty():
		return
	p.d.state = "seated"
	# tas kecil langsung ditaruh di rak; koper besar perlu dibantu pramugari / porter
	var bg: String = p.d.get("bag", "")
	if bg != "" and not p.d.has("bag_up"):
		p.d.bag_up = not bg.begins_with("koper") or Train.rack(int(p.d.wi)).is_empty()
		if not p.d.bag_up and p.d.req == "":
			p.d.req = "koper"
			p.d.rt = 0.0
			p.d.rby = null
			p.d.pby = null
			p.d.prep = ""
			p.bubble = "koper"
			p.bubble_ready = false
	if s.lie:
		p.position = s.pos
		p.facing = 1
		p.set_pose("lie")
	else:
		# sprite ilustrasi duduk sudah berikut kursinya → kaki kursi di lantai booth
		p.position = s.pos if p.art == "" else (s.pos if s.get("art", false) else Vector2(s.pos.x - s.dir * 6, D.WALL_BOT + 26))
		p.facing = s.dir
		p.set_pose("sit")
	p.z_index = 1


func _stand(p: Npc) -> void:
	p.position = Vector2(p.position.x, D.FLOOR_Y)
	p.z_index = 3
	p.set_pose("stand")


func _alight(p: Npc) -> void:
	if p == _drag_p:
		_cancel_drag()
	seat_occ.erase("%d:%d" % [p.d.wi, p.d.si])
	passengers.erase(p)
	_clear_req(p)
	var mood: float = p.d.mood
	var stars := clampf(1.0 + mood / 24.0, 1.0, 5.0)
	var n := mini(int(S.rn), 60)
	S.rating = (float(S.rating) * n + stars) / float(n + 1)
	S.rn = n + 1
	if mood >= 80:
		var tip: float = roundf(p.d.fare * 0.25 / 1000.0) * 1000.0
		if tip > 0:
			earn(tip, p.position + Vector2(0, -180))
			float_text(p.position + Vector2(0, -240), "Tip!", D.C_PINK)
	add_xp(3 + int(stars))
	p.d.state = "alight"
	_stand(p)
	var door := _door_x(p.d.wi, p.position.x)
	p.set_face("happy" if mood >= 50 else "angry")
	p.go([Vector2(door, D.FLOOR_Y)], func():
		if not is_instance_valid(p): return
		p.reparent(self)
		p.z_index = 8
		p.go([Vector2(door, D.PLATFORM_Y + 10), Vector2(door + (1200 if randf() < 0.5 else -1200), D.PLATFORM_Y + 10)], func(): p.queue_free()))


func _plat_leave(p: Npc, sad: bool) -> void:
	waiting.erase(p)
	p.tag = ""
	if sad:
		p.set_face("angry")
	p.go([Vector2(p.position.x + (1500 if randf() < 0.5 else -1500), p.position.y)], func(): p.queue_free())


# ================================================================ penumpang di perjalanan
var _chat_t := 6.0


## Obrolan santai: penumpang dengan tetangga duduknya, kru dengan kru / penumpang.
func _tick_chat(gm: float) -> void:
	for p in passengers:
		if p.d.has("chat_cd"): p.d.chat_cd = maxf(0.0, float(p.d.chat_cd) - gm)
	_chat_t -= gm
	if _chat_t > 0:
		return
	_chat_t = randf_range(5, 11)
	var seated := passengers.filter(func(p): return p.d.state == "seated" and p.say_t <= 0 and p.pose != "lie")
	if randf() < 0.65 and seated.size() >= 2:
		var a: Npc = seated.pick_random()
		var b: Npc = null
		var bd := 260.0
		for o in seated:
			if o != a and int(o.d.wi) == int(a.d.wi) and absf(o.position.x - a.position.x) < bd:
				bd = absf(o.position.x - a.position.x)
				b = o
		if b:
			var line: Array = D.CHAT_PASS.pick_random()
			a.say(line[0], 2.2)
			var bb := b
			get_tree().create_timer(1.6 / maxf(speed, 1.0)).timeout.connect(func():
				if is_instance_valid(a): a.say_t = 0.0
				if is_instance_valid(bb): bb.say(line[1], 2.2))
			return
	# pramugari / pramugara (termasuk karaktermu saat diam) menyapa & mengobrol dengan penumpang terdekat
	var hosts: Array = crew.filter(func(c): return c.d.role in D.HOSTS and not c.busy and not c.dead and c.say_t <= 0 and not c.is_moving())
	if player and is_instance_valid(player) and prole() in D.HOSTS and not player.busy and not player.is_moving() and player.say_t <= 0:
		hosts.append(player)
	if randf() < 0.6 and not hosts.is_empty():
		var h: Npc = hosts.pick_random()
		var near: Npc = null
		var nd := 220.0
		for p in seated:
			var dd := absf(p.position.x - h.position.x)
			if dd < nd and p.d.req == "":
				nd = dd
				near = p
		if near:
			var hl: Array = D.CHAT_PLAYER.pick_random()
			h.say(hl[0], 2.0)
			h.facing = 1 if near.position.x > h.position.x else -1
			var np := near
			var hh := h
			get_tree().create_timer(1.6 / maxf(speed, 1.0)).timeout.connect(func():
				if is_instance_valid(hh): hh.say_t = 0.0
				if is_instance_valid(np):
					np.say(hl[1], 2.2)
					np.d.mood = clampf(float(np.d.mood) + 2, 0, 100))
			return
	var free := crew.filter(func(c): return not c.busy and not c.dead and c.say_t <= 0 and c.d.role != "masinis")
	if free.size() >= 2:
		var c1: Npc = free.pick_random()
		var c2: Npc = null
		for o in free:
			if o != c1 and absf(o.position.x - c1.position.x) < 400: c2 = o
		if c2:
			var l2: Array = D.CHAT_CREW.pick_random()
			c1.say(l2[0], 2.0)
			var cc := c2
			get_tree().create_timer(1.4 / maxf(speed, 1.0)).timeout.connect(func():
				if is_instance_valid(c1): c1.say_t = 0.0
				if is_instance_valid(cc): cc.say(l2[1], 2.0))


func _tick_passengers(gm: float) -> void:
	_tick_chat(gm)
	var noise := {}
	var anx := {}
	for k in kacau:
		if k.d.get("caught", false): continue
		var fx: String = D.KACAU[k.d.id].fx
		if fx in ["noise", "noise_trash"]: noise[k.d.wi] = noise.get(k.d.wi, 0) + 1
		if fx == "none" or fx == "steal": anx[k.d.wi] = anx.get(k.d.wi, 0) + 1
	var tcount := {}
	for t in trash: tcount[t.wi] = tcount.get(t.wi, 0) + (2 if t.vomit else 1)
	var dcount := {}
	for dd in dmg: dcount[dd.wi] = dcount.get(dd.wi, 0) + 1
	var is_night := night > 0.6
	for p in passengers:
		if p.d.state == "lost":
			p.d.lt = float(p.d.get("lt", 0.0)) + gm
			var lmax := 45.0 if int(S.lv) == 1 else 20.0
			p.bubble_t = clampf(p.d.lt / lmax, 0, 1)
			if p.d.lt > lmax:
				p.d.mood = clampf(float(p.d.mood) - 10, 0, 100)
				_go_seat(p)                      # akhirnya mencari kursinya sendiri
			continue
		if p.d.state != "seated":
			continue
		var wi: int = p.d.wi
		var w: Dictionary = S.wagons[wi - 1]
		var info := D.tier_info(w)
		var m: float = p.d.mood
		m -= mini(tcount.get(wi, 0), 4) * 0.035 * gm
		m -= dcount.get(wi, 0) * 0.08 * gm
		# gerbong bersih & tenang: penumpang makin betah
		if m < 82.0 and p.d.req == "" and not (tcount.has(wi) or dcount.has(wi) or noise.has(wi) or anx.has(wi)): m += 0.07 * gm
		m -= noise.get(wi, 0) * 0.55 * gm
		m -= anx.get(wi, 0) * 0.1 * gm
		if w.type in ["panoramic", "wisata"] and not is_night: m += 0.06 * gm
		if is_night and has_wagon("pembangkit"): m += 0.03 * gm
		# pesanan
		if p.d.req != "":
			p.d.rt += gm
			p.bubble_t = clampf(p.d.rt / D.REQ_PATIENCE, 0, 1)
			m -= 0.08 * gm
			if p.d.rt >= D.REQ_PATIENCE:
				banner("%s kesal, pesanan %s tidak datang" % [p.nm, D.ITEMS[p.d.req].name])
				m -= 16
				if p.d.req == "koper": p.d.bag_up = true      # menaikkan kopernya sendiri
				_clear_req(p)
				p.d.cool = 12.0
		else:
			p.d.cool -= gm
			var rate := 0.05 if not (is_night and w.type == "sleeper") else 0.01
			# bertahap: di stasiun & awal perjalanan kru sibuk menunjukkan kursi + menaikkan bagasi;
			# pesanan makanan baru muncul setelah kereta berjalan beberapa saat
			var settled: bool = S.phase == "run" and float(S.pt) >= FOOD_AFTER
			var can_order: bool = settled and int(S.lv) >= D.LV_FOOD and int(p.d.get("orders", 0)) > 0
			if p.d.sick and settled: can_order = true
			if can_order and p.d.cool <= 0 and randf() < rate * gm:
				p.d.orders = int(p.d.get("orders", 0)) - 1
				_new_req(p, w)
		# sampah
		if int(S.lv) >= D.LV_TRASH and randf() < D.TRASH_CHANCE * clampf(0.3 + 0.05 * (int(S.lv) - D.LV_TRASH), 0.3, 0.6) * float(info.get("mess", 1.0)) * gm * (1.6 if has_wagon("ternak") else 1.0):
			spawn_trash(p.position.x + randf_range(-40, 40), wi, false)
		p.d.mood = clampf(m, 0, 100)
		var lying: bool = p.pose == "lie"
		var f := "happy" if m >= 62 else ("neutral" if m >= 35 else "angry")
		if lying and is_night: f = "sleepy"
		p.set_face(f)


const FOOD_AFTER := 10.0      # menit perjalanan sebelum penumpang mulai memesan


## Kebanyakan penumpang kereta tidak membeli apa pun (bawa bekal / merasa mahal); sebagian kecil 1-2 kali.
static func roll_orders() -> int:
	var r := randf()
	return 0 if r < 0.55 else (1 if r < 0.9 else 2)


func _new_req(p: Npc, w: Dictionary) -> void:
	var opts := []
	var rank := _rank_of_wagon(w)
	if int(S.lv) >= D.LV_DRINK: opts += ["kopi", "teh", "air", "tehkotak", "es", "kopi", "teh", "roti", "snack", "gorengan", "miecup", "kue"]
	if int(S.lv) >= D.LV_FOOD and has_food(): opts += D.MEALS + D.MEALS.slice(0, 2)
	if rank >= 3 or w.type == "sleeper": opts += ["selimut", "bantal"]
	if w.type == "sleeper" and night > 0.5: opts += ["selimut", "bantal", "selimut"]
	if int(S.lv) >= D.LV_TICKET and randf() < 0.08: opts += ["tiket"]
	if p.d.sick and (int(p.d.orders) < 0 or randf() < 0.6): opts = ["obat"]
	if opts.is_empty():
		return
	var it: String = opts.pick_random()
	# penumpang lebih sering memesan yang terlihat di troli (menu yang kamu atur)
	if it in D.CART_ITEMS and randf() < 0.7:
		var avail := []
		for k in loadout():
			if item_open(k) and (not (k in D.MEALS) or has_food()): avail.append(k)
		if not avail.is_empty(): it = avail.pick_random()
	p.d.req = it
	p.d.rt = 0.0
	p.d.rby = null
	p.d.pby = null
	p.d.made_by = ""
	p.d.prep = "need" if prep_role(it) != "" else ""
	p.bubble_ready = false
	p.bubble = it
	p.bubble_t = 0.0
	if it == "obat":
		banner("%s merasa tidak enak badan, butuh obat!" % p.nm)
	elif randf() < 0.35:
		banner("Kelola Kereta: Penumpang memesan %s" % D.ITEMS[it].name.to_lower())


func _clear_req(p: Npc) -> void:
	p.d.req = ""
	p.d.rby = null
	p.d.pby = null
	p.d.prep = ""
	p.bubble_ready = false
	p.bubble = ""
	p.bubble_t = 0.0


func spawn_trash(x: float, wi: int, vomit: bool) -> void:
	var n := 0
	for t in trash:
		if t.wi == wi: n += 1
	if n >= 6:
		return
	var x0 := Train.car_x(wi) + 40
	var x1 := Train.car_x(wi) + Train.car_w(wi) - 40
	x = clampf(x, x0, x1)
	var s := Sprite2D.new()
	s.texture = Spr.icon("trash", 42)
	s.position = Vector2(x, D.FLOOR_Y + 4)
	s.z_index = 4
	if vomit:
		s.modulate = Color(0.75, 0.95, 0.45)
		s.scale = Vector2(1.3, 0.8)
	root.add_child(s)
	trash.append({"x": x, "wi": wi, "node": s, "claim": null, "vomit": vomit})


func damage_of(wi: int) -> Array:
	var out := []
	for dd in dmg:
		if dd.wi == wi: out.append(dd)
	return out


# ================================================================ pengacau
func _maybe_kacau() -> void:
	var pool := []
	for k in D.KACAU_ORDER:
		if int(D.KACAU[k].lv) <= int(S.lv): pool.append(k)
	if pool.is_empty():
		return
	var ch := clampf(0.28 + 0.03 * float(S.lv), 0.0, 0.75)
	if has_wagon("militer"): ch *= 0.7
	var n := 0
	# selama misinya belum selesai, pengacau yang dibutuhkan pasti muncul
	if not mission_done() and level_def().ev in ["catch", "repair"]:
		var must := pool.filter(func(k): return int(D.KACAU[k].lv) == int(S.lv))
		if not must.is_empty():
			_spawn_kacau(must.pick_random())
			n = 1
			ch = 0.4
	while randf() < ch and n < 1 + int(S.lv / 5):
		n += 1
		ch *= 0.5
		var id: String = pool.pick_random()
		if id == "sabotase" and has_wagon("inspeksi") and randf() < 0.6:
			continue
		_spawn_kacau(id)


## Mulai Level 9 lampu gerbong bisa padam (jarang kalau ada Gerbong Pembangkit) dan perlu diperbaiki.
func _maybe_lamp() -> void:
	if int(S.lv) < D.LV_BREAK:
		return
	var ch := 0.35 if mission_done() else 0.7
	if has_wagon("pembangkit"): ch *= 0.25
	if randf() < ch: _lamp_fail()


func _lamp_fail() -> void:
	var ws := []
	for i in range(1, S.wagons.size() + 1):
		if Decor.key(i) != "" and not lamp_broken(i): ws.append(i)
	if ws.is_empty(): return
	var wi: int = ws.pick_random()
	dmg.append({"x": Train.car_x(wi) + Train.car_w(wi) * randf_range(0.3, 0.7), "wi": wi, "claim": null, "sab": false, "lamp": true})
	if not S.has("lights_off"): S.lights_off = {}
	S.lights_off[str(wi)] = true
	banner("Lampu %s padam! Perlu diperbaiki" % D.wagon_name(S.wagons[wi - 1]))


func lamp_broken(wi: int) -> bool:
	for dd in dmg:
		if dd.wi == wi and dd.get("lamp", false): return true
	return false


func _seat_wagons() -> Array:
	var out := []
	for i in S.wagons.size():
		var k := Train.kind_of(S.wagons[i])
		if k == "seat" or k == "special": out.append(i + 1)
	return out


func _spawn_kacau(id: String) -> void:
	var ws := _seat_wagons()
	if id in ["maling_koper", "selundup"] and has_wagon("bagasi"):
		for i in S.wagons.size():
			if S.wagons[i].type == "bagasi": ws = [i + 1]
	if id == "sabotase":
		ws = range(1, S.wagons.size() + 1)
	if ws.is_empty():
		return
	var wi: int = ws.pick_random()
	var k := Npc.new()
	root.add_child(k)
	var kl := Spr.random_look("", id)
	kl.art = "kacau_" + id
	k.setup(self, "kacau", kl, D.KACAU[id].name)
	k.d = {"id": id, "wi": wi, "fx_t": randf_range(2, 6), "claim": null, "caught": false, "wander": 0.0}
	k.position = Vector2(Train.car_x(wi) + randf_range(120, Train.car_w(wi) - 120), D.FLOOR_Y)
	k.z_index = 3
	k.alert = true
	k.speed_mul = 0.55
	k.set_face("angry" if id in ["perusuh", "sabotase"] else "happy")
	kacau.append(k)
	if not (id in S.seen):
		S.seen.append(id)
		_intro_queue.append(id)
		if ui and not _args.has("nointro"): ui.kacau_intro(id)
	banner("Awas! %s naik di %s" % [D.KACAU[id].name, D.wagon_name(S.wagons[wi - 1])])


func _tick_kacau(gm: float) -> void:
	for k in kacau.duplicate():
		if k.d.caught or k.busy:
			continue
		# berkeliaran di gerbongnya
		if not k.is_moving() and k.pose != "work":
			k.d.wander -= gm
			if k.d.wander <= 0:
				k.d.wander = randf_range(2, 6)
				var x0 := Train.car_x(k.d.wi) + 90
				k.go([Vector2(randf_range(x0, x0 + Train.car_w(k.d.wi) - 180), D.FLOOR_Y)])
		if k.d.claim != null:
			continue
		k.d.fx_t -= gm
		if k.d.fx_t <= 0:
			k.d.fx_t = randf_range(7, 11)
			_kacau_fx(k)


func _nearest_pass(x: float, wi: int) -> Npc:
	var best: Npc = null
	var bd := 1e9
	for p in passengers:
		if p.d.wi == wi and p.d.state == "seated":
			var dd := absf(p.position.x - x)
			if dd < bd:
				bd = dd
				best = p
	return best


func _kacau_fx(k: Npc) -> void:
	var id: String = k.d.id
	var fx: String = D.KACAU[id].fx
	var at := k.position + Vector2(0, -230)
	var lvm := 1.0 + float(S.lv) * 0.08
	match fx:
		"steal":
			var v := roundf(randf_range(8000, 20000) * lvm / 1000.0) * 1000.0
			S.money -= v
			float_text(at, "-" + D.rp(v), D.C_RED)
			var p := _nearest_pass(k.position.x, k.d.wi)
			if p: p.d.mood -= 12
			banner("%s beraksi! Dompet penumpang hilang" % D.KACAU[id].name)
		"freeride":
			S.money -= 6000
			float_text(at, "-" + D.rp(6000), D.C_RED)
		"fake":
			S.money -= 5000
			float_text(at, "-" + D.rp(5000), D.C_RED)
		"noise_trash":
			spawn_trash(k.position.x, k.d.wi, false)
		"damage":
			_add_damage(k.d.wi, k.position.x, false)
		"vomit":
			spawn_trash(k.position.x, k.d.wi, true)
			banner("Pemabuk muntah di lorong!")
		"steal_lug":
			var v2 := 15000.0 * lvm
			S.money -= v2
			float_text(at, "-" + D.rp(v2), D.C_RED)
		"sabotage":
			_add_damage(k.d.wi, k.position.x, true)
			banner("Sabotase! Kereta melambat sampai teknisi memperbaiki")


func _add_damage(wi: int, x: float, sab: bool) -> void:
	var n := 0
	for dd in dmg:
		if dd.wi == wi: n += 1
	if n >= 3:
		return
	x = clampf(x, Train.car_x(wi) + 100, Train.car_x(wi) + Train.car_w(wi) - 100)
	dmg.append({"x": x, "wi": wi, "claim": null, "sab": sab})
	if sab:
		S.sab = int(S.sab) + 1


func _kacau_leave(k: Npc, caught: bool) -> void:
	kacau.erase(k)
	k.alert = false
	k.d.caught = true
	if caught:
		k.set_face("angry")
	var door := _door_x(k.d.wi, k.position.x)
	# tertangkap: diam sebentar (pose ketahuan / angkat tangan), lalu lari kabur lewat pintu
	k.path.clear()
	k.set_pose("stand")
	k._refresh()
	get_tree().create_timer(0.9 if caught else 0.1).timeout.connect(func():
		if not is_instance_valid(k): return
		k.speed_mul = 1.7
		k.anim_k = 0.6
		k.go([Vector2(door, D.FLOOR_Y)], func():
			if is_instance_valid(k):
				k.dead = true
				k.fade = 0.99))


# ================================================================ kru & pemain
func _spawn_crew_all() -> void:
	for c in S.crew:
		_spawn_crew(c)


func _spawn_crew(c: Dictionary) -> Npc:
	var n := Npc.new()
	root.add_child(n)
	if typeof(c.look) != TYPE_DICTIONARY or not c.look.has("skin"):
		c.look = Spr.random_look(c.role)
	n.setup(self, "crew", c.look, c.name)
	n.d = {"role": c.role, "idle": randf_range(0, 3), "rec": c}
	n.z_index = 3
	if c.role == "masinis":
		n.position = Vector2(Train.MASINIS.x, Train.MASINIS.y) if n.art == "" else Train.masinis_pos()
		n.facing = -1
		n.set_pose("sit")
		n.z_index = 1
	else:
		n.position = Vector2(_idle_x(n), D.FLOOR_Y)
	crew.append(n)
	return n


func _spawn_player() -> void:
	player = Npc.new()
	root.add_child(player)
	var r := prole()
	var L: Dictionary = S.player.duplicate() if r == "pramugari" else Spr.random_look(r)
	L.role = "pemain" if r == "pramugari" else r
	L.art = ""
	player.setup(self, "player", L, "Kamu")
	player.d = {"idle": 0.0, "role": r}
	player.position = Vector2(Train.car_x(1) + Train.car_w(1) * 0.5, D.FLOOR_Y)
	player.z_index = 4
	player.speed_mul = 1.25


func hire(role: String) -> void:
	var cd: Dictionary = D.CREW[role]
	if not role_open(role):
		toast("Terbuka di Level %d" % cd.lv if int(S.lv) < int(cd.lv) else "Selesaikan misi Level %d dulu" % cd.lv)
		return
	if crew_count(role) >= crew_max(role):
		if role in D.HOSTS:
			toast("Tiap 5 gerbong hanya 1 %s%s" % [cd.name, " (kamu sudah memerankannya)" if prole() == role else ""])
		else:
			toast("Maksimal %d %s" % [cd.max, cd.name])
		return
	if STATION_CREW.has(role) and station_wagon(role) < 0:
		toast("%s butuh %s dulu" % [cd.name, "Gerbong Restorasi"])
		return
	if not spend(cd.cost):
		return
	var L := Spr.random_look(role)
	var nm: String = (D.NAMES_F if L.fem else D.NAMES_M).pick_random()
	var c := {"role": role, "name": nm, "look": L}
	S.crew.append(c)
	if role in S.get("fired", []): S.fired.erase(role)
	var n := _spawn_crew(c)
	n.position = Vector2(station_x(role) if STATION_CREW.has(role) else Train.car_x(1) + 100, D.FLOOR_Y)
	banner("%s %s bergabung!" % [cd.name, nm])
	add_xp(5)
	save()


func fire(role: String) -> void:
	if role == "masinis":
		return
	for i in range(S.crew.size() - 1, -1, -1):
		if S.crew[i].role == role:
			var rec: Dictionary = S.crew[i]
			S.crew.remove_at(i)
			if crew_count(role) == 0:
				if not S.has("fired"): S.fired = []
				S.fired.append(role)
			for n in crew:
				if n.d.rec == rec:
					_release(n)
					crew.erase(n)
					n.dead = true
					n.fade = 0.99
					break
			banner("%s %s berhenti bekerja" % [D.CREW[role].name, rec.name])
			save()
			return


## Kru yang hanya bekerja di gerbongnya sendiri (tidak mendatangi penumpang).
const STATION_CREW := {"barista": ["kopi", "teh", "es"], "koki": ["nasi", "geprek", "sup", "rendang", "cuanki"]}


## Wilayah kerja pramugari/pramugara AI: tiap orang memegang satu blok 5 gerbong.
## Blok pertama dipegang karakter utama kalau perannya sama.
func host_block(n: Npc) -> int:
	if n.kind == "player":
		return 0
	var role: String = n.d.get("role", "")
	var k := 1 if prole() == role else 0
	for c in crew:
		if c == n: return k
		if c.d.get("role", "") == role: k += 1
	return k


var _help := false


func _in_zone(n: Npc, x: float) -> bool:
	if n.kind == "player" or not (n.d.get("role", "") in D.HOSTS):
		return true
	var b := host_block(n)
	var lo := b * 5 + 1
	var hi := mini(lo + 4, S.wagons.size())
	if lo > S.wagons.size():
		return false
	if x < Train.car_x(lo) - 20 or x > Train.car_x(hi) + Train.car_w(hi) + 20:
		return false
	# berdua bagi tugas: pramugari di depan Gerbong Restorasi, pramugara di belakangnya (saling bantu kalau senggang)
	var role: String = n.d.role
	var mate: String = "pramugara" if role == "pramugari" else "pramugari"
	var kw := supply_wagon()
	if _help or kw < lo or kw >= hi or (crew_count(mate) == 0 and prole() != mate):
		return true
	return x < Train.car_x(kw) + Train.car_w(kw) if role == "pramugari" else x > Train.car_x(kw)


## Pramugari & pramugara berlebih (lebih dari 1 per 5 gerbong) dipulangkan.
func trim_hosts() -> void:
	for role in D.HOSTS:
		var extra := crew_count(role) - crew_max(role)
		while extra > 0:
			var idx := -1
			for i in range(S.crew.size() - 1, -1, -1):
				if S.crew[i].role == role:
					idx = i
					break
			if idx < 0: break
			var rec: Dictionary = S.crew[idx]
			S.crew.remove_at(idx)
			for c in crew.duplicate():
				if c.d.get("rec") == rec:
					_release(c)
					crew.erase(c)
					var t := trolley_of(c)
					if t: t.queue_free()
					c.queue_free()
			extra -= 1


## Batas kru: pramugari & pramugara masing-masing 1 per 5 gerbong (karakter utama ikut dihitung).
func crew_max(role: String) -> int:
	if role in D.HOSTS:
		var per := int(ceil(S.wagons.size() / 5.0))
		return maxi(0, per - (1 if prole() == role else 0))
	return int(D.CREW[role].max)


func station_wagon(role: String) -> int:
	## index gerbong (1..n) tempat kerja barista / koki, -1 kalau belum ada
	for want in ["restorasi", "makan"]:
		for i in S.wagons.size():
			if Train.kind_of(S.wagons[i]) == want:
				return i + 1
	return -1


func station_x(role: String) -> float:
	var wi := station_wagon(role)
	if wi < 0:
		return Train.car_x(1) + 150
	var k := Train.kind_of(S.wagons[wi - 1])
	if k == "makan":
		var cx := Train.counter_x(wi)
		return lerpf(cx.x, cx.y, 0.62 if role == "koki" else 0.3)
	if k == "restorasi":
		return Train.kitchen_x(wi, role)
	return Train.post_x(wi, k)


## "" = langsung bisa diantar; "barista"/"koki" = perlu dibuat dulu di stasiun kerja
func prep_role(item: String) -> String:
	# kru chef & barista menyiapkan isi troli saat pelayan mengisinya; kalau kamu yang jadi chef / barista,
	# pesanan bagianmu kamu buat dulu di dapur, lalu pramugari mengantarnya
	var r := prole()
	if STATION_CREW.has(r) and item in STATION_CREW[r] and station_wagon(r) > 0:
		return r
	return ""


func _idle_x(n: Npc) -> float:
	var role: String = n.d.get("role", "")
	if STATION_CREW.has(role):
		return station_x(role) + randf_range(-12, 12)
	var cd: Dictionary = D.CREW.get(role, {})
	var post: String = cd.get("post", "")
	for want in [post, "makan" if post == "restorasi" else ""]:
		if want == "": continue
		for i in S.wagons.size():
			if Train.kind_of(S.wagons[i]) == want:
				return Train.post_x(i + 1, want) + randf_range(-40, 40)
	var ws := range(1, S.wagons.size() + 1)
	var wi: int = ws.pick_random()
	return Train.car_x(wi) + randf_range(120, Train.car_w(wi) - 120)


func _cats(n: Npc) -> Array:
	if n.kind == "player":
		var c: Array = D.CREW[prole()].cat.duplicate()
		for r in ["kebersihan", "keamanan", "kondektur", "medis", "teknisi"]:
			if training(r):
				for x in D.CREW[r].cat:
					if not (x in c): c.append(x)
		return c
	return D.CREW[n.d.role].cat


# ================================================================ karakter utama: peran & kontrol analog
## Peran yang bisa dimainkan (job desk sama dengan kru AI peran itu).
const PLAY_ROLES := ["pramugari", "kebersihan", "koki", "barista", "keamanan", "pramugara", "kondektur", "medis", "teknisi", "restorasi", "bagasi", "tiket"]
var joy := 0.0                 # -1..1 dari joystick / A-D
var cam_follow := true         # kamera menempel ke karakter utama
var _manual_t := 0.0           # sesaat setelah digerakkan manual: pemain tidak mengambil tugas otomatis
var _key_joy := 0.0


func prole() -> String:
	var r: String = S.get("prole", "pramugari") if not S.is_empty() else "pramugari"
	return r if D.CREW.has(r) else "pramugari"


func set_player_role(r: String) -> void:
	S.prole = r
	trim_hosts()
	_ensure_staff()
	if player and is_instance_valid(player):
		_release(player)
		player_q.clear()
		var pos := player.position
		player.queue_free()
		_spawn_player()
		player.position = pos
	banner("Kamu sekarang %s. %s" % [D.CREW[r].name, D.CREW[r].desc])
	if ui: ui.refresh_action()
	save()


## Tugas yang boleh dikerjakan karakter utama sesuai job desk perannya.
# ---------------------------------------------------------------- troli (benda terpisah dari karakter)
func someone_say_test() -> void:
	for c in crew:
		if c.d.role == "barista": c.say("Dapur aman?", 30)


func money_int() -> int:
	return int(S.money)


func trolley_of(n: Npc) -> Node2D:
	var t = trolleys.get(n)
	return t if t != null and is_instance_valid(t) else null


## Troli dibawa atau ditinggal (hanya karakter utama; kru AI selalu membawa).
func carrying(n: Npc) -> bool:
	var t := trolley_of(n)
	return t != null and t.carried


func leave_trolley() -> void:
	var t := trolley_of(player)
	if t:
		t.carried = false
		toast("Troli ditinggal di sini — ketuk troli untuk membawanya lagi")


func take_trolley() -> void:
	var t := trolley_of(player)
	if t == null or t.carried:
		return
	var tx: float = t.position.x - t.offset_x() * player.facing
	if absf(player.position.x - tx) > 30:
		player_q.clear()
		_release(player)
		player.busy = false
		player.go([Vector2(tx, D.FLOOR_Y)], func():
			if is_instance_valid(t):
				t.carried = true
				player.facing = t.facing)
	else:
		t.carried = true
		player.facing = t.facing
	toast("Troli dibawa")


func _sync_trolleys() -> void:
	var owners: Array = []
	if player and is_instance_valid(player): owners.append(player)
	owners += crew
	for n in owners:
		if not is_instance_valid(n) or n.dead: continue
		var want: bool = is_server(n) and supply_wagon() > 0 and n.get_parent() == root
		var t := trolley_of(n)
		if want and t == null:
			t = TrolleyNode.new()
			t.g = self
			t.owner_n = n
			root.add_child(t)
			t.facing = n.facing
			t.position = n.position + Vector2(t.offset_x() * n.facing, 0)
			trolleys[n] = t
		elif not want and t != null:
			t.queue_free()
			trolleys.erase(n)
	for k in trolleys.keys():
		if not is_instance_valid(k) or not is_instance_valid(trolleys[k]):
			if is_instance_valid(trolleys[k]): trolleys[k].queue_free()
			trolleys.erase(k)


## Dari menu troli: makanan/minuman di-drop ke meja/penumpang (koordinat dunia).
func drop_item(item: String, wp: Vector2) -> void:
	var lp := wp - root.position
	var best: Npc = null
	var bd := 1e9
	for p in passengers:
		if p.d.state != "seated": continue
		var d2 := absf(p.position.x - lp.x) + absf((p.position.y - 120) - lp.y) * 0.5
		if (p.hit(wp) or d2 < 150) and d2 < bd:
			bd = d2
			best = p
	if best == null:
		toast("Taruh di meja penumpang yang memesan")
		return
	if best.d.req == "":
		toast("%s belum memesan apa-apa" % best.nm)
		return
	if not has_in_cart(player, item):
		toast("%s habis di troli" % D.ITEMS[item].name)
		return
	if best.d.req != item:
		# salah kasih: barang terpakai, penumpang kecewa, pesanannya tetap menunggu
		cart(player)[item] = int(cart(player)[item]) - 1
		best.d.mood = clampf(float(best.d.mood) - 14, 0, 100)
		best.face = "angry"
		best.say("Lho, saya pesan %s, bukan %s..." % [D.ITEMS[best.d.req].name.to_lower(), D.ITEMS[item].name.to_lower()], 2.8)
		float_text(best.global_position + Vector2(0, -260), "Salah pesanan!", D.C_RED)
		var bp := best
		get_tree().create_timer(2.5).timeout.connect(func(): if is_instance_valid(bp): bp.face = "happy")
		return
	var tt := trolley_of(player)
	if tt and not tt.carried and absf(tt.position.x - best.position.x) > 700:
		toast("Troli terlalu jauh — bawa trolinya ke dekat penumpang")
		return
	if best.d.rby != null and is_instance_valid(best.d.rby) and best.d.rby != player:
		_release(best.d.rby)
	# disajikan langsung ke meja
	cart(player)[item] = int(cart(player)[item]) - 1
	_serve_done(best, item, "Kamu")
	float_text(best.global_position + Vector2(0, -260), "Disajikan!", D.C_GREEN)


# ---------------------------------------------------------------- tas ke rak bagasi (tahan & lepas)
func _pick_bag(wp: Vector2) -> Npc:
	for p in passengers:
		if p.d.req == "koper" and p.d.state == "seated" and not p.d.get("bag_up", false):
			var r: Rect2 = p.bag_rect()
			if r.size.x > 0 and Rect2(r.position + p.global_position, r.size).grow(18).has_point(wp):
				return p
	return null


func _bag_drop() -> void:
	var p := _bag_p
	_bag_p = null
	tf.hl = {}
	if p == null or not is_instance_valid(p):
		return
	p.d.erase("bag_drag")
	var lp := _mouse_w - root.position
	var rk := Train.rack(int(p.d.wi))
	if rk.is_empty():
		return
	var on_rack: bool = lp.x > rk.x0 - 60 and lp.x < rk.x1 + 60 and absf(lp.y - (rk.y - rk.h / 2)) < 140
	if not on_rack:
		toast("Taruh koper di rak bagasi di atas kursinya")
		return
	if not player_can({"t": "req", "o": p}):
		toast("Bukan tugas %s — itu tugas %s" % [D.CREW[prole()].name, _who_can({"t": "req", "o": p})])
		return
	if p.d.rby != null and is_instance_valid(p.d.rby) and p.d.rby != player:
		_release(p.d.rby)
	p.d.bag_x = lp.x
	_serve_done(p, "koper", "Kamu")
	float_text(Vector2(lp.x, rk.y - 60) + root.position, "Koper di rak!", D.C_GREEN)



func supply_wagon() -> int:
	## Gerbong Restorasi (atau Gerbong Makan) tempat mengisi keranjang; -1 kalau tidak ada
	for k in ["restorasi", "makan"]:
		for i in S.wagons.size():
			if Train.kind_of(S.wagons[i]) == k:
				return i + 1
	return -1


func supply_x() -> float:
	var wi := supply_wagon()
	if wi < 0:
		return Train.car_x(1) + 150
	return Train.post_x(wi, Train.kind_of(S.wagons[wi - 1])) - 60


func cart(n: Npc) -> Dictionary:
	if not n.d.has("cart"):
		n.d.cart = {}
	return n.d.cart


func cart_count(n: Npc) -> int:
	var t := 0
	for k in cart(n): t += int(cart(n)[k])
	return t


func cart_cap(_n: Npc) -> int:
	return D.TROLLEY_CAP


## Isi troli yang diatur pemain (dipakai juga oleh kru pelayan).
func loadout() -> Dictionary:
	if not S.has("loadout") or typeof(S.loadout) != TYPE_DICTIONARY or S.loadout.is_empty():
		S.loadout = (D.DEFAULT_LOADOUT if int(S.lv) >= D.LV_DRINK else D.LOADOUT_LV3).duplicate()
	return S.loadout


func loadout_total() -> int:
	var t := 0
	for k in loadout(): t += int(loadout()[k])
	return t


func set_loadout(item: String, delta: int) -> void:
	var lo := loadout()
	var cur := int(lo.get(item, 0))
	if delta > 0 and loadout_total() >= D.TROLLEY_CAP:
		toast("Troli penuh (%d tempat)" % D.TROLLEY_CAP)
		return
	cur = maxi(0, cur + delta)
	if cur == 0: lo.erase(item)
	else: lo[item] = cur


## Urutan barang di rak troli (untuk digambar).
func cart_list(n: Npc) -> Array:
	var out := []
	var c := cart(n)
	for it in D.CART_ITEMS:
		for k in int(c.get(it, 0)):
			out.append(it)
	return out


## Pesanan ini harus diambil dari keranjang (makanan/minuman yang belum disiapkan barista/koki).
func needs_cart(item: String, prep: String) -> bool:
	return item in D.CART_ITEMS and prep != "ready"


func has_in_cart(n: Npc, item: String) -> bool:
	return int(cart(n).get(item, 0)) > 0


func is_server(n: Npc) -> bool:
	var r: String = prole() if n.kind == "player" else n.d.get("role", "")
	return r in D.SERVERS


func player_can(j: Dictionary) -> bool:
	var r := prole()
	var cats := _cats(player)
	match j.t:
		"chat": return true
		"greet", "guide", "call": return r in D.HOSTS
		"restock": return r in D.SERVERS
		"req":
			if STATION_CREW.has(r):
				return false
			return _can_item(player, j.o.d.req, j.o.d.get("prep", ""))
		"prep":
			return STATION_CREW.has(r) and j.o.d.req in STATION_CREW[r]
		"trash": return "clean" in cats
		"ticket": return "ticket" in cats
		"repair": return "repair" in cats
		"kacau":
			for c in D.KACAU[j.o.d.id].by:
				if c in cats: return true
			return false
	return false


func _who_can(j: Dictionary) -> String:
	var names := []
	for r in PLAY_ROLES:
		var ok := false
		match j.t:
			"chat": ok = true
			"greet", "guide", "call": ok = r in D.HOSTS
			"req": ok = r in D.ITEMS[j.o.d.req].roles or (j.o.d.get("prep", "") == "ready" and r in ["pramugari", "pramugara", "restorasi"])
			"trash": ok = "clean" in D.CREW[r].cat
			"ticket": ok = "ticket" in D.CREW[r].cat
			"repair": ok = "repair" in D.CREW[r].cat
			"kacau":
				for c in D.KACAU[j.o.d.id].by:
					if c in D.CREW[r].cat: ok = true
		if ok: names.append(D.CREW[r].name)
	return ", ".join(names.slice(0, 3))


## Tombol aksi: kerjakan tugas job desk terdekat dalam jangkauan.
func player_action() -> void:
	if player == null or player.busy:
		return
	var it := near_interact()
	if not it.is_empty() and (it.t in ["stand", "drop", "sit", "door", "light", "cat", "plant", "pick"]) and (it.t in ["stand", "drop"] or _player_job().is_empty()):
		do_interact(it)
		return
	var j := _player_job()
	if not j.is_empty() and j.t == "order":
		order_from_kitchen(j.o)
		return
	if j.is_empty():
		toast("Tidak ada tugas %s di dekatmu" % D.CREW[prole()].name)
		return
	_manual_t = 0.0
	_start_job(player, j)


func action_hint() -> String:
	if player == null or not is_instance_valid(player):
		return ""
	if player.busy:
		return "Bekerja..."
	var it := near_interact()
	if not it.is_empty() and it.t in ["stand", "drop"]:
		return it.label
	var j := _player_job()
	if j.is_empty() and not it.is_empty():
		return it.label
	if j.is_empty():
		if is_server(player) and _missing_cart_req(player):
			return "Isi di Restorasi"
		return ""
	match j.t:
		"order": return "Minta %s buatkan" % ("chef" if _maker(j.o.d.req) == "koki" else "barista")
		"restock": return "Isi keranjang"
		"chat": return "Ngobrol"
		"greet": return "Sapa penumpang"
		"guide": return "Tunjukkan kursi"
		"call": return "Panggil " + ("Petugas Medis" if j.o.kind == "pass" else "Keamanan")
		"req": return "Angkat koper" if j.o.d.req == "koper" else "Antar"
		"prep": return "Buat " + D.ITEMS[j.o.d.req].name.to_lower()
		"trash": return "Bersihkan"
		"ticket": return "Cek tiket"
		"repair": return "Perbaiki"
		"kacau": return "Tangani"
	return "Kerjakan"


## Tugas tombol aksi pemain. Kalau tidak ada tugas (atau cuma ngobrol) tapi di dekatnya ada penumpang
## yang memesan barang yang tidak ada di troli: "minta koki/barista buatkan".
func _player_job() -> Dictionary:
	var j := _find_job(player, true, 220.0)
	if (j.is_empty() or j.t == "chat") and is_server(player):
		var o := _order_target()
		if o: return {"t": "order", "o": o}
	return j


func _maker(item: String) -> String:
	return "koki" if item in D.MEALS or D.ITEMS[item].get("kind", "") == "makan" else "barista"


func _order_target() -> Npc:
	var best: Npc = null
	var bd := 220.0
	for p in passengers:
		var rq: String = p.d.get("req", "")
		if rq == "" or p.d.state != "seated" or p.d.get("kitchen", false) or p.d.rby != null:
			continue
		if not (rq in D.CART_ITEMS) or has_in_cart(player, rq) or not _can_item(player, rq, ""):
			continue
		var dd := absf(p.position.x - player.position.x)
		if dd < bd and absf(p.position.y - player.position.y) < 300:
			bd = dd
			best = p
	return best


## Pesan ke dapur: koki / barista membuatkan, lalu barangnya dimasukkan ke troli pemain.
func order_from_kitchen(p: Npc) -> void:
	var it: String = p.d.req
	var who := _maker(it)
	if cart_count(player) >= cart_cap(player):
		toast("Troli penuh — antar dulu isinya")
		return
	p.d.kitchen = true
	var maker: Npc = null
	for c in crew:
		if is_instance_valid(c) and c.d.get("role", "") == who:
			maker = c
			break
	var nm := (maker.nm if maker else ("Chef Rama" if who == "koki" else "Mas Bayu"))
	player.say("%s, tolong buatkan %s ya!" % [("Chef" if who == "koki" else "Mas"), D.ITEMS[it].name.to_lower()])
	toast("%s membuatkan %s…" % [nm, D.ITEMS[it].name.to_lower()])
	if maker and not maker.busy:
		maker.say("Siap, segera!")
		maker.work(4.0, func(): pass)
	var dur := float(D.ITEMS[it].get("dur", 2.0)) * 2.5
	get_tree().create_timer(dur).timeout.connect(func():
		if is_instance_valid(p): p.d.kitchen = false
		if cart_count(player) >= cart_cap(player):
			toast("%s siap, tapi troli penuh" % D.ITEMS[it].name)
			return
		cart(player)[it] = int(cart(player).get(it, 0)) + 1
		toast("%s sudah masuk troli" % D.ITEMS[it].name)
		if ui: ui.refresh_action())


## Gambar untuk tombol aksi hijau (barang yang diantar, tas yang diangkat, tanaman, dll.)
func action_icon() -> Texture2D:
	if player == null or not is_instance_valid(player) or player.busy:
		return null
	var it := near_interact()
	var j := {}
	if it.is_empty() or not (it.t in ["stand", "drop"]):
		j = _player_job()
	if j.is_empty() and not it.is_empty():
		match it.t:
			"plant": return Spr.icon("plant", 96)
			"cat": return Spr.icon("cat", 96)
			"door": return Spr.icon("door", 96)
			"light": return Spr.icon("light", 96)
			"sit", "stand": return Spr.icon("seat", 96)
		return null
	if j.is_empty():
		if is_server(player) and _missing_cart_req(player): return Spr.icon("serve", 96)
		return null
	match j.t:
		"req", "prep", "order":
			var rq: String = j.o.d.req
			if rq == "koper":
				var b: String = j.o.d.get("bag", "")
				if b != "" and ResourceLoader.exists("res://assets/bags/%s.png" % b):
					return load("res://assets/bags/%s.png" % b)
			return Spr.icon(rq, 96)
		"restock": return Spr.icon("serve", 96)
		"chat": return Spr.icon("chat", 96)
		"greet": return Spr.icon("wave", 96)
		"guide": return Spr.icon("guide", 96)
		"call": return Spr.icon("alert", 96)
		"trash": return Spr.icon("broom", 96)
		"ticket": return Spr.icon("tiket", 96)
		"repair": return Spr.icon("wrench", 96)
		"kacau": return Spr.icon("alert", 96)
	return null


## Ada pesanan yang bisa kuantar tapi barangnya tidak ada di keranjang?
func _missing_cart_req(n: Npc) -> bool:
	for p in passengers:
		var pr: String = p.d.get("prep", "")
		if p.d.req != "" and pr != "need" and p.d.state == "seated" and p.d.rby == null and _can_item(n, p.d.req, pr) and needs_cart(p.d.req, pr) and not has_in_cart(n, p.d.req) and int(loadout().get(p.d.req, 0)) > 0:
			return true
	return false


func _tick_joy(dt: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var j := clampf(joy + _key_joy, -1.0, 1.0)
	if _manual_t > 0: _manual_t -= dt
	if absf(j) > 0.15 and p_seat != "":
		player_stand_up()
	if absf(j) > 0.15:
		cam_follow = true
		_manual_t = 4.0
		if player.busy:
			_release(player)
			player.busy = false
			player.work_dur = 0.0
			player.on_done = Callable()
		player_q.clear()
		var lo := Train.loco_cabin_x()
		var hi := Train.car_x(S.wagons.size()) + Train.car_w(S.wagons.size()) - 30.0
		# pintu sambungan yang tertutup menghalangi
		for gi in range(0, S.wagons.size()):
			if door_closed(gi):
				var ga := Train.car_x(gi) + Train.car_w(gi)
				var gb := Train.car_x(gi + 1)
				if player.position.x <= ga + 2: hi = minf(hi, ga - 24)
				elif player.position.x >= gb - 2: lo = maxf(lo, gb + 24)
		var tx := clampf(player.position.x + signf(j) * 80.0, lo, hi)
		player.speed_mul = 1.25 * absf(j) * (2.0 if running else 1.0) / maxf(speed, 1.0)
		if absf(tx - player.position.x) > 2:
			player.go([Vector2(tx, D.FLOOR_Y)])
		else:
			player.path.clear()
			player.set_pose("stand")
	elif _manual_t > 0 and not player.busy and player.is_moving() and player.job.is_empty():
		player.path.clear()
		player.set_pose("stand")
		player.speed_mul = 1.25
	if cam_follow and not _press and _drag_p == null:
		var px := player.global_position.x
		cam.position.x = lerpf(cam.position.x, px, 1.0 - exp(-5.0 * dt))
		_clamp_cam()


func _can_item(n: Npc, item: String, prep := "") -> bool:
	var r: String = prole() if n.kind == "player" else n.d.role
	if STATION_CREW.has(r):
		return false
	if n.kind == "player" and ((item == "obat" and training("medis")) or (item == "tiket" and training("kondektur"))):
		return true
	if prep == "ready" and r in ["pramugari", "pramugara", "restorasi"]:
		return true
	return r in D.ITEMS[item].roles


func _find_job(n: Npc, manual := false, reach := 1e9) -> Dictionary:
	var cats := _cats(n)
	var all := "all" in cats
	var auto_s: bool = n.kind != "player" or S.auto_serve or manual
	var auto_c: bool = n.kind != "player" or S.auto_clean or manual
	var best := {}
	var bd := 1e9
	var x := n.position.x
	var role: String = prole() if n.kind == "player" else n.d.role
	# barista & koki: membuat pesanan di stasiun kerjanya (pemain juga boleh mengerjakan tugas kru yang belum bergabung)
	if STATION_CREW.has(role):
		var oldest: Npc = null
		if station_wagon(role) > 0 and not (manual and absf(station_x(role) - x) > reach):
			for p in passengers:
				if p.d.req in STATION_CREW[role] and p.d.get("prep", "") == "need" and p.d.get("pby") == null and p.d.rby == null and p.d.state == "seated":
					if oldest == null or float(p.d.rt) > float(oldest.d.rt):
						oldest = p
		if oldest: return {"t": "prep", "o": oldest}
		if n.kind != "player": return {}
	if auto_s:
		for p in passengers:
			var pr: String = p.d.get("prep", "")
			if pr == "need" and p.d.req != "" and prep_role(p.d.req) == "":
				p.d.prep = ""            # barista/koki sudah tidak ada: siapa saja boleh membuat
				pr = ""
			if pr == "need":
				continue                 # tunggu dibuat barista / koki
			if p.d.req != "" and p.d.rby == null and p.d.get("pby") == null and p.d.state == "seated" and _can_item(n, p.d.req, pr):
				if needs_cart(p.d.req, pr) and (not has_in_cart(n, p.d.req) or (n.kind == "player" and not carrying(n))):
					continue           # ambil dulu di Gerbong Makan / bawa troli
				var dd := absf(p.position.x - x)
				if p.d.get("called", false): dd *= 0.2      # dipanggil pramugari: prioritas
				if dd < bd and dd <= reach and _in_zone(n, p.position.x):
					bd = dd
					best = {"t": "req", "o": p}
	# tugas pramugari/pramugara: sapa, tunjukkan kursi, panggil kru darurat
	if role in D.HOSTS:
		for p in passengers:
			var px := absf(p.position.x - x)
			if px > reach or not _in_zone(n, p.position.x): continue
			if p.d.get("greet", false) and p.d.get("gby") == null and p.d.state in ["board", "seated", "lost"] and p.get_parent() == root:
				if px * 0.5 < bd:
					bd = px * 0.5
					best = {"t": "greet", "o": p}
			if p.d.state == "lost" and p.d.get("guby") == null:
				if px * 0.3 < bd:
					bd = px * 0.3
					best = {"t": "guide", "o": p}
			if p.d.req == "obat" and not training("medis") and not p.d.get("called", false) and p.d.get("cby") == null and p.d.state == "seated":
				if px * 0.4 < bd:
					bd = px * 0.4
					best = {"t": "call", "o": p}
		for k in kacau:
			if not training("keamanan") and not k.d.caught and k.d.claim == null and not k.d.get("called", false) and k.d.get("cby") == null and k.d.get("seen", true):
				var kx := absf(k.position.x - x)
				if kx <= reach and _in_zone(n, k.position.x) and kx * 0.6 < bd:
					bd = kx * 0.6
					best = {"t": "call", "o": k}
	# isi keranjang di Gerbong Makan: kalau dekat konter (manual) atau ada pesanan yang barangnya habis
	if is_server(n) and supply_wagon() > 0 and cart_count(n) < cart_cap(n) and (n.kind != "player" or carrying(n)):
		var dsx := absf(supply_x() - x)
		if manual:
			if dsx <= reach and dsx < bd:
				bd = dsx
				best = {"t": "restock"}
		elif auto_s and best.is_empty() and (cart_count(n) == 0 or _missing_cart_req(n)):
			best = {"t": "restock"}
			bd = dsx
	if auto_c and (all or "clean" in cats):
		for t in trash:
			if t.claim == null:
				var dd2: float = absf(t.x - x) * (0.9 if n.kind != "player" else 1.3)
				if dd2 < bd and absf(t.x - x) <= reach and _in_zone(n, t.x):
					bd = dd2
					best = {"t": "trash", "o": t}
	# periksa tiket selama perjalanan
	if "ticket" in cats and int(S.lv) >= D.LV_TICKET and S.phase == "run" and auto_s:
		for p in passengers:
			if p.d.state == "seated" and not p.d.get("tix", false) and p.d.get("tby") == null:
				var tx2 := absf(p.position.x - x)
				if tx2 <= reach and tx2 * 1.5 < bd:
					bd = tx2 * 1.5
					best = {"t": "ticket", "o": p}
	if n.kind != "player" or manual:
		for k in kacau:
			if k.d.claim == null and not k.d.caught:
				var ok := false
				for c in D.KACAU[k.d.id].by:
					if c in cats: ok = true
				if ok:
					var dd3 := absf(k.position.x - x) * (0.1 if k.d.get("called", false) else 0.5)
					if dd3 < bd and absf(k.position.x - x) <= reach and _in_zone(n, k.position.x):
						bd = dd3
						best = {"t": "kacau", "o": k}
		if "repair" in cats:
			for dd in dmg:
				if dd.claim == null:
					var d4: float = absf(dd.x - x)
					if d4 < bd and d4 <= reach and _in_zone(n, dd.x):
						bd = d4
						best = {"t": "repair", "o": dd}
	# ngobrol hanya kalau tidak ada tugas lain di dekatmu
	if best.is_empty() and manual and n.kind == "player":
		for p in passengers:
			if p.d.state == "seated" and p.d.req == "" and float(p.d.get("chat_cd", 0.0)) <= 0:
				var cx := absf(p.position.x - x)
				if cx <= reach and cx < bd:
					bd = cx
					best = {"t": "chat", "o": p}
	return best


func _job_valid(j: Dictionary) -> bool:
	match j.t:
		"restock": return supply_wagon() > 0
		"greet": return is_instance_valid(j.o) and passengers.has(j.o) and j.o.d.get("greet", false) and j.o.get_parent() == root
		"chat": return is_instance_valid(j.o) and passengers.has(j.o) and j.o.d.state == "seated"
		"guide": return is_instance_valid(j.o) and passengers.has(j.o) and j.o.d.state == "lost"
		"call":
			if not is_instance_valid(j.o) or j.o.d.get("called", false): return false
			if j.o.kind == "pass": return passengers.has(j.o) and j.o.d.req == "obat"
			return kacau.has(j.o) and not j.o.d.caught
		"req": return is_instance_valid(j.o) and j.o.d.req != "" and j.o.d.state == "seated"
		"prep": return is_instance_valid(j.o) and j.o.d.req != "" and j.o.d.state == "seated" and j.o.d.get("prep", "") == "need"
		"trash": return trash.has(j.o)
		"ticket": return is_instance_valid(j.o) and passengers.has(j.o) and j.o.d.state == "seated" and not j.o.d.get("tix", false)
		"kacau": return is_instance_valid(j.o) and kacau.has(j.o)
		"repair": return dmg.has(j.o)
	return false


func _claim(j: Dictionary, n: Npc) -> void:
	match j.t:
		"greet": j.o.d.gby = n
		"guide": j.o.d.guby = n
		"call": j.o.d.cby = n
		"req": j.o.d.rby = n
		"prep": j.o.d.pby = n
		"trash": j.o.claim = n
		"ticket": j.o.d.tby = n
		"kacau": j.o.d.claim = n
		"repair": j.o.claim = n


func _release(n: Npc) -> void:
	if n.job.is_empty():
		return
	var j: Dictionary = n.job
	if _job_valid(j):
		match j.t:
			"greet", "guide", "call", "ticket":
				var key: String = {"greet": "gby", "guide": "guby", "call": "cby", "ticket": "tby"}[j.t]
				if j.o.d.get(key) == n: j.o.d[key] = null
			"req":
				if j.o.d.rby == n: j.o.d.rby = null
			"prep":
				if j.o.d.get("pby") == n: j.o.d.pby = null
			"trash", "repair":
				if j.o.claim == n: j.o.claim = null
			"kacau":
				if j.o.d.claim == n:
					j.o.d.claim = null
					j.o.busy = false
	n.job = {}
	n.busy = false


func _job_x(j: Dictionary, n: Npc) -> float:
	var tx := 0.0
	match j.t:
		"restock": tx = supply_x()
		"greet", "guide", "call", "chat", "ticket": tx = j.o.position.x + (70.0 if n.position.x > j.o.position.x else -70.0)
		"req": tx = j.o.position.x + (50.0 if n.position.x > j.o.position.x else -50.0)
		"prep": tx = station_x(n.d.role)
		"trash": tx = j.o.x + (40.0 if n.position.x > j.o.x else -40.0)
		"kacau": tx = j.o.position.x + (70.0 if n.position.x > j.o.position.x else -70.0)
		"repair": tx = j.o.x
	# kru & pemain tetap di dalam kereta
	var n_w: int = S.wagons.size()
	return clampf(tx, Train.car_x(1) + 30.0, Train.car_x(n_w) + Train.car_w(n_w) - 30.0)


func _job_dur(j: Dictionary, n: Npc) -> float:
	var pl := n.kind == "player"
	match j.t:
		"restock": return 1.6 if pl else 2.0
		"greet": return 0.9
		"ticket": return 1.1
		"chat": return 2.8
		"guide": return 1.2
		"call": return 1.0
		"prep":
			var it0: String = j.o.d.req
			return float(D.ITEMS[it0].dur) * (0.6 if n.d.role == "barista" else 0.7) * (0.75 if has_wagon("restorasi") and n.d.role == "koki" else 1.0)
		"req":
			var it: String = j.o.d.req
			var dur: float = D.ITEMS[it].dur
			if j.o.d.get("prep", "") == "ready":
				return 0.9
			if not pl:
				var r: String = n.d.role
				if r == "barista" and it in ["kopi", "teh"]: dur *= 0.6
				if r == "koki" and it in D.MEALS: dur *= 0.7
			elif it in ["obat"]:
				dur *= 1.4
			if it in D.MEALS and has_wagon("restorasi"): dur *= 0.75
			return dur
		"trash": return D.CLEAN_DUR * (2.0 if j.o.vomit else 1.0) * (0.8 if not pl else 1.0)
		"kacau": return float(D.KACAU[j.o.d.id].hard) * (0.6 if not pl else 1.0)
		"repair": return (5.0 if pl else 3.0) * (0.5 if has_wagon("derek") else 1.0)
	return 1.0


func _start_job(n: Npc, j: Dictionary) -> void:
	if n.kind == "player":
		n.speed_mul = 1.25
	n.job = j
	n.busy = true
	_claim(j, n)
	if j.t == "kacau":
		j.o.busy = true
		j.o.path.clear()
		j.o.set_pose("stand")
	var tx := _job_x(j, n)
	n.go([Vector2(tx, D.FLOOR_Y)], func():
		if not is_instance_valid(n): return
		if not _job_valid(j):
			_release(n)
			return
		if j.t == "restock":
			for c in crew:
				if STATION_CREW.has(c.d.role) and not c.busy and not c.is_moving():
					c.work(_job_dur(j, n), func(): pass)          # barista / koki menyiapkan pesanan
		if j.t == "ticket" and randf() < 0.5: n.say("Permisi, tiketnya?", 1.2)
		if j.t == "chat":
			var line: Array = D.CHAT_PLAYER.pick_random()
			n.say(line[0], 1.6)
			var op: Npc = j.o
			get_tree().create_timer(1.3).timeout.connect(func():
				if is_instance_valid(n): n.say_t = 0.0
				if is_instance_valid(op): op.say(line[1], 2.2))
		var o_x: float = j.o.position.x if j.t in ["req", "kacau", "greet", "guide", "call", "chat", "ticket"] else (n.position.x + 1.0 if j.t in ["prep", "restock"] else j.o.x)
		n.facing = 1 if o_x > n.position.x else -1
		n.face = "angry" if j.t == "kacau" else "happy"
		if j.t == "guide" and is_instance_valid(j.o): j.o.path.clear()
		n.work(_job_dur(j, n), func(): _finish(n, j)))
	if n.position.distance_to(Vector2(tx, D.FLOOR_Y)) < 1:
		pass


func _finish(n: Npc, j: Dictionary) -> void:
	if not _job_valid(j):
		_release(n)
		return
	var who: String = "Kamu" if n.kind == "player" else D.CREW[n.d.role].name
	match j.t:
		"chat":
			var cp: Npc = j.o
			cp.d.chat_cd = 40.0
			cp.d.mood = clampf(float(cp.d.mood) + 5, 0, 100)
			add_xp(1)
		"greet":
			var gp: Npc = j.o
			gp.d.greet = false
			gp.d.gby = null
			gp.d.mood = clampf(float(gp.d.mood) + 8, 0, 100)
			float_text(gp.global_position + Vector2(0, -230), "Selamat datang!", D.C_PINK)
			add_xp(1)
		"guide":
			var lp: Npc = j.o
			lp.d.guby = null
			lp.d.mood = clampf(float(lp.d.mood) + 6, 0, 100)
			float_text(lp.global_position + Vector2(0, -230), "Kursi Anda di sana", D.C_GREEN)
			add_xp(2)
			mission("guide")
			_go_seat(lp)
		"ticket":
			var tp: Npc = j.o
			tp.d.tix = true
			tp.d.tby = null
			if tp.d.get("gelap", false):
				tp.d.gelap = false
				var tf2: float = float(D.tier_info(S.wagons[int(tp.d.wi) - 1]).fare) * maxi(1, int(tp.d.legs)) + 15000.0
				tp.say("Maaf, saya belum beli tiket...", 2.4)
				tp.d.mood = clampf(float(tp.d.mood) - 6, 0, 100)
				earn(tf2, tp.position + Vector2(0, -230))
				banner("Penumpang gelap! %s membayar tiket + denda" % tp.nm)
				add_xp(3)
			else:
				float_text(tp.global_position + Vector2(0, -230), "Tiket sah", D.C_GREEN)
				add_xp(1)
			mission("ticket")
		"call":
			var o: Npc = j.o
			o.d.cby = null
			o.d.called = true
			var roles: Array = ["medis"] if o.kind == "pass" else []
			if o.kind != "pass":
				for r in D.CREW:
					for c in D.KACAU[o.d.id].by:
						if c in D.CREW[r].cat and not r in roles: roles.append(r)
			var found := ""
			for r in roles:
				if crew_count(r) > 0:
					found = D.CREW[r].name
					break
			if found != "":
				banner("%s memanggil %s!" % [who, found])
			elif o.kind == "pass":
				# belum ada petugas medis: pertolongan pertama dulu
				o.d.rt = 0.0
				o.d.mood = clampf(float(o.d.mood) + 5, 0, 100)
				banner("Pertolongan pertama diberikan. Rekrut Petugas Medis di Karyawan agar bisa diobati.")
			else:
				banner("Belum ada Petugas Keamanan — rekrut di Karyawan untuk menangani %s" % D.KACAU[o.d.id].name)
			add_xp(2)
		"restock":
			var c := cart(n)
			c.clear()
			var lo := loadout()
			for it in lo:
				if _can_item(n, it, ""):
					c[it] = int(lo[it])
			if n.kind == "player":
				toast("Keranjang terisi: %d makanan & minuman" % cart_count(n))
		"prep":
			var pp: Npc = j.o
			pp.d.prep = "ready"
			pp.d.pby = null
			pp.d.made_by = n.d.role
			pp.bubble_ready = true
			if randf() < 0.5:
				banner("%s selesai membuat %s, siap diantar" % [who, D.ITEMS[pp.d.req].name.to_lower()])
		"req":
			var p: Npc = j.o
			var it: String = p.d.req
			if needs_cart(it, p.d.get("prep", "")):
				if not has_in_cart(n, it):
					_release(n)
					n.job = {}
					n.busy = false
					return
				cart(n)[it] = int(cart(n)[it]) - 1
			_serve_done(p, it, who)
		"trash":
			j.o.node.queue_free()
			trash.erase(j.o)
			add_xp(1)
			mission("clean")
		"kacau":
			var k: Npc = j.o
			var kd: Dictionary = D.KACAU[k.d.id]
			if float(kd.fine) > 0:
				earn(float(kd.fine), k.position + Vector2(0, -240))
			S.stats.caught += 1
			add_xp(10 + int(kd.lv))
			banner("%s ditangani %s!" % [kd.name, who])
			mission("catch")
			_kacau_leave(k, true)
		"repair":
			dmg.erase(j.o)
			mission("repair")
			if j.o.get("lamp", false): S.lights_off[str(int(j.o.wi))] = false
			if j.o.sab:
				S.sab = maxi(0, int(S.sab) - 1)
			add_xp(4)
			banner("%s memperbaiki kerusakan" % who)
	n.job = {}
	n.busy = false


func _serve_done(p: Npc, it: String, who: String) -> void:
	var price: float = D.ITEMS[it].price
	# rantai layanan (combo): melayani berturut-turut tanpa jeda lama = tip tambahan
	if it != "koper":
		if float(S.min) - _combo_last <= 30.0: _combo += 1
		else: _combo = 1
		_combo_last = float(S.min)
		if _combo >= 3 and int(S.lv) >= D.LV_DRINK: mission("combo3")
		if _combo >= 2 and int(S.lv) >= D.LV_DRINK:
			var tip := float(D.ITEMS[it].price) * 0.15 * mini(_combo - 1, 6)
			earn(roundf(tip / 500.0) * 500.0, p.position + Vector2(0, -300), false)
			float_text(p.global_position + Vector2(0, -320), "Combo x%d!" % _combo, D.C_ORANGE)
	# racikan barista & masakan koki yang berjaga di Gerbong Makan lebih mahal
	if it in STATION_CREW.barista and crew_count("barista") > 0: price *= 1.3
	if it in STATION_CREW.koki and crew_count("koki") > 0: price *= 1.25
	if (it in D.MEALS or it == "roti") and has_wagon("restorasi"): price *= 1.2
	if it in D.MEALS and has_wagon("pendingin"): price *= 1.1
	price = roundf(price / 500.0) * 500.0
	earn(price, p.position + Vector2(0, -230))
	p.d.mood = clampf(p.d.mood + 14 - p.d.rt * 0.2, 0, 100)
	# makanan & minuman yang diantar ditaruh di meja penumpang itu (habis setelah beberapa saat)
	if D.ITEMS[it].get("kind", "") in ["minum", "camilan", "makan"]:
		p.d.tbl = it
		p.d.tbl_until = float(S.min) + randf_range(35, 60)
	if it == "koper":
		p.d.bag_up = true
	if it in D.MEALS: mission("meal")
	if it == "obat":
		mission("heal")
		p.d.sick = false
		if has_wagon("penolong"): p.d.mood = clampf(p.d.mood + 10, 0, 100)
	_clear_req(p)
	p.d.cool = randf_range(8, 18)
	S.stats.served += 1
	add_xp(3)
	if randf() < 0.3:
		banner("%s melayani %s" % [who, D.ITEMS[it].name.to_lower()])


func _tick_workers() -> void:
	for n in crew:
		if n.d.role == "masinis" or n.busy or n.dead:
			continue
		var j := _find_job(n)
		if j.is_empty() and n.d.role in D.HOSTS:
			_help = true
			j = _find_job(n)
			_help = false
		if not j.is_empty():
			_start_job(n, j)
		elif not n.is_moving():
			n.d.idle -= get_process_delta_time() * speed
			if n.d.idle <= 0:
				n.d.idle = randf_range(4, 9)
				n.go([Vector2(_idle_x(n), D.FLOOR_Y)])
	# pemain
	if player and not player.busy and _manual_t <= 0 and absf(joy + _key_joy) < 0.15:
		while not player_q.is_empty():
			var j2: Dictionary = player_q.pop_front()
			if _job_valid(j2) and not _claimed_by_other(j2, player):
				_start_job(player, j2)
				return
		# tanpa tombol Auto, karakter utama hanya bergerak sesuai perintahmu
		if not (S.auto_serve or S.auto_clean):
			return
		var j3 := _find_job(player)
		if not j3.is_empty():
			var jt: String = j3.t
			var serve_t: bool = jt in ["req", "restock", "greet", "guide", "call", "prep", "ticket"]
			if (serve_t and S.auto_serve) or (jt in ["trash", "repair"] and S.auto_clean):
				_start_job(player, j3)


func _claimed_by_other(j: Dictionary, n: Npc) -> bool:
	var c = null
	match j.t:
		"greet": c = j.o.d.get("gby")
		"guide": c = j.o.d.get("guby")
		"call": c = j.o.d.get("cby")
		"req":
			c = j.o.d.rby
			if c == null: c = j.o.d.get("pby")
		"trash": c = j.o.claim
		"ticket": c = j.o.d.get("tby")
		"kacau": c = j.o.d.claim
		"repair": c = j.o.claim
	return c != null and c != n and is_instance_valid(c)


func player_do(j: Dictionary) -> void:
	# pramugari tidak mengobati / menangkap sendiri: memanggil kru yang tepat
	if prole() in D.HOSTS and ((j.t == "req" and j.o.d.req == "obat" and not training("medis")) or (j.t == "kacau" and not training("keamanan"))):
		if not j.o.d.get("called", false):
			j = {"t": "call", "o": j.o}
	if not player_can(j):
		var who := _who_can(j)
		toast("Bukan tugas %s%s" % [D.CREW[prole()].name, (" — itu tugas " + who) if who != "" else ""])
		return
	cam_follow = true
	if j.t == "req" and j.o.d.get("pby") != null and is_instance_valid(j.o.d.pby):
		toast("Sedang dibuat %s di %s" % [D.CREW[j.o.d.pby.d.role].name, D.wagon_name(S.wagons[station_wagon(j.o.d.pby.d.role) - 1])])
		return
	if _claimed_by_other(j, player):
		toast("Sudah ditangani kru")
		return
	if j.t == "req" and j.o.d.get("prep", "") == "need":
		j.o.d.prep = ""                # kamu membuatnya sendiri
	for q in player_q:
		if q.t == j.t and is_same(q.get("o"), j.get("o")):
			return
	if player.busy and is_same(player.job.get("o"), j.o):
		return
	if j.t == "req" and j.o.d.req in D.MEALS and not has_food():
		toast("Butuh Gerbong Restorasi")
		return
	if player_q.size() >= 6:
		toast("Antrean tugasmu penuh")
		return
	if j.t == "req" and needs_cart(j.o.d.req, j.o.d.get("prep", "")) and has_in_cart(player, j.o.d.req) and not carrying(player) and trolley_of(player):
		toast("Troli ditinggal — ketuk troli untuk membawanya, atau tahan & geser dari menu troli")
		return
	if j.t == "req" and needs_cart(j.o.d.req, j.o.d.get("prep", "")) and not has_in_cart(player, j.o.d.req):
		if int(loadout().get(j.o.d.req, 0)) == 0:
			toast("%s tidak ada di menu troli — atur di tombol Menu Troli" % D.ITEMS[j.o.d.req].name)
			return
		toast("Ambil %s dulu di Gerbong Restorasi" % D.ITEMS[j.o.d.req].name.to_lower())
		var has_rs := false
		for q in player_q:
			if q.t == "restock": has_rs = true
		if not has_rs:
			player_q.append({"t": "restock"})
	player_q.append(j)
	_claim(j, player)
	if j.t == "kacau":
		j.o.busy = true
		j.o.path.clear()


# ================================================================ gerbong: beli, upgrade, jual
func buy_wagon(type: String, tier := "eko") -> void:
	player_stand_up()
	var wd: Dictionary = D.WAGONS[type]
	if int(S.lv) < int(wd.lv):
		toast("Terbuka di Level %d" % wd.lv)
		return
	if type == "penumpang" and int(S.lv) < int(D.TIERS[tier].lv):
		toast("%s terbuka di Level %d" % [D.TIERS[tier].name, D.TIERS[tier].lv])
		return
	if S.wagons.size() >= max_wagons():
		toast("Slot gerbong penuh (%d/%d). Naik level atau pasang Gerbong Pembangkit." % [S.wagons.size(), max_wagons()])
		return
	if wd.has("max") and count_wagon(type) >= int(wd.max):
		toast("Hanya boleh %d %s" % [wd.max, wd.name])
		return
	var cost: float = wagon_cost(type, tier)
	var dia: int = int(wd.get("dia", 0))
	if int(S.dia) < dia:
		toast("Butuh %d Diamond" % dia)
		return
	if not spend(cost):
		return
	S.dia -= dia
	var w := {"type": type, "lvl": 1}
	if type == "penumpang": w.tier = tier
	S.wagons.append(w)
	arrange_wagons()
	_rebuild_lights()
	var at_i := 1
	for i in S.wagons.size():
		if is_same(S.wagons[i], w): at_i = i + 1
	banner("%s dipasang di urutan ke-%d!" % [D.wagon_name(w), at_i])
	add_xp(20)
	cam_follow = false
	cam.position.x = Train.car_x(at_i) + Train.car_w(at_i) / 2
	_clamp_cam()
	save()


func wagon_cost(type: String, tier := "eko") -> float:
	var c: float = D.WAGONS[type].cost
	if type == "penumpang":
		for t in D.TIER_ORDER:
			c += float(D.TIERS[t].up)
			if t == tier: break
	return c


func next_tier(w: Dictionary) -> String:
	if w.type != "penumpang":
		return ""
	var i := D.TIER_ORDER.find(w.get("tier", "eko"))
	return "" if i >= D.TIER_ORDER.size() - 1 else D.TIER_ORDER[i + 1]


func upgrade_wagon(idx: int) -> void:
	player_stand_up()
	var w: Dictionary = S.wagons[idx]
	var wi := idx + 1
	if w.type == "penumpang":
		var nt := next_tier(w)
		if nt == "":
			return
		var td: Dictionary = D.TIERS[nt]
		if int(S.lv) < int(td.lv):
			toast("%s terbuka di Level %d" % [td.name, td.lv])
			return
		if _occupied(wi) > int(td.seats):
			toast("Tunggu penumpang turun dulu (kursi jadi %d)" % td.seats)
			return
		if not spend(td.up):
			return
		# kelas baru datang dengan perabotnya; hiasan lama masuk gudang
		for it in Decor.of(w).items: decor_store(it[0])
		w.tier = nt
		w.erase("decor")
		Decor.of(w)
		Decor.touch()
		_reseat(wi)
		arrange_wagons()           # Bisnis ke atas pindah ke belakang Gerbong Restorasi
		banner("Gerbong di-upgrade ke %s!" % td.name)
		add_xp(25)
	else:
		var lv := int(w.get("lvl", 1))
		if lv >= 3:
			return
		var cost := float(D.WAGONS[w.type].cost) * 0.8 * lv
		if not spend(cost):
			return
		w.lvl = lv + 1
		banner("%s naik ke Level %d" % [D.WAGONS[w.type].name, w.lvl])
		add_xp(15)
	save()


func _occupied(wi: int) -> int:
	var n := 0
	for k in seat_occ.keys():
		if str(k).begins_with("%d:" % wi): n += 1
	return n


func _reseat(wi: int) -> void:
	var ps := []
	for k in seat_occ.keys():
		if str(k).begins_with("%d:" % wi):
			ps.append(seat_occ[k])
			seat_occ.erase(k)
	var si := 0
	for p in ps:
		seat_occ["%d:%d" % [wi, si]] = p
		p.d.si = si
		si += 1
		if p.d.state == "seated":
			_sit(p)


func sell_wagon(idx: int) -> void:
	player_stand_up()
	var wi := idx + 1
	if _occupied(wi) > 0:
		toast("Masih ada penumpang di gerbong ini")
		return
	if S.wagons.size() <= 1:
		toast("Kereta butuh minimal 1 gerbong")
		return
	var w: Dictionary = S.wagons[idx]
	if w.type in ["makan", "restorasi"]:
		var n_sup := 0
		for w2 in S.wagons:
			if w2.type in ["makan", "restorasi"]: n_sup += 1
		if n_sup <= 1:
			toast("Gerbong Restorasi wajib ada: tempat mengisi keranjang makanan & minuman")
			return
	if Decor.key_w(w) != "":
		for it in Decor.of(w).items: decor_store(it[0])       # hiasannya tidak ikut terjual
	var refund := wagon_cost(w.type, w.get("tier", "eko")) * 0.4
	var shift := Train.car_w(wi) + D.GAP
	S.wagons.remove_at(idx)
	S.money += refund
	call_deferred("trim_hosts")
	# geser semua yang ada di gerbong setelahnya
	for t in trash.duplicate():
		if t.wi == wi:
			t.node.queue_free()
			trash.erase(t)
		elif t.wi > wi:
			t.wi -= 1
			t.x -= shift
			t.node.position.x -= shift
	for dd in dmg.duplicate():
		if dd.wi == wi: dmg.erase(dd)
		elif dd.wi > wi:
			dd.wi -= 1
			dd.x -= shift
	var occ := {}
	for k in seat_occ.keys():
		var parts: PackedStringArray = str(k).split(":")
		var a := int(parts[0])
		occ["%d:%s" % [a - 1 if a > wi else a, parts[1]]] = seat_occ[k]
	seat_occ = occ
	var lo2 := {}
	for k in S.get("lights_off", {}):
		if int(k) != wi: lo2[str(int(k) - (1 if int(k) > wi else 0))] = S.lights_off[k]
	S.lights_off = lo2
	for n in passengers + kacau + crew + [player]:
		if not is_instance_valid(n): continue
		if n.d.get("wi", -1) > wi:
			n.d.wi -= 1
		if n.position.x > Train.car_x(wi):
			if n.d.get("role", "") == "masinis": continue
			n.position.x = maxf(n.position.x - shift, Train.car_x(1) + 60)
			n.path.clear()
			if n.busy: _release(n)
			if n.kind == "pass" and n.d.state == "seated": _sit(n)
		if n.kind == "kacau" and n.d.wi == wi:
			n.d.wi = clampi(wi - 1, 1, S.wagons.size())
	_rebuild_lights()
	banner("%s dijual (+%s)" % [D.wagon_name(w), D.rp(refund)])
	save()


# ================================================================ dekorasi gerbong (tampilan: decor_ui.gd, daftar item: decor.gd)
## Jumlah item di gudang
func decor_stock(id: String) -> int:
	return int(S.get("decor_inv", {}).get(id, 0))


func decor_store(id: String) -> void:
	if not S.has("decor_inv"): S.decor_inv = {}
	S.decor_inv[id] = decor_stock(id) + 1


## Ambil satu item: dari gudang kalau ada, kalau tidak beli
func decor_take(id: String) -> bool:
	if decor_stock(id) > 0:
		S.decor_inv[id] = decor_stock(id) - 1
		return true
	var c := float(Decor.ITEMS[id].price)
	if float(S.money) < c: return false
	S.money -= c
	return true


## Gaya kursi / meja yang sudah dimiliki boleh dipakai di semua gerbong
func decor_owned(cat: String, id: String) -> bool:
	if ("%s:%s" % [cat, id]) in S.get("decor_own", []): return true
	for w in S.wagons:
		if Decor.has_seats(Decor.key_w(w)):
			var df := Decor.defaults(w)
			if df["seat" if cat == "kursi" else "table"] == id: return true
	return false


func decor_buy_style(cat: String, id: String) -> bool:
	if decor_owned(cat, id): return true
	var c := float((Decor.SEATS if cat == "kursi" else Decor.TABLES)[id].price)
	if float(S.money) < c: return false
	S.money -= c
	if not S.has("decor_own"): S.decor_own = []
	S.decor_own.append("%s:%s" % [cat, id])
	return true


## Kembali ke susunan bawaan. Item bawaan yang sudah dipindah ke gerbong lain tidak digandakan.
func decor_reset(w: Dictionary) -> void:
	for it in Decor.of(w).items: decor_store(it[0])
	var df := Decor.defaults(w)
	var keep := []
	for it in df.items:
		if decor_stock(it[0]) > 0:
			S.decor_inv[it[0]] = decor_stock(it[0]) - 1
			keep.append(it)
	df.items = keep
	w.decor = df
	for it in df.items: Decor.snap(Decor.key_w(w), df, it)
	Decor.touch()


# ================================================================ lampu malam
func _rebuild_lights() -> void:
	Decor.touch()           # susunan gerbong berubah
	for l in lights:
		l.queue_free()
	lights.clear()
	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 0.9, 0.7, 1))
	gr.set_color(1, Color(1, 0.9, 0.7, 0))
	tex.gradient = gr
	for i in S.wagons.size() + 1:
		var n := 1 if i == 0 else 3
		for k in n:
			var l := PointLight2D.new()
			l.texture = tex
			l.texture_scale = 3.2
			l.energy = 0
			l.position = Vector2(Train.car_x(i) + Train.car_w(i) * (k + 1) / float(n + 1), 400)
			if i == 0: l.position = Vector2(300, 480)
			root.add_child(l)
			lights.append(l)


# ================================================================ main bebas: duduk, lari, loncat, pukul, interaksi
const PropNode := preload("res://scripts/prop.gd")
const FxNode := preload("res://scripts/world_fx.gd")
const DecorLayer := preload("res://scripts/decor_layer.gd")
var props: Array = []
var held_prop: Node2D = null
var running := false
var _key_run := false
var p_seat := ""                 # "wi:si" kursi yang sedang diduduki pemain
var _plant_cd := {}
var _cat_cd := 0.0
var fx_node: Node2D
const PUNCH_PASS := ["Aduh! Kenapa dipukul?!", "Hei, sakit tahu!", "Saya laporkan ke petugas!", "Ini pelayanan macam apa?!"]
const PUNCH_CREW := ["Hei! Kita satu tim!", "Aduh, kenapa sih?", "Jangan bercanda dong!"]
const PUNCH_KACAU := ["Aduh! Ampun!", "Iya, iya, saya pergi!", "Jangan pukul!"]


func door_closed(i: int) -> bool:
	return S.get("doors", {}).get(str(i), false)


func light_off(i: int) -> bool:
	return S.get("lights_off", {}).get(str(i), false)


func _setup_play() -> void:
	fx_node = Node2D.new()
	fx_node.set_script(FxNode)
	fx_node.g = self
	fx_node.z_index = 4
	root.add_child(fx_node)
	# benda bebas (bantal, koran, kardus…) dihapus: yang bisa diangkat hanya tas bagasi penumpang


func _spawn_prop(kind: String, x: float) -> Node2D:
	var pr := PropNode.new()
	pr.g = self
	pr.kind = kind
	pr.position = Vector2(x, D.FLOOR_Y)
	pr.floor_y = D.FLOOR_Y
	pr.z_index = 3
	root.add_child(pr)
	props.append(pr)
	return pr


## Benda / tempat yang bisa diajak berinteraksi di dekat karakter utama.
func near_interact() -> Dictionary:
	if player == null or not is_instance_valid(player) or player.busy:
		return {}
	var x := player.position.x
	if p_seat != "":
		return {"t": "stand", "label": "Berdiri"}
	if held_prop:
		return {"t": "drop", "label": "Taruh " + PropNode.NAMES.get(held_prop.kind, "barang")}
	var best := {}
	var bd := 110.0
	var cp := Train.cat_pos()
	if cp != Vector2.INF and absf(cp.x - x) < bd:
		bd = absf(cp.x - x)
		best = {"t": "cat", "label": "Elus kucing", "x": cp.x, "y": cp.y - 90}
	for pr in props:
		if is_instance_valid(pr) and pr.holder == null and not pr.flying and absf(pr.position.x - x) < bd:
			bd = absf(pr.position.x - x)
			best = {"t": "pick", "o": pr, "label": "Angkat " + PropNode.NAMES.get(pr.kind, "barang"), "x": pr.position.x, "y": pr.position.y - 80}
	for i in range(0, S.wagons.size() + 1 if int(S.lv) >= D.LV_TRASH else 0):
		for px in Train.plants(i):
			if absf(px - x) < bd:
				bd = absf(px - x)
				best = {"t": "plant", "label": "Siram", "x": px, "y": D.FLOOR_Y - 120, "k": "%d:%d" % [i, int(px)]}
	for i in range(0, S.wagons.size()):
		var a := Train.car_x(i) + Train.car_w(i)
		var b := Train.car_x(i + 1)
		var gx := (a + b) / 2.0
		if absf(gx - x) < bd + 30:
			bd = absf(gx - x)
			best = {"t": "door", "i": i, "label": ("Buka pintu" if door_closed(i) else "Tutup pintu"), "x": gx, "y": D.CAR_TOP + 160}
	for i in range(1, S.wagons.size() + 1):
		var sx := Train.car_x(i) + 110.0
		if absf(sx - x) < bd and not lamp_broken(i):
			bd = absf(sx - x)
			best = {"t": "light", "i": i, "label": ("Nyalakan lampu" if light_off(i) else "Matikan lampu"), "x": sx, "y": D.CAR_TOP + 230}
	var wi := wagon_at_x(x)
	if wi >= 1:
		var w: Dictionary = S.wagons[wi - 1]
		var ss := Train.seats(wi, w)
		for si in ss.size():
			if seat_occ.has("%d:%d" % [wi, si]): continue
			var d2 := absf(float(ss[si].fx) - x)
			if d2 < bd:
				bd = d2
				best = {"t": "sit", "wi": wi, "si": si, "label": ("Rebahan" if ss[si].lie else "Duduk"), "x": ss[si].pos.x, "y": ss[si].pos.y - 200}
	return best


func do_interact(it: Dictionary) -> void:
	match it.t:
		"stand": player_stand_up()
		"drop":
			held_prop.holder = null
			held_prop.position = Vector2(player.position.x + player.facing * 40, D.FLOOR_Y)
			held_prop = null
		"pick":
			held_prop = it.o
			held_prop.holder = player
			if trolley_of(player) and carrying(player): leave_trolley()
		"cat":
			player.set_pose("work")
			player.work(1.2, func(): pass)
			cp_hearts(Train.cat_pos() + Vector2(0, -90))
			if _cat_cd <= 0:
				add_xp(1)
				_cat_cd = 60.0
		"plant":
			player.work_art = "siram"
			player.work(1.4, func(): pass)
			float_text(Vector2(it.x, it.y) + root.position, "Segar!", D.C_GREEN)
			if float(_plant_cd.get(it.k, -1e9)) < float(S.min) - 240:
				_plant_cd[it.k] = float(S.min)
				add_xp(1)
		"door":
			var dd: Dictionary = S.get("doors", {})
			dd[str(it.i)] = not door_closed(it.i)
			S.doors = dd
		"light":
			var lo: Dictionary = S.get("lights_off", {})
			lo[str(it.i)] = not light_off(it.i)
			S.lights_off = lo
			toast("Lampu %s %s" % [D.wagon_name(S.wagons[it.i - 1]), "dimatikan" if lo[str(it.i)] else "dinyalakan"])
		"sit": _player_sit(int(it.wi), int(it.si))


func cp_hearts(at: Vector2) -> void:
	float_text(at + root.position, "Meong~", D.C_PINK)


func _player_sit(wi: int, si: int) -> void:
	var w: Dictionary = S.wagons[wi - 1]
	var s: Dictionary = Train.seats(wi, w)[si]
	if trolley_of(player) and carrying(player): leave_trolley()
	p_seat = "%d:%d" % [wi, si]
	seat_occ[p_seat] = player
	player.path.clear()
	player.position = s.pos
	if s.lie:
		player.facing = 1
		player.set_pose("lie")
	else:
		player.facing = s.dir
		player.set_pose("sit")
	player.z_index = 1


func player_stand_up() -> void:
	if p_seat == "":
		return
	seat_occ.erase(p_seat)
	p_seat = ""
	player.position = Vector2(player.position.x, D.FLOOR_Y)
	player.z_index = 4
	player.set_pose("stand")


func player_jump() -> void:
	if player == null: return
	if p_seat != "":
		player_stand_up()
	player.jump()


## Pukul (atau lempar benda yang sedang diangkat)
func player_punch() -> void:
	if player == null or player.busy: return
	if p_seat != "": player_stand_up()
	if held_prop:
		var pr := held_prop
		held_prop = null
		pr.holder = null
		pr.flying = true
		pr.thrower = player
		pr.vel = Vector2(player.facing * 760.0, -560.0)
		return
	player.path.clear()
	player.set_pose("stand")
	player.punch()
	var t := _punch_target(player, 130.0)
	if t:
		get_tree().create_timer(0.12).timeout.connect(func(): if is_instance_valid(t): hit_npc(t, 1.0))


func player_kick() -> void:
	if player == null or player.busy: return
	if p_seat != "": player_stand_up()
	player.path.clear()
	player.set_pose("stand")
	player.kick()
	var t := _punch_target(player, 170.0)
	if t:
		var f := player.facing
		get_tree().create_timer(0.16).timeout.connect(func():
			if not is_instance_valid(t): return
			hit_npc(t, 1.0)
			# tendangan mendorong lawan yang sedang berdiri
			if t.pose in ["stand", "walk"] and not t.d.get("state", "") in ["seated", "sit"]:
				var tw := t.create_tween()
				tw.tween_property(t, "position:x", t.position.x + f * 70.0, 0.18).set_ease(Tween.EASE_OUT))


func someone_near(by: Npc, reach: float) -> bool:
	if by == null or not is_instance_valid(by): return false
	for n in passengers + crew + kacau:
		if is_instance_valid(n) and n != by and not n.dead and n.get_parent() == root and absf(n.position.x - by.position.x) < reach and absf(n.position.y - by.position.y) < 200:
			return true
	return false


func _punch_target(by: Npc, reach: float) -> Npc:
	var best: Npc = null
	var bd := reach
	var all: Array = passengers + crew + kacau
	for n in all:
		if not is_instance_valid(n) or n == by or n.dead or n.get_parent() != root: continue
		var dx: float = (n.position.x - by.position.x) * by.facing
		if dx < -20 or dx > bd: continue
		if absf(n.position.y - by.position.y) > 160: continue
		bd = dx
		best = n
	return best


func hit_npc(n: Npc, pw: float) -> void:
	n.hurt()
	float_text(n.global_position + Vector2(0, -230), "POW!", D.C_ORANGE)
	if kacau.has(n):
		n.d.hp = int(n.d.get("hp", 2)) - (2 if pw >= 1.0 else 1)
		if int(n.d.hp) <= 0:
			var kd: Dictionary = D.KACAU[n.d.id]
			n.say(PUNCH_KACAU.pick_random(), 2.0)
			if float(kd.fine) > 0:
				earn(float(kd.fine) * 0.5, n.position + Vector2(0, -240))
			S.stats.caught += 1
			add_xp(6)
			banner("%s diusir dengan paksa!" % kd.name)
			mission("catch")
			_kacau_leave(n, true)
		else:
			n.say("Aduh!", 1.2)
		return
	if passengers.has(n):
		n.d.mood = clampf(float(n.d.mood) - 25.0 * pw, 0, 100)
		n.set_face("angry")
		n.say(PUNCH_PASS.pick_random(), 2.4)
		S.rating = clampf(float(S.rating) - 0.06 * pw, 1.0, 5.0)
		_report_violence(n)
	elif crew.has(n):
		n.say(PUNCH_CREW.pick_random(), 2.2)
		_report_violence(n)


## Kekerasan ke penumpang / kru: ditegur petugas keamanan & didenda.
func _report_violence(victim: Npc) -> void:
	S.bad = int(S.get("bad", 0)) + 1
	if int(S.bad) < 2:
		return
	S.bad = 0
	var guard: Npc = null
	for c in crew:
		if c.d.role == "keamanan" and not c.busy: guard = c
	if guard:
		_release(guard)
		guard.busy = true
		guard.go([Vector2(player.position.x - player.facing * 70, D.FLOOR_Y)], func():
			guard.say("Jangan memukul! Denda Rp 20.000.", 2.6)
			spend(20000)
			guard.busy = false)
		banner("Petugas Keamanan datang menegurmu!")
	else:
		banner("Penumpang mengeluh ke kantor pusat — rating turun! Rekrut Petugas Keamanan.")
		S.rating = clampf(float(S.rating) - 0.1, 1.0, 5.0)


func prop_hit_check(pr: Node2D) -> void:
	if pr.thrower == null:
		return
	for n in passengers + crew + kacau:
		if not is_instance_valid(n) or n == pr.thrower or n.dead or n.get_parent() != root: continue
		if (n.position + Vector2(0, -130)).distance_to(pr.position) < 70:
			pr.thrower = null
			pr.vel.x *= -0.25
			hit_npc(n, 0.6)
			return


func prop_landed(_pr: Node2D) -> void:
	pass


func _tick_play(dt: float) -> void:
	if _cat_cd > 0: _cat_cd -= dt
	running = _key_run or (ui != null and ui.run_held)
	# kru & penumpang yang lewat membuka pintu sambungan sendiri
	var dd: Dictionary = S.get("doors", {})
	for k in dd.keys():
		if not dd[k]: continue
		var gi := int(k)
		var gx := (Train.car_x(gi) + Train.car_w(gi) + Train.car_x(gi + 1)) / 2.0
		for n in passengers + crew + kacau:
			if is_instance_valid(n) and n.is_moving() and n.get_parent() == root and absf(n.position.x - gx) < 60:
				dd[k] = false
				break
	if player and is_instance_valid(player):
		player.anim_k = 0.55 if running else 1.0


# ================================================================ ala Diner Dash: combo, target perjalanan
var _combo := 0
var _combo_last := -1e9


func trip_target() -> float:
	return 60000.0 + 25000.0 * float(S.lv)            # dipakai mulai Level 3 (sebelumnya belum ada pesanan)


func _trip_result() -> void:
	if int(S.lv) < D.LV_FOOD:
		S.leg_earn = 0.0
		return
	var got := float(S.get("leg_earn", 0.0))
	var t := trip_target()
	var stars := 3 if got >= t * 1.5 else (2 if got >= t else (1 if got >= t * 0.5 else 0))
	if stars >= 2: mission("star2")
	if stars > 0:
		var bonus := 10000.0 * stars
		S.money += bonus
		ui_trip(stars, got, t, bonus)
	else:
		ui_trip(0, got, t, 0)
	S.leg_earn = 0.0


func ui_trip(stars: int, got: float, t: float, bonus: float) -> void:
	var st := "Bintang %d/3" % stars
	if ui and not _args.has("nointro"):
		ui.popup("Perjalanan Selesai", "Pendapatan %s dari target %s\n%s%s" % [D.rp(got), D.rp(t), st, ("  ·  Bonus " + D.rp(bonus)) if bonus > 0 else "  ·  Coba lagi di perjalanan berikutnya!"])



# ================================================================ teks & pesan
func float_text(at: Vector2, txt: String, col: Color) -> void:
	var lb := Label.new()
	lb.text = txt
	lb.add_theme_font_override("font", font_b)
	lb.add_theme_font_size_override("font_size", 34)
	lb.add_theme_color_override("font_color", Color.WHITE)
	lb.add_theme_color_override("font_outline_color", col.darkened(0.45))
	lb.add_theme_constant_override("outline_size", 12)
	lb.position = at - Vector2(80, 0)
	world_fx.add_child(lb)
	var tw := create_tween()
	tw.tween_property(lb, "position:y", at.y - 90, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lb, "modulate:a", 0.0, 1.3).set_delay(0.5)
	tw.tween_callback(lb.queue_free)


func banner(t: String) -> void:
	_last_banner = t
	if ui: ui.set_banner(t)


func toast(t: String) -> void:
	if ui: ui.toast(t)


# ================================================================ input
func _unhandled_input(ev: InputEvent) -> void:
	if _args.has("dbgin") and ev is InputEventMouseButton: print("IN ", ev.position)
	if ev is InputEventScreenTouch:
		if ev.pressed: _touches[ev.index] = ev.position
		else: _touches.erase(ev.index)
		if _touches.size() == 2:
			var ps: Array = _touches.values()
			_pinch_d = (ps[0] as Vector2).distance_to(ps[1])
			_cancel_drag()
		return
	if ev is InputEventScreenDrag:
		_touches[ev.index] = ev.position
		if _touches.size() >= 2:
			var ps2: Array = _touches.values()
			var dd: float = (ps2[0] as Vector2).distance_to(ps2[1])
			if _pinch_d > 0:
				_zoom_at((ps2[0] + ps2[1]) / 2.0, dd / _pinch_d)
				_zoom_manual_t = 6.0
			_pinch_d = dd
			_moved = true
		return
	if ev is InputEventMouse:
		_last_mouse = (ev as InputEventMouse).position
		_mouse_w = get_canvas_transform().affine_inverse() * _last_mouse
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at(mb.position, 1.1)
			_zoom_manual_t = 6.0
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at(mb.position, 1.0 / 1.1)
			_zoom_manual_t = 6.0
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pan_vel = 0.0
				_press = true
				_moved = false
				_press_pos = mb.position
				_press_t = Time.get_ticks_msec()
				_bag_p = _pick_bag(_mouse_w)
				_hold_p = null if _bag_p else _pick_holdable(_mouse_w)
			else:
				_press = false
				if Time.get_ticks_msec() - _pan_t > 90:
					_pan_vel = 0.0      # jari berhenti dulu sebelum diangkat: tanpa lemparan
				var hp := _hold_p
				_hold_p = null
				if _bag_p:
					if _moved: _bag_drop()
					else:
						_bag_p.d.erase("bag_drag")
						_bag_p = null
						toast("Tahan & geser koper ke rak bagasi")
				elif _drag_p:
					_drop()
				elif not _moved and _touches.size() < 2:
					if hp and hp.d.get("state", "") == "plat":
						_quick_board(hp)
					else:
						_tap(_mouse_w)
	if ev is InputEventMouseMotion and _press and _touches.size() < 2:
		var mm := ev as InputEventMouseMotion
		if mm.position.distance_to(_press_pos) > 14:
			_moved = true
			# penumpang di peron langsung terangkat saat digeser; yang duduk harus ditahan dulu
			if _hold_p and _drag_p == null:
				if _hold_p.d.get("state", "") == "plat":
					_lift(_hold_p)
				_hold_p = null
		if _bag_p:
			_bag_p.d.bag_drag = _mouse_w - _bag_p.global_position
			var wi_b := int(_bag_p.d.wi)
			tf.hl = {wi_b: true}
		elif _drag_p:
			_drag_move()
		elif _moved:
			var dx := -mm.relative.x / cam.zoom.x
			cam_follow = false
			cam.position.x += dx
			_clamp_cam()
			var now := Time.get_ticks_msec()
			var gap := maxf((now - _pan_t) / 1000.0, 0.008)
			var inst := clampf(dx / gap, -7000.0 / cam.zoom.x, 7000.0 / cam.zoom.x)
			_pan_vel = lerpf(_pan_vel, inst, 0.45) if now - _pan_t < 120 else inst
			_pan_t = now
			_pan_idle = 0.0
	if ev is InputEventKey and not ev.pressed and (ev as InputEventKey).keycode in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
		_key_joy = 0.0
	if ev is InputEventKey and not ev.pressed and (ev as InputEventKey).keycode == KEY_SHIFT:
		_key_run = false
	if ev is InputEventKey and ev.pressed:
		match (ev as InputEventKey).keycode:
			KEY_LEFT, KEY_A:
				_key_joy = -1.0
			KEY_RIGHT, KEY_D:
				_key_joy = 1.0
			KEY_E, KEY_ENTER, KEY_F:
				player_action()
			KEY_W, KEY_UP:
				player_jump()
			KEY_Q, KEY_J:
				player_punch()
			KEY_K, KEY_R:
				player_kick()
			KEY_SHIFT:
				_key_run = true
			KEY_EQUAL, KEY_KP_ADD: _zoom_at(get_viewport_rect().size / 2, 1.15)
			KEY_MINUS, KEY_KP_SUBTRACT: _zoom_at(get_viewport_rect().size / 2, 1 / 1.15)
			KEY_1: set_speed(1.0)
			KEY_2: set_speed(2.0)
			KEY_3: set_speed(3.0)
			KEY_SPACE:
				paused = not paused
				toast("Jeda" if paused else "Lanjut")


func set_speed(v: float) -> void:
	speed = v
	if ui: ui.refresh_speed()


func _pick_holdable(wp: Vector2) -> Npc:
	for p in waiting:
		if p.hit(wp) and not p.is_moving():
			return p
	for p in passengers:
		if p.d.get("state", "") == "seated" and not p.is_moving() and p.hit(wp) and not p.hit_bubble(wp):
			return p
	return null


## Angkat penumpang: membesar sedikit, berbayang, mengikuti jari.
func _lift(p: Npc) -> void:
	_drag_p = p
	_drag_home = p.position
	_drag_seat = p.d.get("state", "") == "seated"
	p.held = true
	p.z_index = 40
	p.path.clear()
	p.set_pose("stand")
	_moved = true
	if OS.has_feature("mobile") or OS.has_feature("web"):
		Input.vibrate_handheld(25)
	_drag_move()


func _drag_move() -> void:
	var p := _drag_p
	if p == null or not is_instance_valid(p):
		_drag_p = null
		return
	var wp := _mouse_w
	var parent_off: Vector2 = (p.get_parent() as Node2D).global_position if p.get_parent() is Node2D else Vector2.ZERO
	p.position = wp + Vector2(0, 70) - parent_off
	var wi := wagon_at_x(wp.x)
	tf.hl = {}
	if wi >= 1:
		tf.hl[wi] = (_can_move(p, wi) if _drag_seat else can_board(p, wi)) == ""


func _cancel_drag() -> void:
	if _drag_p:
		var p := _drag_p
		_drag_p = null
		tf.hl = {}
		_put_back(p)


func _put_back(p: Npc) -> void:
	p.held = false
	p.position = _drag_home
	if _drag_seat:
		_sit(p)
	else:
		p.z_index = 8
		p.set_pose("stand")


func _quick_board(p: Npc) -> void:
	var wi := best_wagon(p)
	if wi > 0:
		board(p, wi)
	else:
		toast("Tidak ada kursi yang cocok untuk %s (%s)" % [p.nm, p.tag])


func _drop() -> void:
	var p := _drag_p
	_drag_p = null
	tf.hl = {}
	if not is_instance_valid(p):
		return
	p.held = false
	var wi2 := wagon_at_x(_mouse_w.x)
	if _drag_seat:
		var why2 := _can_move(p, wi2)
		if why2 == "":
			_move_seat(p, wi2)
		else:
			if wi2 != int(p.d.wi): toast(why2)
			_put_back(p)
		return
	p.z_index = 8
	var why := can_board(p, wi2)
	p.position = Vector2(p.position.x, D.PLATFORM_Y)
	if why == "":
		board(p, wi2)
	else:
		toast(why)
		p.set_pose("stand")
		p.go([_drag_home])


## Penumpang yang sudah duduk bisa dipindah ke gerbong lain (tidak bayar lagi).
func _can_move(p: Npc, wi: int) -> String:
	if wi == int(p.d.wi):
		return "Tetap di gerbong yang sama"
	return can_board(p, wi)


func _move_seat(p: Npc, wi: int) -> void:
	var w: Dictionary = S.wagons[wi - 1]
	var ss := Train.seats(wi, w)
	var x := _mouse_w.x
	var si := -1
	var near := 1e9
	for k in ss.size():
		if not seat_occ.has("%d:%d" % [wi, k]):
			var dd := absf(ss[k].fx - x)
			if dd < near:
				near = dd
				si = k
	if si < 0:
		_put_back(p)
		return
	var old_c: float = D.tier_info(S.wagons[int(p.d.wi) - 1]).comfort
	seat_occ.erase("%d:%d" % [p.d.wi, p.d.si])
	seat_occ["%d:%d" % [wi, si]] = p
	p.d.wi = wi
	p.d.si = si
	var nc: float = D.tier_info(w).comfort
	p.d.mood = clampf(float(p.d.mood) + clampf(nc - old_c, -15, 15) + (10.0 if p.d.want == w.type else 0.0), 0, 100)
	p.d.state = "board"
	p.z_index = 3
	p.position = Vector2(clampf(x, Train.car_x(wi) + 40, Train.car_x(wi) + Train.car_w(wi) - 40) - root.position.x, D.FLOOR_Y)
	p.set_pose("stand")
	p.go([Vector2(ss[si].fx, D.FLOOR_Y)], func(): _sit(p))
	float_text(p.global_position + Vector2(0, -220), "Pindah ke " + D.wagon_name(w), D.C_GREEN)


func _tap(wp: Vector2) -> void:
	var lp := wp - root.position
	var mt := trolley_of(player) if player else null
	if mt and mt.hit(wp) and ui:
		ui.open_tray()
		return
	for p0 in passengers:
		if p0.d.state == "lost" and (p0.hit(wp) or p0.hit_bubble(wp)):
			player_do({"t": "guide", "o": p0})
			return
		if p0.d.get("greet", false) and prole() in D.HOSTS and p0.hit(wp) and p0.d.req == "":
			player_do({"t": "greet", "o": p0})
			return
	for p in passengers:
		if p.d.req != "" and p.hit_bubble(lp + root.position):
			player_do({"t": "req", "o": p})
			return
	for k in kacau:
		if (k.hit(wp) or k.hit_bubble(wp)) and not k.d.caught:
			player_do({"t": "kacau", "o": k})
			return
	for t in trash:
		if Vector2(t.x, D.FLOOR_Y + 4).distance_to(lp) < 50:
			player_do({"t": "trash", "o": t})
			return
	for dd in dmg:
		if absf(dd.x - lp.x) < 80 and lp.y > 400 and lp.y < 640:
			player_do({"t": "repair", "o": dd})
			return
	for p2 in passengers:
		if p2.d.req != "" and p2.hit(wp):
			player_do({"t": "req", "o": p2})
			return
	for p3 in passengers:
		if p3.d.state == "seated" and p3.d.req == "" and p3.hit(wp):
			if float(p3.d.get("chat_cd", 0.0)) > 0:
				p3.say("Hehe, makasih sudah mampir lagi.", 1.8)
				return
			player_do({"t": "chat", "o": p3})
			return
	if lp.y > D.CAR_TOP and lp.y < D.CAR_BOT + 60:
		var wi := wagon_at_x(lp.x)
		if wi >= 1 and ui:
			ui.open_wagon(wi - 1)
		elif wi == 0 and ui:
			ui.open_sheet("crew")


func _zoom_at(screen_p: Vector2, f: float) -> void:
	var before := get_canvas_transform().affine_inverse() * screen_p
	var z := clampf(cam.zoom.x * f, 0.5, ZOOM_RUN)
	cam.zoom = Vector2(z, z)
	_view()
	var after := get_canvas_transform().affine_inverse() * screen_p
	cam.position.x += before.x - after.x
	_clamp_cam()


func _cam_y() -> float:
	var z := cam.zoom.x
	var near_plat := absf(plat_off) < 4000.0
	var y0 := (660.0 + (1.0 - z) * 30.0) if near_plat else (640.0 - (1.0 - z) * 40.0)
	# makin dekat, makin dipusatkan ke ruang dalam gerbong (HUD atas & tombol bawah ikut diperhitungkan)
	var t := clampf((z - 1.0) / (ZOOM_RUN - 1.0), 0.0, 1.0)
	return lerpf(y0, (D.CAR_TOP + D.CAR_BOT) / 2.0 + 30.0, t)


func _clamp_cam() -> void:
	var vs := get_viewport_rect().size
	var z := cam.zoom.x
	var half := vs.x / 2.0 / z
	var l := -140.0
	var r := Train.train_len(S.wagons.size()) + 140.0
	if r - l < half * 2:
		cam.position.x = (l + r) / 2.0
	else:
		cam.position.x = clampf(cam.position.x, l + half, r - half)
	# tinggi: pastikan kereta + peron terlihat, HUD di atas & bawah tidak menutupi
	cam.position.y = _cam_y()
	cam.offset = Vector2.ZERO


# ================================================================ alat uji (argumen setelah --)
func _demo() -> void:
	S.money = 5000000
	S.lv = 9
	S.dia = 200
	for t in [["penumpang", "bisnis"], ["makan", ""], ["sleeper", ""], ["bagasi", ""], ["petikemas", ""]]:
		var w := {"type": t[0], "lvl": 1}
		if t[0] == "penumpang": w.tier = t[1]
		S.wagons.append(w)
	S.wagons[0].tier = "luxury"
	for r in ["pramugari", "kebersihan", "keamanan", "barista", "koki", "kondektur", "teknisi"]:
		var c := {"role": r, "name": "Demo", "look": Spr.random_look(r)}
		S.crew.append(c)
		_spawn_crew(c)
	_rebuild_lights()
	# isi kursi
	for i in S.wagons.size():
		var wi: int = i + 1
		var w: Dictionary = S.wagons[i]
		var ss := Train.seats(wi, w)
		var k := Train.kind_of(w)
		if k != "seat" and k != "special": continue
		for si in ss.size():
			if randf() < 0.25: continue
			var p := Npc.new()
			root.add_child(p)
			var L := Spr.random_look()
			p.setup(self, "pass", L, "Demo")
			p.d = {"budget": 4, "want": "", "legs": 2, "mood": 70.0, "lug": false, "wi": wi, "si": si, "req": "", "rt": 0.0, "rby": null, "cool": 1.0, "state": "seated", "sick": false, "fare": 10000}
			seat_occ["%d:%d" % [wi, si]] = p
			passengers.append(p)
			_sit(p)
			if randf() < 0.4:
				_new_req(p, w)
	if _args.has("dbgart"):
		var cc := {}
		for p in passengers: cc["%d %s" % [p.d.wi, p.art]] = cc.get("%d %s" % [p.d.wi, p.art], 0) + 1
		print("ART ", cc)
	for i in 4:
		spawn_trash(Train.car_x(1) + 200 + i * 700, 1 + i % 3, i == 2)
	_spawn_kacau("pengamen")
	_spawn_kacau("pencopet")
	_add_damage(2, Train.car_x(2) + 400, false)
	for _i in 5:
		_spawn_waiting()


func _shot_after(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
	if _args.has("dragtest"):
		print("waiting ", waiting.size(), " money ", S.money)
		var tgt := _to_root(world_to_screen(Vector2(Train.car_x(1) + 500, 600)))
		for p in waiting.duplicate():
			var sp := _to_root(world_to_screen(p.position + Vector2(0, -60)))
			print("p at ", p.position, " screen ", sp, " game ", world_to_screen(p.position + Vector2(0, -60)), " moving ", p.is_moving())
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = true
			e.position = sp
			e.global_position = sp
			Input.parse_input_event(e)
			await get_tree().process_frame
			for i in 6:
				var m := InputEventMouseMotion.new()
				m.position = sp.lerp(tgt, (i + 1) / 6.0)
				m.global_position = m.position
				m.relative = (tgt - sp) / 6.0
				m.button_mask = MOUSE_BUTTON_MASK_LEFT
				Input.parse_input_event(m)
				await get_tree().process_frame
			var r := InputEventMouseButton.new()
			r.button_index = MOUSE_BUTTON_LEFT
			r.pressed = false
			r.position = tgt
			r.global_position = tgt
			Input.parse_input_event(r)
			await get_tree().process_frame
		print("after money ", S.money, " pass ", passengers.size())
		await get_tree().create_timer(3).timeout
	if _args.has("movetest"):
		await get_tree().create_timer(2).timeout
		auto_zoom = false
		cam.zoom = Vector2(0.6, 0.6)
		cam.position.x = 1800
		_clamp_cam()
		await get_tree().create_timer(0.3).timeout
		for p in passengers:
			if p.d.state != "seated": continue
			var sp := world_to_screen(p.global_position + Vector2(0, -50))
			if sp.x < 100 or sp.x > 1800: continue
			print("move from wagon ", p.d.wi, " ", p.nm)
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = true
			e.position = sp
			e.global_position = sp
			Input.parse_input_event(e)
			await get_tree().create_timer(0.5).timeout
			print("held ", p.held, " sp ", sp, " mw ", _mouse_w, " cam ", cam.position, cam.zoom)
			var tgt := sp + Vector2(1150 if sp.x < 900 else -1150, 0)
			for i in 8:
				var m := InputEventMouseMotion.new()
				m.position = sp.lerp(tgt, (i + 1) / 8.0)
				m.global_position = m.position
				m.relative = (tgt - sp) / 8.0
				m.button_mask = MOUSE_BUTTON_MASK_LEFT
				Input.parse_input_event(m)
				await get_tree().process_frame
			var r := InputEventMouseButton.new()
			r.button_index = MOUSE_BUTTON_LEFT
			r.pressed = false
			r.position = tgt
			r.global_position = tgt
			Input.parse_input_event(r)
			await get_tree().process_frame
			print("now wagon ", p.d.wi, " state ", p.d.state, " tgtw ", wagon_at_x(_mouse_w.x), " why ", _can_move(p, wagon_at_x(_mouse_w.x)), " mw ", _mouse_w, " tgt ", tgt)
			break
	if _args.has("camx"):
		cam.position.x = float(_args.camx)
		cam_follow = false
	if _args.has("zoom"):
		var z := float(_args.zoom)
		cam.zoom = Vector2(z, z)
	_clamp_cam()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var nf := int(_args.get("frames", "1"))
	for fi in nf:
		var img := get_viewport().get_texture().get_image()
		if nf == 1:
			img.save_png(_args.shot)
		else:
			img.save_jpg(str(_args.shot).replace(".png", "_%03d.jpg" % fi), 0.85)
			await get_tree().create_timer(0.066).timeout
			await RenderingServer.frame_post_draw
	print("SHOT ", _args.shot)
	if not _args.has("keep"):
		get_tree().quit()


# ================================================================ alat: ekspor sheet pose & gerbong untuk desain ulang
func _export_sheets(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out + "/chars")
	DirAccess.make_dir_recursive_absolute(out + "/wagons")
	# --- karakter (resolusi tinggi, latar transparan)
	Spr.RES = 4.0
	Spr._cache.clear()
	var chars := []
	var pl := Spr.random_look("pemain")
	pl.fem = true
	pl.style = "bun"
	pl.glasses = false
	chars.append(["pemain", "Pemain (Pramugari)", pl])
	for r in D.CREW_ORDER:
		var L := Spr.random_look(r)
		L.glasses = false
		L.age = "adult"
		chars.append(["kru_" + r, D.CREW[r].name, L])
	for k in D.KACAU_ORDER:
		var L2 := Spr.random_look("", k)
		L2.glasses = false
		L2.age = "adult"
		chars.append(["pengacau_" + k, D.KACAU[k].name, L2])
	# 4 penumpang acuan: [id, nama, perempuan, usia, rambut, warna rambut, baju, celana/rok, jaket, rok, kacamata, kulit]
	var samples := [
		["wanita", "Penumpang Wanita Dewasa", true, "adult", "long", "5a3a26", "f3a9a0", "4f5d75", "", true, false, "f3dcc8"],
		["pria", "Penumpang Pria Dewasa", false, "adult", "side", "3b2a20", "7fb6d9", "3d4a5c", "6a8fbf", false, false, "e2ad86"],
		["kakek", "Penumpang Kakek", false, "old", "bald", "d8d4cc", "e9d28a", "6b4f3a", "8a6a44", false, true, "efc6a4"],
		["nenek", "Penumpang Nenek", true, "old", "bun", "d8d4cc", "b59ad6", "6a5a7a", "9bc4b8", true, true, "f6d7bd"],
	]
	for smp in samples:
		var L3 := Spr.random_look()
		L3.fem = smp[2]
		L3.age = smp[3]
		L3.style = smp[4]
		L3.hair = smp[5]
		L3.shirt = smp[6]
		L3.pants = smp[7]
		L3.jacket = smp[8] != ""
		L3.jc = smp[8]
		L3.skirt = smp[9]
		L3.glasses = smp[10]
		L3.skin = smp[11]
		L3.bag = false
		chars.append(["penumpang_" + smp[0], smp[1], L3])
	var poses := [["stand", 0, "happy"], ["walk", 0, "happy"], ["walk", 1, "happy"], ["sit", 0, "happy"], ["work", 0, "happy"], ["lie", 0, "sleepy"], ["stand", 0, "neutral"], ["stand", 0, "angry"]]
	var idx := []
	for c in chars:
		for ps in poses:
			var t: Texture2D = Spr.tex(c[2], ps[0], ps[1], ps[2])
			var nm := "%s_%s%s_%s" % [c[0], ps[0], str(ps[1]) if ps[0] == "walk" else "", ps[2]]
			t.get_image().save_png(out + "/chars/" + nm + ".png")
		idx.append({"id": c[0], "name": c[1]})
	# --- gerbong
	var list := []
	for t in D.TIER_ORDER: list.append({"type": "penumpang", "tier": t, "lvl": 1})
	for t in ["sleeper", "panoramic", "wisata", "makan", "restorasi"]: list.append({"type": t, "lvl": 1})
	for t in D.WAGON_ORDER:
		if D.WAGONS[t].kind == "cargo": list.append({"type": t, "lvl": 1})
	S.wagons = list
	Train.ws = S.wagons
	S.phase = "run"
	S.pt = 30.0
	paused = true
	var widx := []
	for i in list.size() + 1:
		var w := Train.car_w(i)
		var z := minf(1920.0 / (w + 140.0), 1.3)
		cam.zoom = Vector2(z, z)
		cam.position = Vector2(Train.car_x(i) + w / 2.0, 600.0)
		plat_node.visible = false
		plat_back.visible = false
		plat_off = 99999.0
		_view()
		for _f in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var nm2 := "00_lokomotif" if i == 0 else "%02d_%s" % [i, (list[i - 1].type + ("_" + list[i - 1].tier if list[i - 1].has("tier") else ""))]
		img.save_png(out + "/wagons/" + nm2 + ".png")
		widx.append({"file": nm2, "name": "Lokomotif" if i == 0 else D.wagon_name(list[i - 1])})
	var f := FileAccess.open(out + "/index.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"chars": idx, "wagons": widx}))
	f.close()
	print("SHEETS DONE")
	get_tree().quit()
