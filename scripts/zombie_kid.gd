class_name ZombieKid
extends Enemy
## Fast little ghoul. Sprints at the hero, hops over obstacles, turns around to come back.

var speed := 150.0
var turns := 2


func _setup() -> void:
	hp = 1
	score_value = 200
	drop_chance = 0.2
	set_sprite("zkid", {
		"run": {"tex": "res://assets/sprites/zombie_kid.png", "sheet": "res://assets/sprites/zombie_kid_run.png", "frames": 6, "fps": 12},
	}, "run", -22)
	add_box(Vector2(20, 38), Vector2(0, -19))
	facing = dir_to_player()
	despawn_dist = 700.0


func _tick(delta: float) -> void:
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	elif is_on_wall() or randf() < 0.004:
		velocity.y = -330.0
	velocity.x = facing * speed
	move_and_slide()
	if turns > 0 and player and is_instance_valid(player):
		var dx := global_position.x - player.global_position.x
		if signf(dx) == float(facing) and absf(dx) > 230.0:
			facing = -facing
			turns -= 1
	sprite.flip_h = facing > 0
	if sprite.sprite_frames.get_frame_count("run") == 1:
		sprite.position.y = -22 - absf(sin(Time.get_ticks_msec() * 0.02)) * 4.0
