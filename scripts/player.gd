class_name Player
extends CharacterBody2D
## Sir Bosh: armored knight. One hit strips him to his boxers, the second hit kills him.
## Jumps are committed (no steering in mid-air), arcade style.

signal died
signal armor_changed(armored: bool)
## Emitted whenever Sir Bosh is hit; strength is 0..1 (armor hit < killing blow).
signal hit_taken(strength: float)

const SPEED := 172.5   # 50% faster than the original 115
const JUMP_V := -405.0
const GRAVITY := 1000.0
const MAX_SHOTS := 3
const FIRE_COOLDOWN := 0.22
const LAND_T := 0.14        # seconds the landing squash lasts
const AIR_ANIM_DELAY := 0.12  # off the floor this long before the jump pose shows

# collision bits
const L_WORLD := 1
const L_PLAYER := 2
const L_ENEMY := 4
const L_PSHOT := 8
const L_ESHOT := 16
const L_PICKUP := 32
const L_PHURT := 64

var facing := 1
var armored := true
var dead := false
var crouching := false
var invuln := 0.0
var hurt_t := 0.0
var fire_cd := 0.0
var throw_t := 0.0
var jump_dir := 0.0
var walk_t := 0.0
var land_t := 0.0        # > 0 while the landing squash is playing
var was_grounded := true
var air_t := 0.0         # seconds spent off the floor; the jump pose waits for AIR_ANIM_DELAY
var level: Node = null   # set by level, used for spawning
var god_mode := false    # debug builds only (F3)

var sprite: AnimatedSprite2D
var body_shape: CollisionShape2D
var hurtbox: Area2D
var hurt_shape: CollisionShape2D


func _ready() -> void:
	collision_layer = L_PLAYER
	collision_mask = L_WORLD
	floor_snap_length = 6.0

	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = Game.make_frames("hero", {
		"idle_armor": {"tex": "res://assets/sprites/hero_armor.png"},
		"walk_armor": {"tex": "res://assets/sprites/hero_armor.png", "sheet": "res://assets/sprites/hero_armor_walk8.png", "frames": 8, "fps": 18},
		"throw_armor": {"tex": "res://assets/sprites/hero_armor_throw.png"},
		"crouch_armor": {"tex": "res://assets/sprites/hero_armor_crouch.png"},
		"idle_undies": {"tex": "res://assets/sprites/hero_undies.png"},
		"walk_undies": {"tex": "res://assets/sprites/hero_undies.png", "sheet": "res://assets/sprites/hero_undies_walk8.png", "frames": 8, "fps": 18},
		"jump_armor": {"tex": "res://assets/sprites/hero_armor_jump.png"},
		"jump_undies": {"tex": "res://assets/sprites/hero_undies_jump.png"},
		"skeleton": {"tex": "res://assets/sprites/hero_skeleton.png"},
		"bones": {"tex": "res://assets/sprites/hero_bones.png"},
	})
	sprite.position = Vector2(0, -32)
	add_child(sprite)

	body_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(18, 52)
	body_shape.shape = r
	body_shape.position = Vector2(0, -26)
	add_child(body_shape)

	hurtbox = Area2D.new()
	hurtbox.collision_layer = L_PHURT
	hurtbox.collision_mask = L_ENEMY | L_ESHOT | L_PICKUP
	hurt_shape = CollisionShape2D.new()
	var hr := RectangleShape2D.new()
	hr.size = Vector2(16, 46)
	hurt_shape.shape = hr
	hurt_shape.position = Vector2(0, -25)
	hurtbox.add_child(hurt_shape)
	add_child(hurtbox)
	hurtbox.area_entered.connect(_on_hurtbox_area)
	_update_anim()


