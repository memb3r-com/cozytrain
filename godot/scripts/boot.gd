extends Node
## Pembungkus game: game selalu dirender horizontal (landscape) di SubViewport.
## Kalau layar sedang tegak (HP portrait / jendela tinggi), tampilannya diputar 90° supaya tetap horizontal.
## Sentuhan & klik ikut diputar oleh SubViewportContainer.

const BASE_H := 1080.0
var box: SubViewportContainer
var vp: SubViewport
var portrait := false


func _ready() -> void:
	box = SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_process_input(false)
	box.set_process_unhandled_input(false)
	vp = SubViewport.new()
	vp.handle_input_locally = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	box.add_child(vp)
	vp.add_child(load("res://main.tscn").instantiate())
	get_viewport().size_changed.connect(_fit)
	_fit()
	_hide_web_loading()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rootshot="):
			_rootshot(a.trim_prefix("--rootshot="))


## Semua input diteruskan sendiri ke game, sudah dikonversi ke koordinat game (termasuk saat diputar).
func _input(ev: InputEvent) -> void:
	vp.push_input(ev.xformed_by(box.get_global_transform().affine_inverse()), true)
	get_viewport().set_input_as_handled()


## Layar loading HTML (horizontal, ikut diputar saat HP tegak) ditutup setelah game tampil.
func _hide_web_loading() -> void:
	if not OS.has_feature("web"):
		return
	for i in 3:
		await get_tree().process_frame
	JavaScriptBridge.eval("window.ctHideLoading && window.ctHideLoading()", true)


func _fit() -> void:
	var vis := get_viewport().get_visible_rect().size
	portrait = vis.y > vis.x * 1.05
	if portrait:
		# sisi pendek layar = tinggi game
		var s := vis.x / BASE_H
		box.size = Vector2(vis.y / s, BASE_H)
		box.scale = Vector2(s, s)
		box.rotation = PI / 2
		box.position = Vector2(vis.x, 0)
	else:
		box.scale = Vector2.ONE
		box.rotation = 0
		box.position = Vector2.ZERO
		box.size = vis


func _rootshot(path: String) -> void:
	await get_tree().create_timer(5.0).timeout
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("ROOTSHOT ", err)
