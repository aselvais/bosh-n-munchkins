extends Node2D
## ACT 1 - "NO MAN'S GRAVEYARD"
## A shell-blasted cemetery on the old front line: graves full of undead infantry, a flooded
## trench, a sunken village with carnivorous plants, a gremlin-haunted hill and, at the chapel
## gate, the Iron Grenadier.

const VIEW := Vector2(640, 360)
const LEVEL_FILE := "res://levels/act1_graveyard.json"

# All of the layout below is read from LEVEL_FILE by _load_level(). The file is written by the
# level editor (scenes/level_editor.tscn). Terrain segments are [x0, x1, top_y].
var LEVEL_END := 6400.0
var ARENA := Vector2(5600, 6240)           # boss arena: the camera locks between these x values
var CHECKPOINTS := [Vector2(80, 300), Vector2(3110, 300)]
var GATE_X := 6330.0                       # chapel gate at the end of the act
var GREMLIN_TRIGGER := 4300.0              # x where the mid-boss gremlin swoops in
var GROUND: Array = []
var LEDGES: Array = []
var PITS: Array = []
var SPAWNERS: Array = []                   # [x0, x1, kind, interval, max alive]
var ITEMS: Array = []                      # placed objects: {type, x, y, scale, contents}
var BLOCKERS: Array = []                   # x of solid props; zombies do not spawn inside them

var player: Player
var cam: Camera2D
var hud: Hud
var time_left := Game.LEVEL_TIME
var _spawn_t := {}
var _shake := 0.0
var _shake_t := 0.0
var _cam_min := 0.0
var _cam_max := LEVEL_END
var _gremlin_spawned := false
var _boss: GrenadierBoss
var _boss_started := false
var _arena_walls: Array[Node] = []
var _ending := false
var _paused_label := false
var entities: Node2D


func _ready() -> void:
	_load_level()
	RenderingServer.set_default_clear_color(Color(0.05, 0.04, 0.1))
	_build_background()
	entities = Node2D.new()
	entities.name = "Entities"
	add_child(entities)
	_build_terrain()

	player = Player.new()
	player.level = entities
	player.position = CHECKPOINTS[Game.checkpoint]
	player.z_index = 1
	entities.add_child(player)
	player.died.connect(_on_player_died)
	_build_props()

	cam = Camera2D.new()
	cam.position = Vector2(maxf(player.position.x, VIEW.x / 2), VIEW.y / 2)
	add_child(cam)
	cam.make_current()

	hud = Hud.new()
	add_child(hud)
	hud.update(time_left)
	_intro()
	Sfx.play_music("level")


func _intro() -> void:
	get_tree().paused = true
	hud.message("ACT 1" if Game.checkpoint == 0 else "READY!", "NO MAN'S GRAVEYARD" if Game.checkpoint == 0 else "")
	await get_tree().create_timer(1.8, true).timeout
	hud.message("")
	get_tree().paused = false


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause") and not _ending:
		get_tree().paused = not get_tree().paused
		hud.message("PAUSE" if get_tree().paused else "", "ESC to resume  -  Q to quit" if get_tree().paused else "")
	if get_tree().paused:
		if Input.is_key_pressed(KEY_Q):
			get_tree().paused = false
			get_tree().change_scene_to_file("res://scenes/menu.tscn")
		return
	if OS.is_debug_build():
		_debug_keys()
	if not player.dead and not _ending:
		time_left -= delta
		if time_left <= 0.0:
			player.die()
		_update_spawners(delta)
		_check_triggers()
	_update_camera(delta)
	hud.update(time_left)


var _dbg_prev := {}


## Debug builds only: F2 = warp 600px forward, F3 = toggle invincibility, F4 = kill the hero.
func _debug_keys() -> void:
	for k in [KEY_F2, KEY_F3, KEY_F4]:
		var down := Input.is_key_pressed(k)
		if down and not _dbg_prev.get(k, false):
			if k == KEY_F2:
				var nx := player.global_position.x + 600.0
				var placed := false
				while not placed and nx < LEVEL_END:
					for g in GROUND:
						if nx >= g[0] + 20 and nx <= g[1] - 20:
							player.global_position = Vector2(nx, g[2] - 40)
							player.velocity = Vector2.ZERO
							cam.position.x = nx
							placed = true
							break
					nx += 50.0
			elif k == KEY_F4:
				player.die()
			else:
				player.god_mode = not player.god_mode
				Effects.popup_text(entities, player.global_position + Vector2(0, -70), "GOD " + ("ON" if player.god_mode else "OFF"))
		_dbg_prev[k] = down


# ------------------------------------------------------------------ camera

