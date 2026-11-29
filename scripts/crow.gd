class_name Crow
extends Enemy
## Helmeted carrion crow. Perches until the hero gets close, then swoops in a wavy line.

var perched := true
var speed := 95.0
var base_y := 0.0
var _t := 0.0


func _setup() -> void:
	hp = 1
	score_value = 100
	drop_chance = 0.1
	set_sprite("crow", {"fly": {"tex": "res://assets/sprites/crow.png"}}, "fly", -14)
	sprite.scale = Vector2(0.85, 0.85)
	add_box(Vector2(30, 18), Vector2(0, -14), false)
	active = true
	hitbox.monitoring = false
	despawn_dist = 0.0   # perched crows wait; flying ones are removed off-screen below


func _tick(delta: float) -> void:
	_t += delta
	if perched:
		sprite.scale.y = 0.85 + sin(_t * 3.0) * 0.02
		if player and is_instance_valid(player) and absf(player.global_position.x - global_position.x) < 190.0:
			perched = false
			facing = dir_to_player()
			base_y = global_position.y
			Sfx.play("crow")
		return
	# flap + sine-wave swoop toward where the hero is
	sprite.scale.y = 0.85 * (0.65 + absf(sin(_t * 14.0)) * 0.35)
	sprite.flip_h = facing > 0
	var target_y := base_y
	if player and is_instance_valid(player):
		target_y = lerpf(base_y, player.global_position.y - 30.0, clampf(_t * 0.5, 0.0, 1.0))
	global_position.x += facing * speed * delta
	global_position.y = target_y + sin(_t * 4.0) * 26.0
	if player and is_instance_valid(player) and absf(global_position.x - player.global_position.x) > 480.0:
		queue_free()
