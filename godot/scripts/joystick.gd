extends Control
## Joystick analog kiri: geser ke kiri/kanan untuk menjalankan karakter utama.

var g
var knob := 0.0          # -1..1
var _active := false
const R := 110.0


func _ready() -> void:
	custom_minimum_size = Vector2(R * 2 + 20, R * 2 + 20)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_active = ev.pressed
		if _active:
			_set_from(ev.position)
		else:
			knob = 0.0
			if g: g.joy = 0.0
		accept_event()
		queue_redraw()
	elif ev is InputEventMouseMotion and _active:
		_set_from(ev.position)
		accept_event()


func _set_from(p: Vector2) -> void:
	var c := size / 2.0
	knob = clampf((p.x - c.x) / R, -1.0, 1.0)
	if g: g.joy = knob if absf(knob) > 0.15 else 0.0
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	draw_circle(c, R, Color(1, 0.97, 0.9, 0.55))
	draw_arc(c, R, 0, TAU, 48, Color(0.42, 0.27, 0.16, 0.8), 5, true)
	# panah kiri/kanan
	for s in [-1.0, 1.0]:
		var tip := c + Vector2(s * (R - 22), 0)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-s * 22, -16), tip + Vector2(-s * 22, 16)]), Color(0.42, 0.27, 0.16, 0.6))
	var k := c + Vector2(knob * (R - 40), 0)
	draw_circle(k, 48, Color("f1c74e") if _active else Color("fff8e8"))
	draw_arc(k, 48, 0, TAU, 40, Color("6b3a1e"), 5, true)
