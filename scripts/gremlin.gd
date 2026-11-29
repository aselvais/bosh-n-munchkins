class_name Gremlin
extends Enemy
## Winged red gremlin (mid-boss). Hovers out of reach, dives at the hero, spits fireballs.

signal defeated

enum { HOVER, DIVE, RETURN }

var state := HOVER
var _t := 0.0
var _state_t := 0.0
var _dive_target := Vector2.ZERO
var side := 1.0


func _setup() -> void:
	hp = 8
	score_value = 2000
	drop_chance = 0.0
	despawn_dist = 0.0
	set_sprite("gremlin", {"fly": {"tex": "res://assets/sprites/gremlin.png"}}, "fly", -28)
	add_box(Vector2(36, 40), Vector2(0, -26), false)
	hitbox.monitoring = false


func _tick(delta: float) -> void:
	_t += delta
	_state_t += delta
	if player == null or not is_instance_valid(player):
		return
	facing = dir_to_player()
	sprite.flip_h = facing > 0
	sprite.scale.y = 0.8 + absf(sin(_t * 10.0)) * 0.2
	match state:
		HOVER:
			var home := player.global_position + Vector2(side * 110.0, -125.0 + sin(_t * 2.0) * 15.0)
			global_position = global_position.lerp(home, 2.0 * delta)
			if _state_t > 1.6 and int(_state_t * 10) % 7 == 0 and randf() < 0.1:
				_fireball()
			if _state_t > 2.6:
				state = DIVE
				_state_t = 0.0
				_dive_target = player.global_position + Vector2(0, -10)
				Sfx.play("crow", 0.6)
		DIVE:
			global_position = global_position.move_toward(_dive_target, 260.0 * delta)
			if global_position.distance_to(_dive_target) < 4.0 or _state_t > 1.4:
				state = RETURN
				_state_t = 0.0
				side = -side
		RETURN:
			global_position.y = move_toward(global_position.y, player.global_position.y - 130.0, 180.0 * delta)
			global_position.x = move_toward(global_position.x, player.global_position.x + side * 110.0, 120.0 * delta)
			if _state_t > 1.0:
				state = HOVER
				_state_t = 0.0


func _fireball() -> void:
	var s := EnemyShot.new()
	s.kind = "fireball"
	s.position = global_position + Vector2(0, -20)
	s.vel = (player.global_position + Vector2(0, -24) - s.position).normalized() * 150.0
	get_parent().add_child(s)
	Sfx.play("throw", 0.5)


func die() -> void:
	drop_item("crown")
	defeated.emit()
	super.die()