func _update_camera(delta: float) -> void:
	var tx := player.global_position.x + player.facing * 30.0
	var lo := _cam_min + VIEW.x / 2
	var hi := _cam_max - VIEW.x / 2
	cam.position.x = clampf(lerpf(cam.position.x, tx, 1.0 - exp(-6.0 * delta)), lo, hi)
	cam.position.y = VIEW.y / 2
	if _shake_t > 0.0:
		_shake_t -= delta
		cam.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	else:
		cam.offset = Vector2.ZERO
	# keep the hero inside the camera's left edge, arcade style
	var left := cam.position.x - VIEW.x / 2 + 10.0
	if player.global_position.x < left:
		player.global_position.x = left


func shake(amount: float, dur: float) -> void:
	_shake = amount
	_shake_t = dur


# ------------------------------------------------------------------ spawning

func _update_spawners(delta: float) -> void:
	var px := player.global_position.x
	for i in SPAWNERS.size():
		var s: Array = SPAWNERS[i]
		if px < s[0] or px > s[1]:
			continue
		_spawn_t[i] = _spawn_t.get(i, 2.0) - delta
		if _spawn_t[i] > 0.0:
			continue
		_spawn_t[i] = s[3] * randf_range(0.8, 1.3)
		var kind: String = s[2]
		var alive := 0
		for e in entities.get_children():
			if (kind == "soldier" and e is ZombieSoldier) or (kind == "kid" and e is ZombieKid):
				alive += 1
		if alive >= s[4]:
			continue
		if kind == "soldier":
			var side := -1.0 if randf() < 0.3 else 1.0
			var x := px + side * randf_range(70, 230)
			var gy := _ground_at(x)
			if gy < 400.0 and x > s[0] - 50 and x < s[1] + 100:
				_spawn(ZombieSoldier.new(), Vector2(x, gy))
		else:
			var x2 := cam.position.x + VIEW.x / 2 + 20.0
			var gy2 := _ground_at(x2)
			if gy2 < 400.0:
				_spawn(ZombieKid.new(), Vector2(x2, gy2))


func _spawn(e: Enemy, pos: Vector2) -> Enemy:
	e.position = pos
	e.player = player
	e.level = self
	entities.add_child(e)
	return e


func _ground_at(x: float) -> float:
	for g in GROUND:
		if x >= g[0] and x <= g[1]:
			# don't spawn inside a tombstone
			for t in BLOCKERS:
				if absf(x - t) < 30:
					return 1000.0
			return g[2]
	return 1000.0


func _check_triggers() -> void:
	var px := player.global_position.x
	if Game.checkpoint == 0 and px > CHECKPOINTS[1].x:
		Game.checkpoint = 1
		Effects.popup_text(entities, Vector2(CHECKPOINTS[1].x, 220), "CHECKPOINT", Color(0.6, 1.0, 0.7))
		Sfx.play("armor")
	if not _gremlin_spawned and px > GREMLIN_TRIGGER:
		_gremlin_spawned = true
		var g := Gremlin.new()
		_spawn(g, Vector2(cam.position.x + VIEW.x / 2 + 40, 80))
		hud.message("", "A GREMLIN SWOOPS DOWN!")
		get_tree().create_timer(1.5).timeout.connect(func(): if not _ending: hud.message(""))
	if not _boss_started and px > ARENA.x + 60:
		_start_boss()


# ------------------------------------------------------------------ boss

func _start_boss() -> void:
	_boss_started = true
	_cam_min = ARENA.x
	_cam_max = ARENA.y
	for x in [ARENA.x, ARENA.y]:
		var w := StaticBody2D.new()
		w.collision_layer = Player.L_WORLD
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(20, 600)
		cs.shape = r
		w.position = Vector2(x + (-10 if x == ARENA.x else 10), 100)
		w.add_child(cs)
		add_child(w)
		_arena_walls.append(w)
	for e in entities.get_children():
		if e is ZombieSoldier or e is ZombieKid or e is Crow or e is Gremlin:
			Effects.puff(entities, e.global_position + Vector2(0, -20))
			e.queue_free()
	Sfx.play_music("boss")
	_boss = GrenadierBoss.new()
	_boss.arena_min = ARENA.x + 50
	_boss.arena_max = ARENA.y - 50
	_spawn(_boss, Vector2(ARENA.y - 80, -120))
	_boss.health_changed.connect(hud.set_boss_hp)
	_boss.defeated.connect(_on_boss_defeated)
	hud.show_boss(true)
	hud.message("WARNING", "DER EISERNE GRENADIER")
	await get_tree().create_timer(2.0).timeout
	hud.message("")
	if is_instance_valid(_boss):
		_boss.activate()


func _on_boss_defeated() -> void:
	hud.show_boss(false)
	Sfx.stop_music()
	for w in _arena_walls:
		w.queue_free()
	_cam_max = LEVEL_END
	# treasure chest drops at the gate
	var chest := Chest.new()
	chest.position = Vector2(ARENA.y - 60, -40)
	entities.add_child(chest)
	chest.opened.connect(_stage_clear)


