class_name MudPit
extends Node2D
## Bubbling mud filling a gap in the ground. Falling in is instant death (handled by the player).

var x0 := 0.0
var x1 := 0.0
var _t := 0.0
var _bubbles: Array[Vector3] = []   # x, phase, size


func _ready() -> void:
	for i in int((x1 - x0) / 18.0):
		_bubbles.append(Vector3(randf_range(x0 + 4, x1 - 4), randf() * TAU, randf_range(2, 4)))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var surface := 336.0
	draw_rect(Rect2(x0, surface, x1 - x0, 140), Color(0.13, 0.12, 0.06))
	var pts := PackedVector2Array()
	var x := x0
	while x <= x1:
		pts.append(Vector2(x, surface + sin(x * 0.08 + _t * 2.0) * 1.5))
		x += 4.0
	pts.append(Vector2(x1, surface + 10))
	pts.append(Vector2(x0, surface + 10))
	draw_colored_polygon(pts, Color(0.28, 0.3, 0.12))
	for b in _bubbles:
		var ph := fmod(_t * 0.8 + b.y, TAU)
		if ph < 2.0:
			draw_circle(Vector2(b.x, surface + 2 - ph * 2.0), b.z * (ph / 2.0), Color(0.4, 0.45, 0.2, 1.0 - ph / 2.0))
