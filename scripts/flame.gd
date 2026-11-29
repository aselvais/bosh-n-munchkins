class_name Flame
extends Area2D
## Burning patch left by the torch. Damages enemies that walk through it.

var life := 1.1
var _t := 0.0
var _hit_cd := {}


func _ready() -> void:
	collision_layer = Player.L_PSHOT
	collision_mask = Player.L_ENEMY
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(34, 20)
	cs.shape = r
	cs.position = Vector2(0, -8)
	add_child(cs)
	# snap to the ground under us
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -20), global_position + Vector2(0, 200), Player.L_WORLD)
	var hit := space.intersect_ray(q)
	if hit:
		global_position.y = hit.position.y
	Sfx.play("boom", 2.0)


func _process(delta: float) -> void:
	_t += delta
	life -= delta
	queue_redraw()
	for a in get_overlapping_areas():
		if a.has_meta("enemy"):
			var e = a.get_meta("enemy")
			if is_instance_valid(e) and e.can_be_hit() and _hit_cd.get(e, 0.0) <= _t:
				_hit_cd[e] = _t + 0.4
				e.hit(1, 0.4)
	if life <= 0.0:
		queue_free()


func _draw() -> void:
	var a := clampf(life * 2.0, 0.0, 1.0)
	for i in 5:
		var x := -14.0 + i * 7.0
		var h := 10.0 + sin(_t * 20.0 + i * 1.7) * 5.0 + (6.0 if i % 2 == 0 else 0.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 5, 0), Vector2(x + 5, 0), Vector2(x, -h)]), Color(1.0, 0.45, 0.05, a))
		draw_colored_polygon(PackedVector2Array([Vector2(x - 2.5, 0), Vector2(x + 2.5, 0), Vector2(x, -h * 0.55)]), Color(1.0, 0.9, 0.3, a))
