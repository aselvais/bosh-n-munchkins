class_name EnemyShot
extends Area2D
## Hostile projectile. kind: "seed" (plant spit), "grenade" (lobbed, explodes), "blast" (explosion area), "fireball".

var kind := "seed"
var vel := Vector2.ZERO
var grav := 0.0
var life := 4.0
var _t := 0.0
var radius := 5.0
var _exploded := false


func _ready() -> void:
	set_meta("eshot", self)
	collision_layer = Player.L_ESHOT
	collision_mask = Player.L_WORLD
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	match kind:
		"grenade":
			radius = 6.0
			grav = 600.0
		"blast":
			radius = 30.0
			life = 0.35
			Sfx.play("boom")
		"fireball":
			radius = 7.0
		_:
			radius = 5.0
			grav = 250.0
	c.radius = radius
	cs.shape = c
	add_child(cs)
	body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
	_t += delta
	vel.y += grav * delta
	position += vel * delta
	life -= delta
	queue_redraw()
	if life <= 0.0 or global_position.y > 460.0:
		queue_free()


func _on_body(_b: Node) -> void:
	if kind == "grenade":
		_explode()
	elif kind != "blast":
		queue_free()


func on_hit_player() -> void:
	if kind == "grenade":
		_explode()
	elif kind != "blast":
		queue_free()


func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	var b := EnemyShot.new()
	b.kind = "blast"
	b.position = global_position + Vector2(0, -10)
	get_parent().call_deferred("add_child", b)
	Effects.explosion(get_parent(), global_position, 1.0)
	queue_free()


func _draw() -> void:
	match kind:
		"seed":
			draw_circle(Vector2.ZERO, radius, Color(0.15, 0.35, 0.1))
			draw_circle(Vector2(-1, -1), radius - 2, Color(0.55, 0.85, 0.3))
		"grenade":
			# stick grenade: wooden handle + steel head
			draw_set_transform(Vector2.ZERO, _t * 10.0)
			draw_rect(Rect2(-2, 0, 4, 12), Color(0.55, 0.35, 0.15))
			draw_rect(Rect2(-5, -8, 10, 9), Color(0.25, 0.28, 0.25))
			draw_rect(Rect2(-5, -8, 10, 2), Color(0.5, 0.55, 0.5))
		"fireball":
			draw_circle(Vector2.ZERO, radius + 2, Color(0.8, 0.1, 0.05, 0.6))
			draw_circle(Vector2.ZERO, radius, Color(1.0, 0.5, 0.1))
			draw_circle(Vector2.ZERO, radius - 3, Color(1.0, 0.95, 0.5))
		"blast":
			pass
