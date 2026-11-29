class_name ChapelGate
extends Node2D
## Ruined gothic chapel gate drawn at the end of Act 1.


func _draw() -> void:
	var stone := Color(0.22, 0.22, 0.3)
	var dark := Color(0.08, 0.07, 0.12)
	var edge := Color(0.38, 0.38, 0.48)
	# pillars
	draw_rect(Rect2(-70, -170, 26, 170), stone)
	draw_rect(Rect2(44, -170, 26, 170), stone)
	draw_rect(Rect2(-70, -170, 4, 170), edge)
	draw_rect(Rect2(44, -170, 4, 170), edge)
	# pointed arch
	var arch := PackedVector2Array([Vector2(-70, -170), Vector2(0, -235), Vector2(70, -170), Vector2(44, -170), Vector2(0, -205), Vector2(-44, -170)])
	draw_colored_polygon(arch, stone)
	# doorway darkness with iron bars
	draw_colored_polygon(PackedVector2Array([Vector2(-44, 0), Vector2(-44, -170), Vector2(0, -205), Vector2(44, -170), Vector2(44, 0)]), dark)
	for i in 7:
		var x := -36.0 + i * 12.0
		draw_line(Vector2(x, 0), Vector2(x, -175 + absf(x) * 0.7), Color(0.3, 0.25, 0.2), 2.0)
	draw_line(Vector2(-44, -90), Vector2(44, -90), Color(0.3, 0.25, 0.2), 2.0)
	# cross on top
	draw_rect(Rect2(-4, -265, 8, 34), stone)
	draw_rect(Rect2(-14, -255, 28, 7), stone)