func _physics_process(delta: float) -> void:
	if dead:
		# the corpse stays put and drops to the ground (or down the pit)
		velocity.x = 0.0
		velocity.y = minf(velocity.y + GRAVITY * delta, 600.0)
		move_and_slide()
		return

	invuln = maxf(0.0, invuln - delta)
	fire_cd = maxf(0.0, fire_cd - delta)
	throw_t = maxf(0.0, throw_t - delta)
	sprite.visible = invuln <= 0.0 or int(invuln * 20.0) % 2 == 0

	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, 600.0)

	if hurt_t > 0.0:
		hurt_t -= delta
		move_and_slide()
		_check_overlaps()
		return

	var dir := Input.get_axis("move_left", "move_right")
	if is_on_floor():
		crouching = Input.is_action_pressed("crouch")
		if crouching or throw_t > 0.0:
			velocity.x = 0.0
		else:
			velocity.x = dir * SPEED
		if dir != 0.0 and throw_t <= 0.0:
			facing = 1 if dir > 0.0 else -1
		if (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("move_up")) and not crouching:
			velocity.y = JUMP_V
			jump_dir = 0.0 if throw_t > 0.0 else signf(dir)
			Sfx.play("jump")
	else:
		crouching = false
		velocity.x = jump_dir * SPEED   # committed jump

	if Input.is_action_just_pressed("fire"):
		_fire()

	move_and_slide()
	_set_crouch_shape(crouching)
	_check_overlaps()
	var grounded := is_on_floor()
	if grounded and not was_grounded:
		land_t = LAND_T
	was_grounded = grounded
	air_t = 0.0 if grounded else air_t + delta
	_update_anim(delta)

	if global_position.y > 420.0:
		die()


func _set_crouch_shape(c: bool) -> void:
	var hr: RectangleShape2D = hurt_shape.shape
	if c:
		hr.size.y = 28
		hurt_shape.position.y = -14
	else:
		hr.size.y = 46
		hurt_shape.position.y = -25


func _update_anim(delta := 0.0) -> void:
	var suffix := "_armor" if armored else "_undies"
	var anim := "idle"
	if air_t > AIR_ANIM_DELAY:
		anim = "jump"
	elif crouching and armored:
		anim = "crouch"
	elif throw_t > 0.0 and armored:
		anim = "throw"
	elif absf(velocity.x) > 1.0:
		anim = "walk"
	var full := anim + suffix
	if sprite.animation != full:
		sprite.play(full)
	sprite.flip_h = facing < 0
	# Procedural flavour: bob when walking without a real walk sheet, squash when crouching in boxers.
	sprite.scale = Vector2.ONE
	sprite.position = Vector2(0, -32)
	sprite.rotation = 0.0
	if anim == "walk" and sprite.sprite_frames.get_frame_count(full) == 1:
		walk_t += delta * 12.0
		sprite.position.y = -32 - absf(sin(walk_t)) * 3.0
		sprite.rotation = sin(walk_t) * 0.06
	if crouching and not armored:
		sprite.scale = Vector2(1.1, 0.7)
		sprite.position.y = -22
	if throw_t > 0.0 and not armored:
		sprite.position.x = facing * 4.0

	# Jump: the drawn jump frames carry the pose. Landing adds a short squash.
	if land_t > 0.0:
		land_t = maxf(0.0, land_t - delta)
	if anim == "jump":
		# the jump frames are a different size: centre them on the same floor line
		var jh := float(sprite.sprite_frames.get_frame_texture(full, 0).get_height())
		sprite.position.y = -jh * 0.5
	elif land_t > 0.0:
		var sy := 1.0 - 0.2 * (land_t / LAND_T)
		sprite.scale = Vector2(2.0 - sy, sy)   # keep the volume roughly constant
		# the sprite is centred on its origin: keep the feet on the ground while it squashes
		var h := float(sprite.sprite_frames.get_frame_texture(full, 0).get_height())
		sprite.position.y = -h * sy * 0.5


func _fire() -> void:
	if fire_cd > 0.0 or Game.player_shots >= MAX_SHOTS:
		return
	fire_cd = FIRE_COOLDOWN
	throw_t = 0.18
	var shot := Projectile.new()
	shot.kind = Game.weapon
	shot.dir = facing
	var y := -14.0 if crouching else -38.0
	shot.position = global_position + Vector2(facing * 18, y)
	level.add_child(shot)
	Sfx.play("throw")


func _check_overlaps() -> void:
	for a in hurtbox.get_overlapping_areas():
		_on_hurtbox_area(a)


func _on_hurtbox_area(area: Area2D) -> void:
	if dead:
		return
	if area.has_meta("pickup"):
		var p = area.get_meta("pickup")
		if is_instance_valid(p):
			p.collect(self)
		return
	if area.has_meta("enemy"):
		var e = area.get_meta("enemy")
		if is_instance_valid(e) and e.is_dangerous():
			take_hit(e.global_position.x)
	elif area.has_meta("eshot"):
		var s = area.get_meta("eshot")
		if is_instance_valid(s):
			take_hit(s.global_position.x)
			s.on_hit_player()


