class_name Pickup
extends Area2D
## Collectible item: "armor", "dagger", "torch", "spear", "moneybag", "crown".

const DATA := {
	"armor": {"tex": "res://assets/sprites/pk_armor.png", "scale": 0.42},
	"dagger": {"tex": "res://assets/sprites/pk_dagger.png", "scale": 0.45},
	"torch": {"tex": "res://assets/sprites/pk_torch.png", "scale": 0.42},
	"spear": {"tex": "res://assets/sprites/pk_spear.png", "scale": 0.42},
	"moneybag": {"tex": "res://assets/sprites/pk_moneybag.png", "scale": 0.36},
	"crown": {"tex": "res://assets/sprites/pk_crown.png", "scale": 0.36},
}

var kind := "moneybag"
var vy := -180.0
var landed := false
var life := 9.0
var sprite: Sprite2D
var _t := 0.0


func _ready() -> void:
	set_meta("pickup", self)
	collision_layer = Player.L_PICKUP
	collision_mask = 0
	sprite = Sprite2D.new()
	sprite.texture = load(DATA[kind]["tex"])
	var s: float = DATA[kind]["scale"]
	sprite.scale = Vector2(s, s)
	sprite.position.y = -sprite.texture.get_height() * s * 0.5
	add_child(sprite)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(22, 24)
	cs.shape = r
	cs.position.y = -12
	add_child(cs)


func _physics_process(delta: float) -> void:
	_t += delta
	if not landed:
		vy = minf(vy + 700.0 * delta, 400.0)
		var step := vy * delta
		var space := get_world_2d().direct_space_state
		if step > 0.0:
			var q := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, step + 1), Player.L_WORLD)
			var hit := space.intersect_ray(q)
			if hit:
				global_position.y = hit.position.y
				landed = true
				return
		global_position.y += step
		if global_position.y > 460:
			queue_free()
	else:
		life -= delta
		sprite.position.y = -sprite.texture.get_height() * sprite.scale.y * 0.5 - absf(sin(_t * 3.0)) * 2.0
		if life < 3.0:
			sprite.visible = int(life * 10.0) % 2 == 0
		if life <= 0.0:
			queue_free()


func collect(p: Player) -> void:
	if is_queued_for_deletion() or not landed and vy < 0.0:
		return
	remove_meta("pickup")
	match kind:
		"armor":
			if p.armored:
				Game.add_score(1000)
				Effects.popup_text(get_parent(), global_position, "1000")
			else:
				p.restore_armor()
		"dagger", "torch", "spear":
			Game.weapon = kind
			Game.add_score(200)
			Effects.popup_text(get_parent(), global_position, kind.to_upper())
		"moneybag":
			Game.add_score(500)
			Effects.popup_text(get_parent(), global_position, "500")
		"crown":
			Game.add_score(2000)
			Effects.popup_text(get_parent(), global_position, "2000")
	Sfx.play("pickup")
	queue_free()
