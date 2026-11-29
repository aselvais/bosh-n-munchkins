class_name ZombieSoldier
extends Enemy
## Undead infantryman. Claws out of the mud, shambles toward the hero, sinks back after a while.

var speed := 38.0
var rising := true
var life := 11.0


func _setup() -> void:
	hp = 1
	score_value = 100
	drop_chance = 0.15
	set_sprite("zsoldier", {
		"walk": {"tex": "res://assets/sprites/zombie_soldier.png", "sheet": "res://assets/sprites/zombie_soldier_walk.png", "frames": 6, "fps": 7},
	}, "walk", -32)
	sprite.pause()
	add_box(Vector2(22, 54), Vector2(0, -27))
	active = false
	facing = dir_to_player()
	sprite.flip_h = facing > 0
	# rise out of the ground (the ground layer draws in front of us)
	sprite.position.y = 34
	Sfx.play("rise")
	Effects.dirt(get_parent(), global_position)
	var tw := create_tween()
	tw.tween_property(sprite, "position:y", -32.0, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		rising = false
		active = true
		hitbox.monitoring = false
		sprite.play("walk"))


func _tick(delta: float) -> void:
	if rising:
		return
	life -= delta
	if life <= 0.0 and active:
		_sink()
		return
	if not active:
		return
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	velocity.x = facing * speed
	move_and_slide()
	if is_on_wall():
		facing = -facing
	sprite.flip_h = facing > 0
	if sprite.sprite_frames.get_frame_count("walk") == 1:
		sprite.rotation = sin(Time.get_ticks_msec() * 0.006) * 0.08


func _sink() -> void:
	active = false
	Effects.dirt(get_parent(), global_position)
	var tw := create_tween()
	tw.tween_property(sprite, "position:y", 40.0, 0.9)
	tw.tween_callback(queue_free)
