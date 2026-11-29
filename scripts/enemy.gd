class_name Enemy
extends CharacterBody2D
## Base class for every monster. Subclasses override _setup() and _tick().

const GRAVITY := 1000.0

var hp := 1
var score_value := 100
var active := true          # false while rising from the grave, dying, etc.
var dangerous := true       # false for urns
var drop_chance := 0.12
var despawn_dist := 520.0
var level: Node = null
var player: Player = null
var sprite: AnimatedSprite2D
var hitbox: Area2D
var facing := -1
var _flash := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = Player.L_WORLD
	hitbox = Area2D.new()
	hitbox.set_meta("enemy", self)
	hitbox.collision_layer = Player.L_ENEMY
	hitbox.collision_mask = 0
	hitbox.monitoring = false
	add_child(hitbox)
	_setup()


func _setup() -> void:
	pass


func _tick(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		sprite.modulate = Color(3, 3, 3) if _flash > 0.0 else Color.WHITE
	_tick(delta)
	if player and is_instance_valid(player) and despawn_dist > 0.0:
		if absf(global_position.x - player.global_position.x) > despawn_dist:
			queue_free()
	if global_position.y > 460.0:
		queue_free()


func set_sprite(key: String, anims: Dictionary, first: String, y_off: float) -> void:
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = Game.make_frames(key, anims)
	sprite.play(first)
	sprite.position = Vector2(0, y_off)
	add_child(sprite)


func add_box(size: Vector2, pos: Vector2, body := true) -> void:
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	cs.position = pos
	hitbox.add_child(cs)
	if body:
		var bs := CollisionShape2D.new()
		var br := RectangleShape2D.new()
		br.size = Vector2(minf(size.x, 20.0), size.y)
		bs.shape = br
		bs.position = pos
		add_child(bs)


func is_dangerous() -> bool:
	return active and dangerous and hp > 0


func can_be_hit() -> bool:
	return active and hp > 0


## kick: how hard the weapon hits (0 = no screen shake). Scales the camera jolt.
func hit(dmg: int, kick := 1.0) -> void:
	if hp <= 0:
		return
	hp -= dmg
	_flash = 0.08
	Sfx.play("hit")
	if kick > 0.0 and level and level.has_method("shake"):
		level.shake(2.0 + 4.0 * kick, 0.12 + 0.1 * kick)
	if hp <= 0:
		die()


func die() -> void:
	active = false
	Game.add_score(score_value)
	Sfx.play("kill")
	Effects.puff(get_parent(), global_position + Vector2(0, -20))
	Effects.popup_text(get_parent(), global_position + Vector2(0, -40), str(score_value))
	if randf() < drop_chance:
		drop_item()
	queue_free()


func drop_item(kind := "") -> void:
	if kind == "":
		var pool := ["moneybag", "moneybag", "dagger", "torch", "spear"]
		if player and is_instance_valid(player) and not player.armored:
			pool += ["armor", "armor", "armor"]
		pool.erase(Game.weapon)
		kind = pool.pick_random()
	var p := Pickup.new()
	p.kind = kind
	p.position = global_position + Vector2(0, -30)
	get_parent().call_deferred("add_child", p)


func dir_to_player() -> int:
	if player == null or not is_instance_valid(player):
		return facing
	return 1 if player.global_position.x > global_position.x else -1


func ground_y_at(x: float) -> float:
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(Vector2(x, 0), Vector2(x, 400), Player.L_WORLD)
	var hit_res := space.intersect_ray(q)
	return hit_res.position.y if hit_res else 1000.0
