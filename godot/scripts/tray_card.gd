extends PanelContainer
## Kartu makanan/minuman di menu troli: tahan & geser ke meja penumpang.

var ui
var item := ""
var ghost: TextureRect
var _down := false
var _start := Vector2.ZERO


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_down = true
			_start = get_global_mouse_position()
			ui.tray_drag_start(item)
		else:
			_down = false
			ui.tray_drag_end(item, get_global_mouse_position())
		accept_event()
	elif ev is InputEventMouseMotion and _down:
		ui.tray_drag_move(get_global_mouse_position())
		accept_event()
