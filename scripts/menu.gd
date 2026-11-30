extends Control
## Title screen: SpriteLab title logo over a haunted battlefield, menu, top score,
## and a little parade of the hero being chased by the undead along the bottom.

var ITEMS := ["START GAME", "LEVEL", "ON-SCREEN CONTROLS", "CONTROLS", "QUIT"]
const LEVEL_ITEM := 1
const TOUCH_ITEM := 2
const CONTROLS_ITEM := 3
const QUIT_ITEM := 4
const LEVELS_DIR := "res://levels"

var level_paths: Array[String] = []   # every level file in res://levels, sorted
var level_index := 0

var sel := 0
var item_labels: Array[Label] = []
var cursor: Sprite2D
var controls_panel: Panel
var touch_pad: TouchControls
var press_l: Label
var started := false
var _t := 0.0
var parade: Array[Dictionary] = []
var logo: TextureRect


func _ready() -> void:
	_find_levels()
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Sfx.play_music("menu")

	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/menu_bg.png")
	bg.size = Vector2(640, 360)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.25)
	shade.size = Vector2(640, 360)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE  # taps must reach the menu itself
	add_child(shade)

	# title logo (generated with SpriteLab), framed like an old cabinet marquee
	var frame := Panel.new()
	frame.position = Vector2(76, 10)
	frame.size = Vector2(488, 186)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0)
	sb.border_color = Color(0.55, 0.08, 0.08)
	sb.set_border_width_all(3)
	sb.shadow_color = Color(0.8, 0.1, 0.05, 0.35)
	sb.shadow_size = 10
	frame.add_theme_stylebox_override("panel", sb)
	add_child(frame)
	logo = TextureRect.new()
	logo.texture = load("res://assets/ui/title_logo.png")
	logo.position = Vector2(80, 14)
	logo.size = Vector2(480, 178)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	logo.clip_contents = true
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)

	var tag := _label("A GHOULISH ARCADE ADVENTURE", Vector2(0, 200), 10, Color(0.75, 0.8, 0.9))

	press_l = _label("TAP TO START" if _is_touch_device() else "PRESS ENTER", Vector2(0, 236), 16, Color(1, 0.85, 0.3))
	for i in ITEMS.size():
		var l := _label(ITEMS[i], Vector2(0, 216 + i * 17), 14, Color.WHITE)
		l.visible = false
		item_labels.append(l)
	_update_level_label()
	_update_touch_label()
	cursor = Sprite2D.new()
	cursor.texture = load("res://assets/sprites/pk_spear.png")
	cursor.scale = Vector2(0.32, 0.32)
	cursor.rotation = PI * 0.25
	cursor.visible = false
	add_child(cursor)

	_label("TOP  %06d" % Game.hi_score, Vector2(0, 310), 10, Color(0.9, 0.9, 0.6))
	_label("(C) 2026  BOSH'N MUNCHKINS TEAM", Vector2(0, 344), 8, Color(0.6, 0.6, 0.7))
	_build_controls_panel()
	_build_parade()
	# on-screen buttons, so a phone can navigate this menu too (no JUMP-to-pause button here)
	touch_pad = TouchControls.new()
	touch_pad.show_pause = false
	touch_pad.set_enabled(Game.touch_controls)
	touch_pad.action_pressed.connect(_unhandled_input)
	add_child(touch_pad)


