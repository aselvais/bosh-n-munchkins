class_name Projectile
extends Area2D
## Player-thrown weapon. spear: straight, strong. dagger: fast. torch: lobbed arc, leaves a flame.

var kind := "spear"
var dir := 1
var vel := Vector2.ZERO
var grav := 0.0
var damage := 1
var kick := 1.0         # screen-shake strength on hit, from DATA
var life := 1.2
var sprite: Sprite2D
var _done := false

const DATA := {
	"spear": {"tex": "res://assets/sprites/pk_spear.png", "speed": 300.0, "scale": 0.5, "damage": 2, "kick": 1.0},
	"dagger": {"tex": "res://assets/sprites/pk_dagger.png", "speed": 430.0, "scale": 0.42, "damage": 1, "kick": 0.5},
	"torch": {"tex": "res://assets/sprites/pk_torch.png", "speed": 190.0, "scale": 0.42, "damage": 2, "kick": 1.8},
}


func _ready() -> void:
	Game.player_shots += 1
	collision_layer = Player.L_PSHOT
	collision_mask = Player.L_ENEMY | Player.L_WORLD
	var d: Dictionary = DATA[kind]
	damage = d["damage"]
	kick = d["kick"]
	vel = Vector2(dir * d["speed"], 0.0)
	sprite = Sprite2D.new()
	sprite.texture = load(d["tex"])
	sprite.scale = Vector2(d["scale"], d["scale"])
	# Source art is drawn diagonally (pointing up-right); rotate to horizontal.
	sprite.rotation = PI * 0.25
	sprite.flip_h = false
	if dir < 0:
		sprite.scale.x *= -1
		sprite.rotation = -PI * 0.25
	add_child(sprite)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(26, 8) if kind != "torch" else Vector2(14, 14)
	cs.shape = r
	add_child(cs)
	if kind == "torch":
		vel = Vector2(dir * d["speed"], -230.0)
		grav = 900.0
		life = 2.0
	area_entered.connect(_on_area)
	body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
	vel.y += grav * delta
	position += vel * delta
	if kind == "torch":
		sprite.rotation += dir * 12.0 * delta
	life -= delta
	if life <= 0.0:
		_finish()


func _on_area(a: Area2D) -> void:
	if _done or not a.has_meta("enemy"):
		return
	var e = a.get_meta("enemy")
	if is_instance_valid(e) and e.can_be_hit():
		e.hit(damage, kick)
		Effects.spark(get_parent(), global_position)
		if kind == "torch":
			_flame()
		_finish()


func _on_body(_b: Node) -> void:
	if _done:
		return
	if kind == "torch":
		_flame()
		_finish()
	elif _b is StaticBody2D and not _b.has_meta("thin"):
		Effects.spark(get_parent(), global_position)
		_finish()


func _flame() -> void:
	var f := Flame.new()
	f.position = global_position
	get_parent().call_deferred("add_child", f)


func _finish() -> void:
	if _done:
		return
	_done = true
	Game.player_shots = maxi(0, Game.player_shots - 1)
	queue_free()
