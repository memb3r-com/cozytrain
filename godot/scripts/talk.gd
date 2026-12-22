extends Node2D
## Gelembung obrolan, digambar di lapisan paling atas supaya tidak tertutup karakter / konter.
var n


func _process(_dt: float) -> void:
	visible = n != null and n.say_t > 0
	if visible: queue_redraw()


func _draw() -> void:
	if n: n.draw_say(self)
