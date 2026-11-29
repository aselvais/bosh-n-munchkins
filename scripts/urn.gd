class_name Urn
extends Enemy
## Breakable funeral urn. Harmless, always drops a treasure or weapon.

var contents := ""


func _setup() -> void:
	hp = 1
	score_value = 50
	dangerous = false
	despawn_dist = 0.0
	set_sprite("urn", {"idle": {"tex": "res://assets/sprites/pk_urn.png"}}, "idle", -16)
	sprite.scale = Vector2(0.5, 0.5)
	add_box(Vector2(22, 30), Vector2(0, -15), false)
	hitbox.monitoring = false


func die() -> void:
	active = false
	Game.add_score(score_value)
	Sfx.play("hit", 0.6)
	Effects.puff(get_parent(), global_position + Vector2(0, -12))
	drop_item(contents)
	queue_free()
