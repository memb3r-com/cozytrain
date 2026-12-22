extends Node2D
## Benda yang bisa diangkat & dilempar (bantal, koran, kardus, oleh-oleh).

var g
var kind := "bantal"
var holder: Npc = null
var vel := Vector2.ZERO
var flying := false
var thrower: Npc = null
var floor_y := 0.0
const TEX := {"kardus": "res://assets/bags/kardus.png", "belanja": "res://assets/bags/belanja.png", "tote": "res://assets/bags/tote.png"}
const NAMES := {"bantal": "bantal", "koran": "koran", "kardus": "kardus", "belanja": "tas oleh-oleh", "tote": "tas tote"}


func size() -> Vector2:
	match kind:
		"bantal": return Vector2(54, 34)
		"koran": return Vector2(46, 14)
		"kardus": return Vector2(52, 44)
	return Vector2(40, 46)


func _process(dt: float) -> void:
	if holder:
		if not is_instance_valid(holder):
			holder = null
			return
		position = holder.position + Vector2(holder.facing * 6, -240 - holder.pivot.position.y * 0 + holder.pivot.position.y)
		z_index = holder.z_index + 2
	elif flying:
		var sp: float = g.speed if g else 1.0
		vel.y += 1600.0 * dt
		position += vel * dt
		rotation += 9.0 * dt * signf(vel.x)
		if g: g.prop_hit_check(self)
		if position.y >= floor_y:
			position.y = floor_y
			flying = false
			rotation = 0
			thrower = null
			if g: g.prop_landed(self)
	queue_redraw()


func _draw() -> void:
	var s := size()
	var r := Rect2(-s.x / 2, -s.y, s.x, s.y)
	match kind:
		"bantal":
			var pts := PackedVector2Array()
			for k in 24:
				var t := TAU * k / 24.0
				var rx := s.x / 2 * (1.0 + 0.06 * cos(4 * t))
				var ry := s.y / 2 * (1.0 + 0.1 * cos(4 * t))
				pts.append(Vector2(cos(t) * rx, -s.y / 2 + sin(t) * ry))
			draw_colored_polygon(pts, Color("9cc8ea"))
			pts.append(pts[0])
			draw_polyline(pts, D.C_LINE, 3.0, true)
			draw_line(Vector2(-s.x / 2 + 12, -s.y / 2 - 3), Vector2(s.x / 2 - 12, -s.y / 2 - 3), Color("d8ecf8"), 3)
		"koran":
			draw_rect(r, Color("ece8dc"))
			draw_rect(r, D.C_LINE, false, 2.5)
			for k in 3:
				draw_line(Vector2(-s.x / 2 + 6, -s.y + 4 + k * 3.5), Vector2(s.x / 2 - 6, -s.y + 4 + k * 3.5), Color("8a8478"), 1.5)
		_:
			var t: Texture2D = load(TEX.get(kind, TEX.kardus))
			draw_texture_rect(t, r, false)
