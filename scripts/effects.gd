class_name Effects
extends RefCounted
## Small one-shot visual effects drawn with simple particles.


static func spark(parent: Node, pos: Vector2) -> void:
	_burst(parent, pos, 6, Color(1.0, 0.95, 0.6), 120.0, 0.25, 2.0)


static func puff(parent: Node, pos: Vector2) -> void:
	_burst(parent, pos, 14, Color(0.55, 0.75, 0.45), 90.0, 0.6, 3.0)
	_burst(parent, pos, 8, Color(0.3, 0.3, 0.3), 60.0, 0.7, 4.0)


static func explosion(parent: Node, pos: Vector2, size := 1.0) -> void:
	_burst(parent, pos, int(20 * size), Color(1.0, 0.6, 0.1), 160.0 * size, 0.5, 4.0 * size)
	_burst(parent, pos, int(12 * size), Color(1.0, 0.95, 0.5), 90.0 * size, 0.35, 3.0 * size)
	_burst(parent, pos, int(10 * size), Color(0.25, 0.22, 0.2), 70.0 * size, 0.9, 5.0 * size)


static func dirt(parent: Node, pos: Vector2) -> void:
	_burst(parent, pos, 10, Color(0.35, 0.25, 0.15), 80.0, 0.5, 2.5, -1.0)


static func _burst(parent: Node, pos: Vector2, n: int, col: Color, speed: float, life: float, size: float, up_bias := 0.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.emitting = true
	p.amount = maxi(1, n)
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector2(0, -1)
	p.spread = 180.0 if up_bias == 0.0 else 50.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 300)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.color = col
	var grad := Gradient.new()
	grad.set_color(0, col)
	grad.set_color(1, Color(col, 0.0))
	p.color_ramp = grad
	p.finished.connect(p.queue_free)
	parent.add_child(p)


static func popup_text(parent: Node, pos: Vector2, text: String, col := Color(1, 0.9, 0.4)) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos + Vector2(-20, -10)
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	parent.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 24, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.4)
	tw.tween_callback(l.queue_free)