## Lists the level files so the menu can offer them. The title is the part of the level's name before ":".
func _find_levels() -> void:
	var dir := DirAccess.open(LEVELS_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with(".json"):
			level_paths.append(LEVELS_DIR + "/" + f)
	level_paths.sort()
	# start on the first level, act 1
	level_index = 0


func _level_title(path: String) -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var name := path.get_file().get_basename()
	if data is Dictionary:
		name = str(data.get("name", name))
	return name.split(":", true, 1)[0].strip_edges().to_upper()


func _update_level_label() -> void:
	if level_paths.is_empty():
		item_labels[LEVEL_ITEM].text = "LEVEL:  NONE FOUND"
		return
	item_labels[LEVEL_ITEM].text = "LEVEL:  < %s >" % _level_title(level_paths[level_index])


func _cycle_level(step: int) -> void:
	if level_paths.is_empty():
		return
	level_index = posmod(level_index + step, level_paths.size())
	_update_level_label()
	Sfx.play("select")


func _update_touch_label() -> void:
	item_labels[TOUCH_ITEM].text = "[X] ON-SCREEN CONTROLS" if Game.touch_controls else "[  ] ON-SCREEN CONTROLS"


func _toggle_touch_controls() -> void:
	Game.set_touch_controls(not Game.touch_controls)
	touch_pad.set_enabled(Game.touch_controls)
	_update_touch_label()
	Sfx.play("select")


func _label(text: String, pos: Vector2, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(640, size + 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	add_child(l)
	return l


func _build_controls_panel() -> void:
	controls_panel = Panel.new()
	controls_panel.position = Vector2(130, 30)
	controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_panel.size = Vector2(380, 300)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.08, 0.95)
	sb.border_color = Color(0.85, 0.7, 0.3)
	sb.set_border_width_all(2)
	controls_panel.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.position = Vector2(20, 14)
	l.size = Vector2(340, 276)
	l.add_theme_font_size_override("font_size", 11)
	l.text = """CONTROLS

MOVE ............ ARROWS / A D
CROUCH .......... DOWN / S
JUMP ............ Z / SPACE / K
THROW ........... X / J / CTRL
PAUSE ........... ESC

One hit knocks your armor off.
Two hits and you're bones!
Find armor in urns to suit up again.
Jumps are committed - look before you leap.

PRESS ENTER TO RETURN"""
	controls_panel.add_child(l)
	controls_panel.visible = false
	add_child(controls_panel)


func _build_parade() -> void:
	var who := [
		["res://assets/sprites/hero_armor.png", 0.0, false, 60.0],
		["res://assets/sprites/zombie_kid.png", -70.0, true, 60.0],
		["res://assets/sprites/zombie_soldier.png", -130.0, true, 60.0],
		["res://assets/sprites/zombie_soldier.png", -190.0, true, 60.0],
		["res://assets/sprites/crow.png", -100.0, true, 60.0],
	]
	for w in who:
		var s := Sprite2D.new()
		s.texture = load(w[0])
		s.flip_h = w[2]
		s.scale = Vector2(0.6, 0.6)
		add_child(s)
		parade.append({"node": s, "off": w[1], "speed": w[3], "fly": w[0].ends_with("crow.png")})


func _process(delta: float) -> void:
	_t += delta
	press_l.visible = not started and int(_t * 2.5) % 2 == 0
	# parade along the bottom
	var base_x := fmod(_t * 60.0, 900.0) - 100.0
	for p in parade:
		var s: Sprite2D = p["node"]
		s.position.x = base_x + p["off"]
		var y := 330.0 - s.texture.get_height() * 0.3
		if p["fly"]:
			y = 290.0 + sin(_t * 4.0) * 8.0
			s.scale.y = 0.6 * (0.7 + absf(sin(_t * 12.0)) * 0.3)
		else:
			y -= absf(sin(_t * 9.0 + p["off"])) * 3.0
		s.position.y = y
	if started:
		for i in item_labels.size():
			item_labels[i].add_theme_color_override("font_color", Color(1, 0.85, 0.3) if i == sel else Color(0.85, 0.85, 0.9))
		var l := item_labels[sel]
		var text_w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		cursor.position = Vector2(320 - text_w / 2 - 22 + sin(_t * 8.0) * 3.0, l.position.y + 10)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if controls_panel.visible:
		if event.is_action("ui_accept") or event.is_action("pause") or event.is_action("fire"):
			controls_panel.visible = false
			Sfx.play("select")
		return
	if not started:
		if event.is_action("ui_accept") or event.is_action("jump") or event.is_action("fire"):
			_start_menu()
		return
	if sel == LEVEL_ITEM and (event.is_action("ui_left") or event.is_action("move_left")):
		_cycle_level(-1)
	elif sel == LEVEL_ITEM and (event.is_action("ui_right") or event.is_action("move_right")):
		_cycle_level(1)
	elif sel == TOUCH_ITEM and (event.is_action("ui_left") or event.is_action("move_left") or event.is_action("ui_right") or event.is_action("move_right")):
		_toggle_touch_controls()
	elif event.is_action("ui_up") or event.is_action("move_up"):
		sel = (sel + ITEMS.size() - 1) % ITEMS.size()
		Sfx.play("select")
	elif event.is_action("ui_down") or event.is_action("crouch"):
		sel = (sel + 1) % ITEMS.size()
		Sfx.play("select")
	elif event.is_action("ui_accept") or event.is_action("jump") or event.is_action("fire"):
		_activate_selected()


func _start_menu() -> void:
	started = true
	press_l.visible = false
	for l in item_labels:
		l.visible = true
	cursor.visible = true
	Sfx.play("select")


func _activate_selected() -> void:
	Sfx.play("armor")
	match sel:
		0:
			if not level_paths.is_empty():
				Game.level_file = level_paths[level_index]
			Game.new_game()
			get_tree().change_scene_to_file("res://scenes/level1.tscn")
		LEVEL_ITEM:
			_cycle_level(1)
		TOUCH_ITEM:
			_toggle_touch_controls()
		CONTROLS_ITEM:
			controls_panel.visible = true
		QUIT_ITEM:
			get_tree().quit()


## Touch screens: tap PRESS ENTER to start, and tap a menu entry to select and use it.
## Taps only count on a touch device; with a mouse on desktop the keyboard is still the way in.
func _gui_input(event: InputEvent) -> void:
	# a click that Godot made from a finger always counts, whatever the device reports about itself
	if event.device != InputEvent.DEVICE_ID_EMULATION and not _is_touch_device():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_tap(event.position)
		accept_event()


func _is_touch_device() -> bool:
	return DisplayServer.is_touchscreen_available() or TouchControls.is_mobile()


func _tap(p: Vector2) -> void:
	if controls_panel.visible:
		controls_panel.visible = false
		Sfx.play("select")
		return
	if not started:
		# anywhere on the screen counts: the prompt blinks, so its own text is not a reliable target
		_start_menu()
		return
	for i in item_labels.size():
		if _label_hit(item_labels[i], p):
			sel = i
			Sfx.play("select")
			_activate_selected()
			return


## True when the point is on the text of a visible menu label (the label itself spans the whole width).
func _label_hit(l: Label, p: Vector2) -> bool:
	if not l.is_visible_in_tree():
		return false
	var font_size := l.get_theme_font_size("font_size")
	var text_w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var hit := Rect2(320.0 - text_w / 2.0 - 10.0, l.position.y, text_w + 20.0, l.size.y)
	return hit.has_point(p)
