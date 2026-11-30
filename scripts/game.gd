extends Node
## Global game state for Bosh'n Munchkins (autoload "Game").

const SAVE_PATH := "user://save.cfg"
const START_LIVES := 3
const LEVEL_TIME := 180.0

var score := 0
var hi_score := 10000
var lives := START_LIVES
var weapon := "spear"
var checkpoint := 0          # 0 = level start, 1 = mid-level angel statue
var level_file := "res://levels/act1_graveyard.json"   # level played by level1.tscn
var player_shots := 0        # live player projectiles (max 3 on screen)
var touch_controls := false  # on-screen buttons; the menu option, on by default on mobile

var _frame_cache := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()


func new_game() -> void:
	score = 0
	lives = START_LIVES
	weapon = "spear"
	checkpoint = 0
	player_shots = 0


func add_score(n: int) -> void:
	score += n
	if score > hi_score:
		hi_score = score
		_save()


func set_touch_controls(on: bool) -> void:
	touch_controls = on
	_save()


func _load() -> void:
	touch_controls = TouchControls.is_mobile()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		hi_score = int(cfg.get_value("scores", "hi", hi_score))
		touch_controls = bool(cfg.get_value("settings", "touch_controls", touch_controls))


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("scores", "hi", hi_score)
	cfg.set_value("settings", "touch_controls", touch_controls)
	cfg.save(SAVE_PATH)


## Builds SpriteFrames with one animation per entry.
## Each entry: name -> {"tex": path, "frames": n (horizontal strip), "fps": f, "loop": bool}
## If "sheet" is given and the file exists it is used, otherwise "tex" (single frame).
func make_frames(key: String, anims: Dictionary) -> SpriteFrames:
	if _frame_cache.has(key):
		return _frame_cache[key]
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim_name in anims:
		var a: Dictionary = anims[anim_name]
		sf.add_animation(anim_name)
		sf.set_animation_loop(anim_name, a.get("loop", true))
		sf.set_animation_speed(anim_name, a.get("fps", 8))
		var path: String = a["tex"]
		var n := 1
		if a.has("sheet") and ResourceLoader.exists(a["sheet"]):
			path = a["sheet"]
			n = a.get("frames", 1)
		var tex: Texture2D = load(path)
		var fw := tex.get_width() / n
		for i in n:
			if n == 1:
				sf.add_frame(anim_name, tex)
			else:
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(i * fw, 0, fw, tex.get_height())
				sf.add_frame(anim_name, at)
	_frame_cache[key] = sf
	return sf


func has_sheet(path: String) -> bool:
	return ResourceLoader.exists(path)
