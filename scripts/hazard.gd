class_name Hazard
extends Area2D
## Static hurt zone (barbed wire). Looks like an enemy to the player's hurtbox but can't be hit.

var size := Vector2(40, 20)


func _ready() -> void:
	set_meta("enemy", self)
	collision_layer = Player.L_ENEMY
	collision_mask = 0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	add_child(cs)


func is_dangerous() -> bool:
	return true


func can_be_hit() -> bool:
	return false
