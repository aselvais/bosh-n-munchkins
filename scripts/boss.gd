class_name GrenadierBoss
extends Enemy
## "Der Eiserne Grenadier": a hulking undead grenadier guarding the chapel gate.
## Lobs stick grenades, stomps to shake the ground, gets angrier as he weakens.

signal defeated
signal health_changed(hp: int, max_hp: int)

const MAX_HP := 30

var arena_min := 0.0
var arena_max := 0.0
var _attack_t := 1.5
var _attacks := 0
var _jumping := false
var _t := 0.0
var _dying := false


func _setup() -> void:
	hp = MAX_HP
	score_value = 10000
	drop_chance = 0.0
	despawn_dist = 0.0
	set_sprite("boss", {"idle": {"tex": "res://assets/sprites/boss_grenadier.png"}}, "idle", -64)
	add_box(Vector2(56, 112), Vector2(0, -56))
	active = false


func activate() -> void:
	active = true
	health_changed.emit(hp, MAX_HP)


func hit(dmg: int, kick := 1.0) -> void:
	super.hit(dmg, kick)
	health_changed.emit(maxi(hp, 0), MAX_HP)


func _tick(delta: float) -> void:
	_t += delta
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	if _dying or not active:
		velocity.x = 0.0
		move_and_slide()
		return
	var rage := 1.0 + (1.0 - float(hp) / MAX_HP)   # 1..2
	facing = dir_to_player()
	sprite.flip_h = facing > 0
	if is_on_floor():
		if _jumping:
			_jumping = false
			_land()
		var dx := player.global_position.x - global_position.x
		velocity.x = signf(dx) * 30.0 * rage if absf(dx) > 90.0 else 0.0
		sprite.rotation = sin(_t * 5.0) * 0.04 if velocity.x != 0.0 else 0.0
		_attack_t -= delta * rage
		if _attack_t <= 0.0:
			_attack()
	move_and_slide()
	global_position.x = clampf(global_position.x, arena_min, arena_max)


func _attack() -> void:
	_attacks += 1
	_attack_t = 1.6
	if _attacks % 4 == 0:
		# stomp jump toward the hero
		_jumping = true
		velocity.y = -420.0
		velocity.x = dir_to_player() * 90.0
		return
	var count := 1 if hp > MAX_HP / 2 else 2
	for i in count:
		var g := EnemyShot.new()
		g.kind = "grenade"
		g.position = global_position + Vector2(facing * 30, -100)
		var dx := player.global_position.x - g.position.x + randf_range(-30, 30) + i * facing * 50.0
		var flight := 1.1
		g.vel = Vector2(dx / flight, -330.0)
		get_parent().add_child(g)
	var tw := create_tween()
	tw.tween_property(sprite, "rotation", -facing * 0.15, 0.1)
	tw.tween_property(sprite, "rotation", 0.0, 0.2)
	Sfx.play("throw", 0.4)


func _land() -> void:
	Sfx.play("boom", 0.5)
	Effects.dirt(get_parent(), global_position + Vector2(-30, 0))
	Effects.dirt(get_parent(), global_position + Vector2(30, 0))
	if level and level.has_method("shake"):
		level.shake(8.0, 0.4)
	# shockwave: knocks the hero if he is standing on the ground nearby
	if player and is_instance_valid(player) and player.is_on_floor() and absf(player.global_position.x - global_position.x) < 140.0:
		player.take_hit(global_position.x)


func die() -> void:
	if _dying:
		return
	_dying = true
	active = false
	Game.add_score(score_value)
	Effects.popup_text(get_parent(), global_position + Vector2(0, -130), str(score_value))
	for i in 8:
		Effects.explosion(get_parent(), global_position + Vector2(randf_range(-40, 40), randf_range(-110, -10)), 1.2)
		Sfx.play("boom", randf_range(0.6, 1.2))
		if level and level.has_method("shake"):
			level.shake(5.0, 0.2)
		await get_tree().create_timer(0.18).timeout
	defeated.emit()
	var tw := create_tween()
	tw.tween_property(sprite, "modulate:a", 0.0, 0.6)
	tw.tween_callback(queue_free)
