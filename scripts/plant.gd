class_name TrenchPlant
extends Enemy
## Carnivorous plant growing out of a rusty helmet. Rooted in place, lobs seeds at the hero.

var cooldown := 1.5
var _t := 0.0


func _setup() -> void:
	hp = 3
	score_value = 300
	drop_chance = 0.35
	despawn_dist = 0.0
	set_sprite("plant", {"idle": {"tex": "res://assets/sprites/plant.png"}}, "idle", -24)
	add_box(Vector2(34, 40), Vector2(0, -20), false)
	hitbox.monitoring = false


func _tick(delta: float) -> void:
	_t += delta
	if player == null or not is_instance_valid(player):
		return
	facing = dir_to_player()
	sprite.flip_h = facing > 0
	sprite.scale = Vector2(1.0, 1.0 + sin(_t * 5.0) * 0.03)
	var dx := player.global_position.x - global_position.x
	if absf(dx) > 330.0:
		return
	cooldown -= delta
	if cooldown <= 0.0:
		cooldown = 2.2
		_spit(dx)


func _spit(dx: float) -> void:
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2(1.25, 0.8), 0.1)
	tw.tween_property(sprite, "scale", Vector2.ONE, 0.15)
	for i in 2:
		var s := EnemyShot.new()
		s.kind = "seed"
		s.position = global_position + Vector2(facing * 14, -34)
		var flight := 0.9 + i * 0.25
		s.vel = Vector2(dx / flight, -240.0 + i * 40.0)
		get_parent().add_child(s)
	Sfx.play("throw", 0.6)