func _stage_clear() -> void:
	if _ending:
		return
	_ending = true
	var bonus := int(time_left) * 10
	Game.add_score(bonus)
	Sfx.play_music("menu")
	hud.message("STAGE CLEAR!", "TIME BONUS  %d" % bonus)
	await get_tree().create_timer(3.0).timeout
	hud.message("TO BE CONTINUED...", "ACT 2: THE BUNKER OF BONES")
	await get_tree().create_timer(3.5).timeout
	Game.checkpoint = 0
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


# ------------------------------------------------------------------ death

func _on_player_died() -> void:
	Game.lives -= 1
	Game.player_shots = 0
	if Game.lives <= 0:
		_ending = true
		Sfx.stop_music()
		hud.message("GAME OVER", "SCORE  %06d" % Game.score)
		await get_tree().create_timer(4.0).timeout
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
	else:
		get_tree().reload_current_scene()


# ------------------------------------------------------------------ building

func _build_background() -> void:
	var px := Parallax2D.new()
	# Slow scroll: over the whole level the sky travels less than one 1280px tile, and the
	# moons of the two copies sit 896px apart, so two moons can never be on screen together.
	px.scroll_scale = Vector2(0.1, 0.0)
	px.repeat_size = Vector2(1280, 0)
	px.repeat_times = 3
	px.z_index = -20
	# mirrored + normal copy side by side so the repeat has no visible seam
	for i in 2:
		var bg := Sprite2D.new()
		bg.texture = load("res://assets/bg/level1_bg.png")
		bg.centered = false
		bg.scale = Vector2(VIEW.x / bg.texture.get_width(), VIEW.y / bg.texture.get_height())
		bg.position.x = i * VIEW.x
		bg.flip_h = i == 0
		px.add_child(bg)
	add_child(px)
	# drifting ground fog
	var fog := CPUParticles2D.new()
	fog.z_index = -5
	fog.amount = 40
	fog.lifetime = 12.0
	fog.preprocess = 12.0
	fog.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fog.emission_rect_extents = Vector2(LEVEL_END / 2, 30)
	fog.position = Vector2(LEVEL_END / 2, 280)
	fog.direction = Vector2(1, 0)
	fog.spread = 10
	fog.gravity = Vector2.ZERO
	fog.initial_velocity_min = 4
	fog.initial_velocity_max = 12
	fog.scale_amount_min = 30
	fog.scale_amount_max = 60
	fog.color = Color(0.6, 0.65, 0.8, 0.06)
	add_child(fog)


func _build_terrain() -> void:
	var ground_tex: Texture2D = load("res://assets/tiles/ground.png")
	var ledge_tex: Texture2D = load("res://assets/tiles/stone_ledge.png")
	for g in GROUND:
		var x0: float = g[0]
		var x1: float = g[1]
		var top: float = g[2]
		var body := StaticBody2D.new()
		body.collision_layer = Player.L_WORLD
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(x1 - x0, 300)
		cs.shape = r
		cs.position = Vector2((x0 + x1) / 2, top + 150)
		body.add_child(cs)
		add_child(body)
		var fill := ColorRect.new()
		fill.color = Color(0.09, 0.06, 0.05)
		fill.position = Vector2(x0, top + 120)
		fill.size = Vector2(x1 - x0, 200)
		fill.z_index = 2
		add_child(fill)
		var spr := Sprite2D.new()
		spr.texture = ground_tex
		spr.centered = false
		spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		spr.region_enabled = true
		spr.region_rect = Rect2(x0, 0, x1 - x0, ground_tex.get_height())
		spr.position = Vector2(x0, top - 12)
		spr.z_index = 2
		add_child(spr)
		# darker cliff faces
		for edge in [x0, x1 - 4]:
			var face := ColorRect.new()
			face.color = Color(0.04, 0.03, 0.03, 0.85)
			face.position = Vector2(edge, top - 4)
			face.size = Vector2(4, 320)
			face.z_index = 2
			add_child(face)
	for p in PITS:
		var mud := MudPit.new()
		mud.x0 = p[0]
		mud.x1 = p[1]
		mud.z_index = 1
		add_child(mud)
	for l in LEDGES:
		var b := StaticBody2D.new()
		b.collision_layer = Player.L_WORLD
		b.set_meta("thin", true)
		var cs2 := CollisionShape2D.new()
		cs2.one_way_collision = true
		var r2 := RectangleShape2D.new()
		r2.size = Vector2(l[1] - l[0], 14)
		cs2.shape = r2
		cs2.position = Vector2((l[0] + l[1]) / 2.0, l[2] + 7)
		b.add_child(cs2)
		add_child(b)
		var s2 := Sprite2D.new()
		s2.texture = ledge_tex
		s2.centered = false
		s2.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		s2.region_enabled = true
		s2.region_rect = Rect2(0, 0, l[1] - l[0], 30)
		s2.position = Vector2(l[0], l[2] - 6)
		s2.z_index = -1
		add_child(s2)
	# end wall
	var wall := StaticBody2D.new()
	var wcs := CollisionShape2D.new()
	var wr := RectangleShape2D.new()
	wr.size = Vector2(20, 800)
	wcs.shape = wr
	wall.position = Vector2(LEVEL_END + 10, 0)
	wall.add_child(wcs)
	add_child(wall)