func take_hit(from_x: float) -> void:
	if invuln > 0.0 or dead or god_mode:
		return
	if armored:
		armored = false
		armor_changed.emit(false)
		invuln = 2.0
		hurt_t = 0.45
		var away := 1.0 if global_position.x >= from_x else -1.0
		velocity = Vector2(away * 140.0, -260.0)
		Sfx.play("hurt")
		_spawn_armor_bits()
		_update_anim()
		hit_taken.emit(0.5)
	else:
		hit_taken.emit(1.0)
		die()


func restore_armor() -> void:
	armored = true
	armor_changed.emit(true)
	Sfx.play("armor")
	_update_anim()


func die() -> void:
	if dead:
		return
	dead = true
	invuln = 0.0
	crouching = false
	throw_t = 0.0
	hurtbox.set_deferred("monitoring", false)
	velocity = Vector2(0.0, minf(velocity.y, 0.0))
	sprite.visible = true
	sprite.scale = Vector2.ONE
	sprite.rotation = 0.0
	sprite.position = Vector2(0, -32)
	sprite.flip_h = facing < 0
	Sfx.play("die")
	if global_position.y > 380.0:
		# fell into a pit: nothing to see
		await get_tree().create_timer(1.5).timeout
		died.emit()
		return
	# 1) zapped: flicker between the man in boxers and his skeleton
	for i in 6:
		sprite.play("skeleton" if i % 2 == 0 else "idle_undies")
		sprite.modulate = Color(2.5, 2.5, 2.5) if i % 2 == 0 else Color.WHITE
		await get_tree().create_timer(0.07).timeout
	# 2) a stunned skeleton stands there for a moment
	sprite.play("skeleton")
	sprite.modulate = Color.WHITE
	var rattle := create_tween().set_loops(4)
	rattle.tween_property(sprite, "position:x", 2.0, 0.04)
	rattle.tween_property(sprite, "position:x", -2.0, 0.04)
	await get_tree().create_timer(0.75).timeout
	rattle.kill()
	sprite.position.x = 0.0
	# 3) ...then collapses into a pile of bones on the floor
	var squash := create_tween()
	squash.tween_property(sprite, "scale", Vector2(1.15, 0.25), 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	squash.parallel().tween_property(sprite, "position:y", -8.0, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await squash.finished
	sprite.play("bones")
	var pile_h := float(sprite.sprite_frames.get_frame_texture("bones", 0).get_height())
	sprite.scale = Vector2(1.2, 0.5)
	sprite.position = Vector2(0, -pile_h * 0.25)
	var settle := create_tween()
	settle.tween_property(sprite, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	settle.parallel().tween_property(sprite, "position:y", -pile_h * 0.5 + 2.0, 0.2)
	Sfx.play("hit", 0.5)
	Effects.dirt(level, global_position)
	await get_tree().create_timer(1.6).timeout
	died.emit()


func _spawn_armor_bits() -> void:
	var tex: Texture2D = load("res://assets/sprites/pk_armor.png")
	for i in 5:
		var bit := Sprite2D.new()
		bit.texture = tex
		bit.region_enabled = true
		bit.region_rect = Rect2(randi_range(0, 36), randi_range(0, 56), 16, 16)
		bit.global_position = global_position + Vector2(randf_range(-10, 10), randf_range(-50, -10))
		level.add_child(bit)
		var target := bit.global_position + Vector2(randf_range(-80, 80), randf_range(30, 70))
		var tw := bit.create_tween().set_parallel()
		tw.tween_property(bit, "global_position:x", target.x, 0.8)
		tw.tween_property(bit, "global_position:y", bit.global_position.y - 50, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(bit, "rotation", randf_range(-8, 8), 0.8)
		tw.tween_property(bit, "modulate:a", 0.0, 0.8).set_delay(0.3)
		tw.chain().tween_callback(bit.queue_free)
		var tw2 := bit.create_tween()
		tw2.tween_interval(0.3)
		tw2.tween_property(bit, "global_position:y", target.y, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
