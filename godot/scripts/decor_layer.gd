extends Node2D
## Dekorasi semua gerbong sebagai node terpisah per gerbong. Digambar sekali lalu disimpan mesin;
## hanya digambar ulang kalau ada yang berubah (Decor.touch), jadi tidak membebani HP tiap frame.
var part := "back"            # "back" = di belakang orang, "konter" = item di depan konter dapur
var _rev := -1


class Car extends Node2D:
	var i := 1
	var part := "back"

	func _draw() -> void:
		var k := Decor.key(i)
		if k == "" or (part == "konter" and not Train.COUNTERS.has(k)): return
		if not Train.WART.has(k): Train._load_wart()
		Decor.draw(self, i, k, part)


func _process(_dt: float) -> void:
	if _rev == Decor.rev and get_child_count() == Train.ws.size(): return
	_rev = Decor.rev
	while get_child_count() > Train.ws.size():
		var c := get_child(get_child_count() - 1)
		remove_child(c)
		c.queue_free()
	while get_child_count() < Train.ws.size():
		var n := Car.new()
		n.i = get_child_count() + 1
		n.part = part
		add_child(n)
	for c in get_children(): c.queue_redraw()
