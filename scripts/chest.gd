class_name Chest
extends Area2D
## The treasure chest the Grenadier was guarding. Falls from the sky, touching it clears the act.

signal opened

var vy := 0.0
var landed := false
var sprite: Sprite2D
var _t := 0.0


func _ready() -> void:
	set_meta("pickup", self)
	collision_layer = Player.L_PICKUP
	collision_mask = 0
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/sprites/pk_chest.png")
	sprite.scale = Vector2(0.6, 0.6)
	sprite.position.y = -17
	add_child(sprite)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(36, 34)
	cs.shape = r
	cs.position.y = -17
	add_child(cs)


func _physics_process(delta: float) -> void:
	_t += delta
	if not landed:
		vy += 800.0 * delta
		position.y += vy * delta
		if position.y >= 300.0:
			position.y = 300.0
			landed = true
			Sfx.play("boom", 1.5)
			Effects.dirt(get_parent(), global_position)
	else:
		sprite.modulate = Color(1, 1, 1).lerp(Color(1.6, 1.4, 0.8), absf(sin(_t * 4.0)))


var _collected := false


func collect(_p: Player) -> void:
	if not landed or _collected:
		return
	_collected = true
	remove_meta("pickup")
	set_deferred("monitorable", false)
	Sfx.play("pickup", 0.8)
	Effects.explosion(get_parent(), global_position + Vector2(0, -20), 0.6)
	Effects.popup_text(get_parent(), global_position + Vector2(0, -40), "5000")
	Game.add_score(5000)
	opened.emit()
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2(0.9, 0.9), 0.3)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.5)