## Solid prop (tombstone, sandbags): stands on the ground at x, sprite bottom at `bottom`.
func _solid_prop(tex_name: String, x: float, bottom: float, scale_f: float, box: Vector2) -> void:
	var top := _ground_top(x)
	var b := StaticBody2D.new()
	b.collision_layer = Player.L_WORLD
	b.position = Vector2(x, top)
	var tex: Texture2D = load("res://assets/sprites/%s.png" % tex_name)
	var s := Sprite2D.new()
	s.texture = tex
	s.scale = Vector2(scale_f, scale_f)
	s.position.y = bottom - top - tex.get_height() * scale_f / 2
	b.add_child(s)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = box
	cs.shape = r
	cs.position.y = -box.y / 2
	b.add_child(cs)
	b.z_index = 1
	add_child(b)


## Scenery sprite whose bottom edge sits at `bottom`.
func _prop(tex_name: String, x: float, bottom: float, scale_f: float, z := -1) -> Sprite2D:
	var tex: Texture2D = load("res://assets/sprites/%s.png" % tex_name)
	var s := Sprite2D.new()
	s.texture = tex
	s.scale = Vector2(scale_f, scale_f)
	s.position = Vector2(x, bottom - tex.get_height() * scale_f / 2)
	s.z_index = z
	add_child(s)
	return s


func _load_level() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEVEL_FILE))
	if not data is Dictionary:
		push_error("Could not load level file " + LEVEL_FILE)
		return
	LEVEL_END = float(data.get("length", LEVEL_END))
	var start: Array = data.get("player_start", [80.0, 300.0])
	var checkpoint: Array = data.get("checkpoint", [3110.0, 300.0])
	CHECKPOINTS = [Vector2(start[0], start[1]), Vector2(checkpoint[0], checkpoint[1])]
	var arena: Array = data.get("arena", [ARENA.x, ARENA.y])
	ARENA = Vector2(arena[0], arena[1])
	GATE_X = float(data.get("chapel_gate", GATE_X))
	GREMLIN_TRIGGER = float(data.get("gremlin_trigger", GREMLIN_TRIGGER))
	GROUND = data.get("ground", [])
	LEDGES = data.get("ledges", [])
	PITS = data.get("pits", [])
	SPAWNERS = data.get("spawners", [])
	ITEMS = data.get("items", [])
	BLOCKERS = []
	for it in ITEMS:
		if it["type"] == "tombstone" or it["type"] == "sandbags":
			BLOCKERS.append(it["x"])


func _ground_top(x: float) -> float:
	for g in GROUND:
		if x >= g[0] and x <= g[1]:
			return g[2]
	return 300.0


func _build_props() -> void:
	for it in ITEMS:
		var type: String = it["type"]
		var x: float = it["x"]
		var y: float = it["y"]
		var sc: float = it.get("scale", 1.0)
		match type:
			"tombstone":
				_solid_prop("pr_tombstone", x, y, sc, Vector2(36, 36))
			"sandbags":
				_solid_prop("pr_sandbags", x, y, sc, Vector2(50, 34))
			"wire":
				var spr := _prop("pr_wire", x, y, sc, 1)
				var hz := Hazard.new()
				hz.position = Vector2(x, _ground_top(x) - 16)
				hz.size = Vector2(44, 26)
				add_child(hz)
				spr.z_index = 1
			"crow":
				_spawn(Crow.new(), Vector2(x, y))
			"plant":
				_spawn(TrenchPlant.new(), Vector2(x, y))
			"urn":
				var urn := Urn.new()
				urn.contents = it.get("contents", "")
				_spawn(urn, Vector2(x, y))
			"soldier":
				_spawn(ZombieSoldier.new(), Vector2(x, y))
			"kid":
				_spawn(ZombieKid.new(), Vector2(x, y))
			_:
				# scenery: tree, skulls, sign, barrel, cross, angel (checkpoint statue)
				var prop := _prop("pr_" + type, x, y, sc)
				if type == "angel":
					prop.modulate = Color(0.85, 0.95, 1.0)
	# chapel gate at the end of the act
	var gate := ChapelGate.new()
	gate.position = Vector2(GATE_X, 300)
	gate.z_index = -2
	add_child(gate)