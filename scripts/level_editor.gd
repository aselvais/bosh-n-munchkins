extends Control
## Level editor for Bosh'n Munchkins. Open scenes/level_editor.tscn and press F6 in Godot.
##
## Levels are saved as JSON in res://levels/. All coordinates are game pixels
## (the play screen is 640x360). The element catalogue (what can be placed, and the
## terrain styles) lives in scripts/level_catalog.gd. Level file layout:
##   ground            [x0, x1, top_y, style]
##   ledges            [x0, x1, top_y, style]
##   slopes            [x0, y0, x1, y1, style]     top surface runs from (x0,y0) to (x1,y1)
##   pits              [x0, x1]                    mud gaps
##   spawners          [x0, x1, kind, interval_seconds, max_alive]   kind: "soldier" or "kid"
##   items             {type, x, y, scale, flip, contents}   x, y = bottom centre of the sprite
##   player_start      [x, y]
##   length            end of the level
## Other keys (checkpoint, arena, chapel_gate, gremlin_trigger) are kept as they are.

const Catalog := preload("res://scripts/level_catalog.gd")

const FORMAT_VERSION := 1
const LEVELS_DIR := "res://levels"
const DEFAULT_LEVEL := "res://levels/act1_graveyard.json"
const WINDOW_SIZE := Vector2i(1360, 800)
const SCREEN_H := 360.0
const MIN_SPAN := 16.0         # ranges shorter than this are not created (stray clicks)
const SNAP_TO_GROUND := 24.0   # point objects jump onto ground this close below them
const HISTORY_MAX := 200
const MIN_ZOOM := 0.05
const MAX_ZOOM := 4.0
const FIT_CENTER_Y := 250.0    # world y at the vertical centre of "Fit level"
const PIT_TOP := 300.0
const SPAWN_BAND_Y := 326.0
const BG_TEX := "res://assets/bg/level1_bg.png"
const HERO_TEX := "res://assets/sprites/hero_armor.png"
const CONTENTS := ["", "armor", "dagger", "torch", "spear", "moneybag", "crown"]

const POINT_TYPES := Catalog.POINT_TYPES
const RANGE_TYPES := Catalog.RANGE_TYPES
const GROUND_FILL := Catalog.GROUND_FILL
const SLOPE_TOP := Catalog.SLOPE_TOP
const SLOPE_DEPTH := Catalog.SLOPE_DEPTH

## Palette layout: [section title, [tool ids]]
const PALETTE := [
	["Terrain (drag to draw)", ["ground", "ground_dark", "ground_sand", "ledge", "ledge_mossy", "ledge_wood", "slope", "slope_dark", "pit"]],
	["Spawn zones (drag to draw)", ["spawner_soldier", "spawner_kid"]],
	["Enemies", ["soldier", "kid", "crow", "plant"]],
	["Props", ["tombstone", "tombstone_b", "headstone", "gravestone_skull", "grave_slab", "grave_cross_rotten", "sandbags", "sandbags_b", "stone_block", "crate", "coffin", "wire", "cross", "cross_b", "skulls", "skulls_b", "bone_pile", "barrel", "barrel_b", "cart_wheel", "broken_pillar", "sign", "sign_b"]],
	["Scenery", ["tree", "tree_b", "tree_c", "dead_shrub", "stump", "iron_fence", "broken_fence", "gothic_arch", "gargoyle", "lamp_post", "candle_plinth", "gibbet", "angel"]],
	["Items", ["urn"]],
	["Other", ["start"]],
]

var level: Dictionary = {}
var current_tool := "select"
var sel: Dictionary = {}
var zoom := 1.5
var offset := Vector2(30, 30)
var snap_on := true
var grid := 8.0

var _history: Array = []
var _path := ""
var _dirty := false
var _msg := ""
var _mode := ""                     # "", "move", "range", "pan"
var _mouse_world := Vector2.ZERO
var _hover := false
var _grab := Vector2.ZERO
var _move_start := Vector2.ZERO
var _range_start := Vector2.ZERO
var _range_end := Vector2.ZERO
var _pan_mouse := Vector2.ZERO
var _pan_offset := Vector2.ZERO
var _tex_cache := {}
var _saved_scale_mode: int = Window.CONTENT_SCALE_MODE_VIEWPORT
var _auto_fit := true               # re-fit on resize until the user zooms or pans

var _canvas: Control
var _tool_group: ButtonGroup
var _name_edit: LineEdit
var _length_spin: SpinBox
var _grid_spin: SpinBox
var _snap_check: CheckBox
var _status: Label
var _info: Label
var _pos_box: GridContainer
var _x_spin: SpinBox
var _y_spin: SpinBox
var _urn_box: VBoxContainer
var _contents: OptionButton
var _delete_btn: Button
var _undo_btn: Button
var _open_dialog: FileDialog
var _save_dialog: FileDialog
var _hscroll: HScrollBar
var _vscroll: VScrollBar


func _ready() -> void:
	# The game window uses a fixed 640x360 stretched viewport. The editor needs real pixels.
	var win := get_window()
	_saved_scale_mode = win.content_scale_mode
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	win.size = WINDOW_SIZE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LEVELS_DIR))
	level = _blank_level()
	_build_ui()
	_refresh_all()
	if FileAccess.file_exists(DEFAULT_LEVEL):
		_open_file(DEFAULT_LEVEL)
		_history.clear()
		_dirty = false
	call_deferred("_fit_view")


func _exit_tree() -> void:
	get_window().content_scale_mode = _saved_scale_mode


# ------------------------------------------------------------------ data

func _blank_level() -> Dictionary:
	return {
		"format": FORMAT_VERSION,
		"name": "Untitled",
		"length": 6400.0,
		"player_start": [80.0, 300.0],
		"ground": [[0.0, 6400.0, 300.0, "dirt"]],
		"ledges": [],
		"slopes": [],
		"pits": [],
		"spawners": [],
		"items": [],
	}


## Builds a clean level from parsed JSON. Unknown keys are kept so saving never drops them.
func _normalize(data: Dictionary) -> Dictionary:
	var out := _blank_level()
	for key in data:
		out[key] = data[key]
	out["name"] = str(data.get("name", out["name"]))
	out["length"] = float(data.get("length", out["length"]))
	var ps: Array = data.get("player_start", out["player_start"])
	if ps.size() >= 2:
		out["player_start"] = [float(ps[0]), float(ps[1])]
	for key in ["ground", "ledges", "slopes", "pits", "spawners"]:
		if data.get(key) is Array:
			out[key] = data[key]
	if data.get("items") is Array:
		var items: Array = []
		for it in data["items"]:
			if it is Dictionary and POINT_TYPES.has(it.get("type", "")):
				var item := {
					"type": it["type"],
					"x": float(it.get("x", 0.0)),
					"y": float(it.get("y", 0.0)),
					"contents": str(it.get("contents", "")),
				}
				if it.has("scale"):
					item["scale"] = float(it["scale"])
				if it.has("flip"):
					item["flip"] = bool(it["flip"])
				items.append(item)
		out["items"] = items
	return out


func _push_undo() -> void:
	_history.append(level.duplicate(true))
	if _history.size() > HISTORY_MAX:
		_history.pop_front()
	_dirty = true


func _undo() -> void:
	if _history.is_empty():
		return
	level = _history.pop_back()
	sel = {}
	_mode = ""
	_dirty = true
	_msg = "Undid last change"
	_refresh_all()


func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path)
	return _tex_cache[path]


# ------------------------------------------------------------------ UI

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var bar := HBoxContainer.new()
	root.add_child(bar)
	bar.add_child(_button("New", _on_new))
	bar.add_child(_button("Open...", _on_open))
	bar.add_child(_button("Save", _on_save))
	bar.add_child(_button("Save As...", _on_save_as))
	_undo_btn = _button("Undo", _undo)
	bar.add_child(_undo_btn)
	bar.add_child(_button("Zoom -", func() -> void: _zoom_at(_canvas.size / 2.0, 1.0 / 1.25)))
	bar.add_child(_button("Fit level", _fit_view))
	bar.add_child(_button("Zoom +", func() -> void: _zoom_at(_canvas.size / 2.0, 1.25)))
	bar.add_child(_label("   Name"))
	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size.x = 220
	_name_edit.text_changed.connect(_on_name_changed)
	bar.add_child(_name_edit)
	bar.add_child(_label("   Length"))
	_length_spin = _spin(640, 20000, 8)
	_length_spin.value_changed.connect(_on_length_changed)
	bar.add_child(_length_spin)
	_snap_check = CheckBox.new()
	_snap_check.text = "Snap"
	_snap_check.button_pressed = snap_on
	_snap_check.toggled.connect(_on_snap_toggled)
	bar.add_child(_snap_check)
	bar.add_child(_label("Grid"))
	_grid_spin = _spin(1, 64, 1)
	_grid_spin.value = grid
	_grid_spin.value_changed.connect(_on_grid_changed)
	bar.add_child(_grid_spin)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	body.add_child(_build_palette())

	_canvas = Control.new()
	_canvas.clip_contents = true
	_canvas.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # slopes tile the ground texture
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_on_canvas_input)
	_canvas.mouse_entered.connect(func() -> void: _hover = true; _canvas.queue_redraw())
	_canvas.mouse_exited.connect(func() -> void: _hover = false; _canvas.queue_redraw())
	_canvas.set_drag_forwarding(Callable(), _can_drop_palette, _drop_palette)

	# canvas with a vertical and horizontal scrollbar (they show and move the visible world area)
	var view := GridContainer.new()
	view.columns = 2
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.add_child(_canvas)
	_vscroll = VScrollBar.new()
	_vscroll.value_changed.connect(_on_vscroll)
	view.add_child(_vscroll)
	_hscroll = HScrollBar.new()
	_hscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hscroll.value_changed.connect(_on_hscroll)
	view.add_child(_hscroll)
	view.add_child(Control.new())
	body.add_child(view)
	_canvas.resized.connect(_on_canvas_resized)

	body.add_child(_build_properties())

	_status = Label.new()
	root.add_child(_status)

	_open_dialog = _make_dialog(FileDialog.FILE_MODE_OPEN_FILE, _open_file)
	_save_dialog = _make_dialog(FileDialog.FILE_MODE_SAVE_FILE, _write)


func _make_dialog(mode: FileDialog.FileMode, on_file: Callable) -> FileDialog:
	var d := FileDialog.new()
	d.file_mode = mode
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(["*.json ; Level files"])
	d.file_selected.connect(on_file)
	add_child(d)
	return d


func _build_palette() -> Control:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(200, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.get_v_scroll_bar().custom_minimum_size.x = 16
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)

	_tool_group = ButtonGroup.new()
	col.add_child(_section("Tools"))
	col.add_child(_tool_button("select"))
	for section in PALETTE:
		# category header: click to collapse or expand its elements (collapsed by default)
		var header := Button.new()
		header.flat = true
		header.alignment = HORIZONTAL_ALIGNMENT_LEFT
		header.clip_text = true
		header.text = "[+] " + section[0]
		header.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
		var body := VBoxContainer.new()
		body.visible = false
		header.pressed.connect(_toggle_section.bind(body, header, section[0]))
		col.add_child(header)
		col.add_child(body)
		for id in section[1]:
			body.add_child(_tool_button(id))

	var help := Label.new()
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.text = "Drag an object from here onto the canvas, or pick a tool and click.\n\nRight-click deletes.\nMiddle-drag pans, wheel zooms.\nCtrl+Z undo, Ctrl+S save, Del deletes the selection."
	col.add_child(help)
	return scroll


func _build_properties() -> Control:
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(220, 0)
	panel.add_child(_section("Selected"))
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_info)

	_pos_box = GridContainer.new()
	_pos_box.columns = 2
	panel.add_child(_pos_box)
	_pos_box.add_child(_label("X"))
	_x_spin = _spin(-100000, 100000, 1)
	_x_spin.value_changed.connect(_on_pos_changed)
	_pos_box.add_child(_x_spin)
	_pos_box.add_child(_label("Y"))
	_y_spin = _spin(-100000, 100000, 1)
	_y_spin.value_changed.connect(_on_pos_changed)
	_pos_box.add_child(_y_spin)

	_urn_box = VBoxContainer.new()
	panel.add_child(_urn_box)
	_urn_box.add_child(_label("Urn contents"))
	_contents = OptionButton.new()
	for c in CONTENTS:
		_contents.add_item(c if c != "" else "(nothing)")
	_contents.item_selected.connect(_on_contents_selected)
	_urn_box.add_child(_contents)

	_delete_btn = _button("Delete selected", _delete_selected)
	panel.add_child(_delete_btn)
	return panel


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	return b


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
	l.add_theme_font_size_override("font_size", 13)
	return l


func _spin(lo: float, hi: float, step: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size.x = 90
	return s


func _toggle_section(body: Control, header: Button, title: String) -> void:
	body.visible = not body.visible
	header.text = ("[-] " if body.visible else "[+] ") + title


## One palette entry: the element's graphic on top, its name underneath.
func _tool_button(id: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _tool_group
	b.button_pressed = id == current_tool
	b.custom_minimum_size.y = 92
	b.pressed.connect(_set_tool.bind(id))
	if POINT_TYPES.has(id) or id == "start":
		b.set_drag_forwarding(_palette_drag.bind(id, b), Callable(), Callable())

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	box.add_child(_icon_for(id))
	var name_label := Label.new()
	name_label.text = _label_for(id) + (" - drag" if RANGE_TYPES.has(id) else "")
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)
	return b


## Graphic for a palette entry: the real sprite or tile, else a colour swatch.
func _icon_for(id: String) -> Control:
	if POINT_TYPES.has(id):
		var def: Dictionary = POINT_TYPES[id]
		var pic := _icon_texture(def["tex"], def.get("tint", Color.WHITE))
		pic.flip_h = def.get("flip", false)
		return pic
	if id == "start":
		return _icon_texture(HERO_TEX, Color.WHITE)
	if RANGE_TYPES.has(id):
		var t: Dictionary = RANGE_TYPES[id]
		if t["cat"] == "ground" or t["cat"] == "ledges":
			var tex_path: String = Catalog.GROUND_TEX if t["cat"] == "ground" else Catalog.LEDGE_TEX
			return _icon_texture(tex_path, Catalog.style_tint(t["style"]))
	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(0, 60)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match id:
		"slope", "slope_dark":
			swatch.color = SLOPE_TOP
		"pit":
			swatch.color = Color(0.22, 0.15, 0.05)
		"spawner_soldier":
			swatch.color = Color(0.8, 0.2, 0.2, 0.6)
		"spawner_kid":
			swatch.color = Color(0.2, 0.7, 0.9, 0.6)
		_:
			swatch.color = Color(0.5, 0.5, 0.5, 0.4)
	return swatch


func _icon_texture(path: String, tint: Color) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = _tex(path)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.modulate = tint
	pic.custom_minimum_size = Vector2(0, 60)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


func _palette_drag(_at: Vector2, id: String, btn: Button) -> Variant:
	var preview := Label.new()
	preview.text = "  " + _label_for(id) + "  "
	btn.set_drag_preview(preview)
	return {"palette": id}


func _can_drop_palette(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("palette")


func _drop_palette(at: Vector2, data: Variant) -> void:
	var id: String = data["palette"]
	var w := _to_world(at)
	if id == "start":
		_push_undo()
		_set_start(w)
	else:
		_place_point(id, w)
	_refresh_all()


func _label_for(id: String) -> String:
	if id == "select":
		return "Select / move"
	if id == "start":
		return "Player start"
	if POINT_TYPES.has(id):
		return POINT_TYPES[id]["label"]
	if RANGE_TYPES.has(id):
		return RANGE_TYPES[id]["label"]
	return id


func _set_tool(id: String) -> void:
	current_tool = id
	_mode = ""
	_msg = "Tool: " + _label_for(id)
	_update_status()
	_canvas.queue_redraw()


# ------------------------------------------------------------------ refresh

func _refresh_all() -> void:
	_name_edit.text = level["name"]
	_length_spin.set_value_no_signal(level["length"])
	_undo_btn.disabled = _history.is_empty()
	_refresh_props()
	_canvas.queue_redraw()
	_sync_scrollbars()


func _refresh_props() -> void:
	var cat: String = sel.get("cat", "")
	var has_pos := cat == "items" or cat == "start"
	var is_urn := false
	var text := "Nothing selected.\nClick an object to select it."
	if cat == "items":
		var it: Dictionary = level["items"][sel["index"]]
		text = _label_for(it["type"])
		is_urn = it["type"] == "urn"
		_contents.select(maxi(CONTENTS.find(it.get("contents", "")), 0))
	elif cat == "start":
		text = "Player start"
	elif cat != "":
		text = _describe_range(sel)
	if has_pos:
		var p := _sel_pos()
		_x_spin.set_value_no_signal(p.x)
		_y_spin.set_value_no_signal(p.y)
	_info.text = text
	_pos_box.visible = has_pos
	_urn_box.visible = is_urn
	_delete_btn.disabled = cat == "" or cat == "start"


func _describe_range(s: Dictionary) -> String:
	var row: Array = level[s["cat"]][s["index"]]
	match s["cat"]:
		"ground", "ledges":
			var name := "Ground" if s["cat"] == "ground" else "Stone ledge"
			return "%s (%s)\n%d to %d\ntop y %d" % [name, _style_of(row), int(row[0]), int(row[1]), int(row[2])]
		"slopes":
			return "Slope (%s)\nx %d to %d\ny %d to %d" % [_style_of(row), int(row[0]), int(row[2]), int(row[1]), int(row[3])]
		"pits":
			return "Mud pit\n%d to %d" % [int(row[0]), int(row[1])]
		_:
			return "%s zone\n%d to %d\nevery %.1fs, max %d" % [row[2], int(row[0]), int(row[1]), float(row[3]), int(row[4])]


## Terrain rows end with their style name; older rows have none and are plain dirt.
func _style_of(row: Array) -> String:
	return str(row[-1]) if row.size() > 0 and row[-1] is String else "dirt"


func _update_status() -> void:
	var count: int = level["items"].size() + level["ground"].size() + level["ledges"].size() \
		+ level["slopes"].size() + level["pits"].size() + level["spawners"].size()
	var file := _path.get_file() if _path != "" else "not saved yet"
	_status.text = "Tool: %s    Zoom: %d%%    Cursor: %d, %d    Objects: %d    File: %s%s    %s" % [
		_label_for(current_tool), roundi(zoom * 100.0), int(_mouse_world.x), int(_mouse_world.y), count,
		file, " *" if _dirty else "", _msg]


# ------------------------------------------------------------------ view

func _to_world(p: Vector2) -> Vector2:
	return (p - offset) / zoom


func _zoom_at(p: Vector2, factor: float) -> void:
	_auto_fit = false
	var before := _to_world(p)
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	offset = p - before * zoom
	_sync_scrollbars()


func _on_canvas_resized() -> void:
	if _auto_fit:
		_fit_view()
	else:
		_sync_scrollbars()


## Zooms so the whole level (plus a margin) is visible and centres it.
func _fit_view() -> void:
	var csize := _canvas.size
	if csize.x < 10.0 or csize.y < 10.0:
		return
	_auto_fit = true
	var length := float(level["length"])
	zoom = clampf(csize.x / (length + 160.0), MIN_ZOOM, MAX_ZOOM)
	offset = Vector2((csize.x - length * zoom) / 2.0, csize.y / 2.0 - FIT_CENTER_Y * zoom)
	_sync_scrollbars()
	_canvas.queue_redraw()


## Keeps the scrollbars in step with the view. Their values are world coordinates of the
## canvas's top-left corner.
func _sync_scrollbars() -> void:
	if _hscroll == null or _canvas == null:
		return
	var wmin := _to_world(Vector2.ZERO)
	var page_x := _canvas.size.x / zoom
	var page_y := _canvas.size.y / zoom
	# changing the bounds makes a Range emit value_changed; that must not move the view
	_hscroll.set_block_signals(true)
	_hscroll.min_value = -200.0
	_hscroll.max_value = maxf(float(level["length"]) + 200.0, wmin.x) + page_x
	_hscroll.page = page_x
	_hscroll.set_value_no_signal(wmin.x)
	_hscroll.set_block_signals(false)
	_vscroll.set_block_signals(true)
	_vscroll.min_value = -200.0
	_vscroll.max_value = maxf(SCREEN_H + 200.0, wmin.y) + page_y
	_vscroll.page = page_y
	_vscroll.set_value_no_signal(wmin.y)
	_vscroll.set_block_signals(false)
	if _status != null:
		_update_status()


func _on_hscroll(v: float) -> void:
	_auto_fit = false
	offset.x = -v * zoom
	_canvas.queue_redraw()


func _on_vscroll(v: float) -> void:
	_auto_fit = false
	offset.y = -v * zoom
	_canvas.queue_redraw()


# ------------------------------------------------------------------ geometry

func _snap(v: float) -> float:
	if snap_on:
		return roundf(v / grid) * grid
	return v


## Height of the walkable surface at x: flat ground, or a slope. NAN where there is none.
func _ground_top_at(x: float) -> float:
	for g in level["ground"]:
		if x >= g[0] and x <= g[1]:
			return float(g[2])
	for s in level["slopes"]:
		if x >= s[0] and x <= s[2] and s[2] > s[0]:
			return lerpf(float(s[1]), float(s[3]), (x - s[0]) / (s[2] - s[0]))
	return NAN


## Snaps a point; if it lands just above the surface, it sits exactly on the surface.
func _snap_point(p: Vector2) -> Vector2:
	var x := _snap(p.x)
	var y := _snap(p.y)
	var gt := _ground_top_at(x)
	if not is_nan(gt) and absf(gt - p.y) < SNAP_TO_GROUND:
		y = gt
	return Vector2(x, y)


func _start_pos() -> Vector2:
	var s: Array = level["player_start"]
	return Vector2(s[0], s[1])


func _sel_pos() -> Vector2:
	match sel.get("cat", ""):
		"items":
			var it: Dictionary = level["items"][sel["index"]]
			return Vector2(it["x"], it["y"])
		"start":
			return _start_pos()
	return Vector2.ZERO


func _set_sel_pos(p: Vector2) -> void:
	match sel.get("cat", ""):
		"items":
			var it: Dictionary = level["items"][sel["index"]]
			it["x"] = p.x
			it["y"] = p.y
		"start":
			level["player_start"] = [p.x, p.y]


## Screen rectangle of a point object. sc < 0 means "the type's default scale".
func _item_rect(type: String, anchor: Vector2, sc := -1.0) -> Rect2:
	var def: Dictionary = POINT_TYPES[type]
	if sc < 0.0:
		sc = float(def["scale"])
	var size := _tex(def["tex"]).get_size() * sc
	return Rect2(anchor.x - size.x / 2.0, anchor.y - size.y, size.x, size.y)


func _start_rect() -> Rect2:
	var p := _start_pos()
	return Rect2(p.x - 25, p.y - 64, 50, 64)


func _range_rect(cat: String, row: Array) -> Rect2:
	match cat:
		"ground", "ledges":
			return Rect2(row[0], row[2] - 12, row[1] - row[0], 140)
		"slopes":
			var top := minf(row[1], row[3])
			return Rect2(row[0], top - 12, row[2] - row[0], absf(row[3] - row[1]) + 24)
		"pits":
			return Rect2(row[0], PIT_TOP, row[1] - row[0], SCREEN_H - PIT_TOP)
		_:
			return Rect2(row[0], SPAWN_BAND_Y, row[1] - row[0], 22)


func _sel_rect() -> Rect2:
	match sel.get("cat", ""):
		"items":
			var it: Dictionary = level["items"][sel["index"]]
			return _item_rect(it["type"], Vector2(it["x"], it["y"]), float(it.get("scale", -1.0)))
		"start":
			return _start_rect()
		"":
			return Rect2()
	return _range_rect(sel["cat"], level[sel["cat"]][sel["index"]])


## Returns a selection dictionary for whatever is under world point w, or {}.
func _hit(w: Vector2) -> Dictionary:
	var tol := 8.0 / zoom
	var items: Array = level["items"]
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		if _item_rect(it["type"], Vector2(it["x"], it["y"]), float(it.get("scale", -1.0))).grow(tol).has_point(w):
			return {"cat": "items", "index": i}
	if _start_rect().grow(tol).has_point(w):
		return {"cat": "start"}
	var spawners: Array = level["spawners"]
	for i in spawners.size():
		var s: Array = spawners[i]
		if w.x >= s[0] and w.x <= s[1] and w.y >= SPAWN_BAND_Y and w.y <= SPAWN_BAND_Y + 22:
			return {"cat": "spawners", "index": i}
	var ledges: Array = level["ledges"]
	for i in ledges.size():
		var l: Array = ledges[i]
		if w.x >= l[0] - tol and w.x <= l[1] + tol and absf(w.y - l[2]) <= tol:
			return {"cat": "ledges", "index": i}
	var slopes: Array = level["slopes"]
	for i in slopes.size():
		var sl: Array = slopes[i]
		if w.x >= sl[0] and w.x <= sl[2] and sl[2] > sl[0]:
			var line_y := lerpf(float(sl[1]), float(sl[3]), (w.x - sl[0]) / (sl[2] - sl[0]))
			if w.y >= line_y - tol and w.y <= line_y + 16:
				return {"cat": "slopes", "index": i}
	var ground: Array = level["ground"]
	for i in ground.size():
		var g: Array = ground[i]
		if w.x >= g[0] and w.x <= g[1] and w.y >= g[2] - tol and w.y <= g[2] + 16:
			return {"cat": "ground", "index": i}
	var pits: Array = level["pits"]
	for i in pits.size():
		var p: Array = pits[i]
		if w.x >= p[0] and w.x <= p[1] and w.y >= PIT_TOP and w.y <= SCREEN_H:
			return {"cat": "pits", "index": i}
	return {}


func _delete(s: Dictionary) -> void:
	if s.is_empty() or s["cat"] == "start":
		return
	(level[s["cat"]] as Array).remove_at(s["index"])
	sel = {}


func _delete_selected() -> void:
	if sel.is_empty() or sel["cat"] == "start":
		return
	_push_undo()
	_delete(sel)
	_refresh_all()


# ------------------------------------------------------------------ editing

func _place_point(type: String, w: Vector2) -> void:
	_push_undo()
	var p := _snap_point(w)
	(level["items"] as Array).append({"type": type, "x": p.x, "y": p.y, "contents": ""})
	sel = {"cat": "items", "index": level["items"].size() - 1}


func _set_start(w: Vector2) -> void:
	var p := _snap_point(w)
	level["player_start"] = [p.x, p.y]


func _commit_range() -> void:
	var t: Dictionary = RANGE_TYPES[current_tool]
	var cat: String = t["cat"]
	var a := _snap(_range_start.x)
	var b := _snap(_range_end.x)
	var lo := minf(a, b)
	var hi := maxf(a, b)
	if hi - lo < MIN_SPAN:
		return
	_push_undo()
	var row: Array
	match cat:
		"ground", "ledges":
			row = [lo, hi, _snap(_range_start.y), t["style"]]
		"slopes":
			var y_start := _snap(_range_start.y)
			var y_end := _snap(_range_end.y)
			if a <= b:
				row = [lo, y_start, hi, y_end, t["style"]]
			else:
				row = [lo, y_end, hi, y_start, t["style"]]
		"pits":
			row = [lo, hi]
		_:
			row = [lo, hi, t["kind"], float(t["interval"]), float(t["max"])]
	(level[cat] as Array).append(row)
	sel = {"cat": cat, "index": level[cat].size() - 1}


func _update_move(w: Vector2) -> void:
	_set_sel_pos(_snap_point(w - _grab))


# ------------------------------------------------------------------ input

func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					var up := mb.button_index == MOUSE_BUTTON_WHEEL_UP
					if mb.shift_pressed:
						# shift + wheel scrolls sideways
						_auto_fit = false
						offset.x += 60.0 if up else -60.0
						_sync_scrollbars()
					else:
						_zoom_at(mb.position, 1.1 if up else 1.0 / 1.1)
			MOUSE_BUTTON_MIDDLE:
				if mb.pressed:
					_mode = "pan"
					_pan_mouse = mb.position
					_pan_offset = offset
				elif _mode == "pan":
					_mode = ""
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_on_left_press(_to_world(mb.position))
				else:
					_on_left_release()
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					_on_right_press(_to_world(mb.position))
		_canvas.queue_redraw()
		_update_status()
		_canvas.accept_event()
	elif event is InputEventPanGesture:
		# trackpad two-finger scroll
		_auto_fit = false
		offset -= (event as InputEventPanGesture).delta * 4.0
		_sync_scrollbars()
		_canvas.queue_redraw()
	elif event is InputEventMagnifyGesture:
		# trackpad pinch
		var mg := event as InputEventMagnifyGesture
		_zoom_at(mg.position, mg.factor)
		_canvas.queue_redraw()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_mouse_world = _to_world(mm.position)
		match _mode:
			"pan":
				_auto_fit = false
				offset = _pan_offset + (mm.position - _pan_mouse)
				_sync_scrollbars()
			"move":
				_update_move(_mouse_world)
			"range":
				_range_end = _mouse_world
		_update_status()
		_canvas.queue_redraw()


func _on_left_press(w: Vector2) -> void:
	match current_tool:
		"select":
			sel = _hit(w)
			if sel.get("cat", "") == "items" or sel.get("cat", "") == "start":
				_push_undo()
				_mode = "move"
				_grab = w - _sel_pos()
				_move_start = _sel_pos()
			_refresh_props()
		"start":
			_push_undo()
			_set_start(w)
			_refresh_all()
		_:
			if POINT_TYPES.has(current_tool):
				_place_point(current_tool, w)
				_refresh_all()
			elif RANGE_TYPES.has(current_tool):
				_mode = "range"
				_range_start = w
				_range_end = w


func _on_left_release() -> void:
	if _mode == "move":
		# a click without movement should not leave an undo entry behind
		if _sel_pos() == _move_start and not _history.is_empty():
			_history.pop_back()
	elif _mode == "range":
		_commit_range()
	_mode = ""
	_refresh_all()


func _on_right_press(w: Vector2) -> void:
	var h := _hit(w)
	if h.is_empty() or h["cat"] == "start":
		return
	_push_undo()
	_delete(h)
	_refresh_all()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.is_command_or_control_pressed():
		match k.keycode:
			KEY_Z:
				_undo()
			KEY_S:
				_on_save()
			_:
				return
	else:
		match k.keycode:
			KEY_DELETE, KEY_BACKSPACE:
				_delete_selected()
			KEY_EQUAL, KEY_KP_ADD:
				_zoom_at(_canvas.size / 2.0, 1.25)
				_canvas.queue_redraw()
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoom_at(_canvas.size / 2.0, 1.0 / 1.25)
				_canvas.queue_redraw()
			KEY_0, KEY_HOME:
				_fit_view()
			KEY_ESCAPE:
				_mode = ""
				sel = {}
				_refresh_all()
			_:
				return
	get_viewport().set_input_as_handled()


func _on_name_changed(t: String) -> void:
	level["name"] = t
	_dirty = true
	_update_status()


func _on_length_changed(v: float) -> void:
	level["length"] = v
	_dirty = true
	_canvas.queue_redraw()
	_update_status()


func _on_grid_changed(v: float) -> void:
	grid = v
	_canvas.queue_redraw()


func _on_snap_toggled(on: bool) -> void:
	snap_on = on
	_canvas.queue_redraw()


func _on_pos_changed(_v: float) -> void:
	if sel.get("cat", "") != "items" and sel.get("cat", "") != "start":
		return
	_push_undo()
	_set_sel_pos(Vector2(_x_spin.value, _y_spin.value))
	_refresh_all()


func _on_contents_selected(i: int) -> void:
	if sel.get("cat", "") != "items":
		return
	_push_undo()
	level["items"][sel["index"]]["contents"] = CONTENTS[i]
	_refresh_all()


# ------------------------------------------------------------------ drawing

func _text(pos: Vector2, s: String, col := Color(1, 1, 1, 0.9), fs := 12) -> void:
	_canvas.draw_string(ThemeDB.fallback_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw_canvas() -> void:
	var csize := _canvas.size
	_canvas.draw_rect(Rect2(Vector2.ZERO, csize), Color(0.05, 0.04, 0.1))
	var wmin := _to_world(Vector2.ZERO)
	var wmax := _to_world(csize)
	_canvas.draw_set_transform(offset, 0.0, Vector2(zoom, zoom))

	_draw_background(wmin, wmax)
	_draw_grid(wmin, wmax)
	for p in level["pits"]:
		_draw_pit(p)
	for g in level["ground"]:
		_draw_ground(g)
	for l in level["ledges"]:
		_draw_ledge(l)
	for sl in level["slopes"]:
		_draw_slope(sl)
	for s in level["spawners"]:
		_draw_spawner(s)
	for it in level["items"]:
		_draw_item(it)
	_draw_start()
	_draw_selection()
	_draw_preview()

	# level end marker
	var end_x: float = level["length"]
	_canvas.draw_line(Vector2(end_x, wmin.y), Vector2(end_x, wmax.y), Color(1, 0.3, 0.3), 2.0 / zoom)
	_text(Vector2(end_x + 6, wmin.y + 20 / zoom), "LEVEL END", Color(1, 0.5, 0.5), 14)


func _draw_background(wmin: Vector2, wmax: Vector2) -> void:
	var tex := _tex(BG_TEX)
	for k in range(floori(wmin.x / 640.0), ceili(wmax.x / 640.0) + 1):
		_canvas.draw_texture_rect(tex, Rect2(k * 640.0, 0, 640, SCREEN_H), false, Color(1, 1, 1, 0.55))
	# the visible play area is 640x360: mark its bottom edge
	_canvas.draw_line(Vector2(wmin.x, SCREEN_H), Vector2(wmax.x, SCREEN_H), Color(0.3, 0.8, 1, 0.6), 1.0 / zoom)
	_canvas.draw_line(Vector2(wmin.x, 0), Vector2(wmax.x, 0), Color(0.3, 0.8, 1, 0.3), 1.0 / zoom)


func _draw_grid(wmin: Vector2, wmax: Vector2) -> void:
	if not snap_on or grid * zoom < 6.0:
		return
	var col := Color(1, 1, 1, 0.06)
	var w := 1.0 / zoom
	var x := floorf(wmin.x / grid) * grid
	while x <= wmax.x:
		_canvas.draw_line(Vector2(x, wmin.y), Vector2(x, wmax.y), col, w)
		x += grid
	var y := floorf(wmin.y / grid) * grid
	while y <= wmax.y:
		_canvas.draw_line(Vector2(wmin.x, y), Vector2(wmax.x, y), col, w)
		y += grid


func _draw_ground(g: Array) -> void:
	var x0: float = g[0]
	var x1: float = g[1]
	var top: float = g[2]
	var tint := Catalog.style_tint(_style_of(g))
	_canvas.draw_rect(Rect2(x0, top, x1 - x0, 400), GROUND_FILL * tint)
	var tex := _tex(Catalog.GROUND_TEX)
	var tw := tex.get_width()
	var th := tex.get_height()
	var x := x0
	while x < x1:
		var w := minf(tw, x1 - x)
		_canvas.draw_texture_rect_region(tex, Rect2(x, top - 12, w, th), Rect2(0, 0, w, th), tint)
		x += tw


func _draw_ledge(l: Array) -> void:
	var x0: float = l[0]
	var x1: float = l[1]
	var top: float = l[2]
	var tint := Catalog.style_tint(_style_of(l))
	var tex := _tex(Catalog.LEDGE_TEX)
	var x := x0
	while x < x1:
		var w := minf(256.0, x1 - x)
		_canvas.draw_texture_rect_region(tex, Rect2(x, top - 6, w, 30), Rect2(0, 0, w, 30), tint)
		x += 256.0


## A slope: solid body below a sloped top surface, textured like the flat ground.
func _draw_slope(s: Array) -> void:
	var w: float = s[2] - s[0]
	if w < 1.0:
		return
	var tint := Catalog.style_tint(_style_of(s))
	var pts := PackedVector2Array([
		Vector2(s[0], s[1]), Vector2(s[2], s[3]),
		Vector2(s[2], s[3] + SLOPE_DEPTH), Vector2(s[0], s[1] + SLOPE_DEPTH),
	])
	var uvs := PackedVector2Array([Vector2(0, 12), Vector2(w, 12), Vector2(w, 12 + SLOPE_DEPTH), Vector2(0, 12 + SLOPE_DEPTH)])
	var colors := PackedColorArray([tint, tint, tint, tint])
	_canvas.draw_polygon(pts, colors, uvs, _tex(Catalog.GROUND_TEX))


func _draw_pit(p: Array) -> void:
	_canvas.draw_rect(Rect2(p[0], PIT_TOP, p[1] - p[0], SCREEN_H - PIT_TOP), Color(0.22, 0.15, 0.05, 0.9))
	_canvas.draw_rect(Rect2(p[0], PIT_TOP - 2, p[1] - p[0], 4), Color(0.4, 0.5, 0.2, 0.8))
	_text(Vector2(p[0] + 4, PIT_TOP + 20), "MUD", Color(0.8, 0.7, 0.5, 0.7), 10)


func _draw_spawner(s: Array) -> void:
	var col := Color(0.8, 0.2, 0.2, 0.45) if s[2] == "soldier" else Color(0.2, 0.7, 0.9, 0.45)
	_canvas.draw_rect(Rect2(s[0], SPAWN_BAND_Y, s[1] - s[0], 22), col)
	_text(Vector2(s[0] + 4, SPAWN_BAND_Y + 15), "%s every %.1fs, max %d" % [s[2], float(s[3]), int(s[4])], Color.WHITE, 11)


func _draw_item(it: Dictionary) -> void:
	var def: Dictionary = POINT_TYPES[it["type"]]
	var r := _item_rect(it["type"], Vector2(it["x"], it["y"]), float(it.get("scale", -1.0)))
	if it.get("flip", def.get("flip", false)):
		r = Rect2(r.position.x + r.size.x, r.position.y, -r.size.x, r.size.y)
	_canvas.draw_texture_rect(_tex(def["tex"]), r, false, def.get("tint", Color.WHITE))
	if it["type"] == "urn" and it.get("contents", "") != "":
		_text(Vector2(r.position.x, r.position.y - 4), it["contents"], Color(1, 0.9, 0.4), 10)


func _draw_start() -> void:
	var r := _start_rect()
	_canvas.draw_texture_rect(_tex(HERO_TEX), r, false, Color(1, 1, 1, 0.9))
	_text(Vector2(r.position.x - 4, r.position.y - 6), "START", Color(0.5, 1, 0.5), 12)


func _draw_selection() -> void:
	var r := _sel_rect()
	if r.has_area():
		_canvas.draw_rect(r.grow(3.0 / zoom), Color(1, 0.9, 0.2), false, 2.0 / zoom)


func _draw_preview() -> void:
	if _mode == "range":
		var t: Dictionary = RANGE_TYPES[current_tool]
		var a := _snap(_range_start.x)
		var b := _snap(_range_end.x)
		var lo := minf(a, b)
		var span := absf(b - a)
		var top := _snap(_range_start.y)
		if t["cat"] == "slopes":
			var end_y := _snap(_range_end.y)
			_canvas.draw_polyline(PackedVector2Array([Vector2(a, top), Vector2(b, end_y)]), Color(1, 0.9, 0.2), 3.0 / zoom)
			_text(Vector2(lo, minf(top, end_y) - 8), "%d px" % int(span), Color(1, 0.9, 0.2), 11)
			return
		var r: Rect2
		match t["cat"]:
			"ground", "ledges":
				r = Rect2(lo, top - 4, span, 8)
			"pits":
				r = Rect2(lo, PIT_TOP, span, SCREEN_H - PIT_TOP)
			_:
				r = Rect2(lo, SPAWN_BAND_Y, span, 22)
		_canvas.draw_rect(r, Color(1, 0.9, 0.2, 0.5))
		_canvas.draw_rect(r, Color(1, 0.9, 0.2), false, 1.0 / zoom)
		_text(Vector2(lo, r.position.y - 4), "%d px" % int(span), Color(1, 0.9, 0.2), 11)
	elif _hover and _mode == "":
		if POINT_TYPES.has(current_tool):
			var p := _snap_point(_mouse_world)
			var def: Dictionary = POINT_TYPES[current_tool]
			var r := _item_rect(current_tool, p)
			if def.get("flip", false):
				r = Rect2(r.position.x + r.size.x, r.position.y, -r.size.x, r.size.y)
			_canvas.draw_texture_rect(_tex(def["tex"]), r, false, Color(1, 1, 1, 0.45))
		elif current_tool == "start":
			var sp := _snap_point(_mouse_world)
			_canvas.draw_texture_rect(_tex(HERO_TEX), Rect2(sp.x - 25, sp.y - 64, 50, 64), false, Color(1, 1, 1, 0.45))


# ------------------------------------------------------------------ files

func _on_new() -> void:
	_push_undo()
	level = _blank_level()
	_path = ""
	sel = {}
	_msg = "New level"
	_refresh_all()


func _on_open() -> void:
	_open_dialog.current_dir = ProjectSettings.globalize_path(LEVELS_DIR)
	_open_dialog.popup_centered_ratio(0.6)


func _open_file(path: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		_msg = "Could not open %s: not a level file" % path.get_file()
		_update_status()
		return
	_push_undo()
	level = _normalize(data)
	_path = path
	_dirty = false
	sel = {}
	_msg = "Opened " + path.get_file()
	_refresh_all()


func _on_save() -> void:
	if _path == "":
		_on_save_as()
	else:
		_write(_path)


func _on_save_as() -> void:
	_save_dialog.current_dir = ProjectSettings.globalize_path(LEVELS_DIR)
	_save_dialog.current_file = _slug(level["name"]) + ".json"
	_save_dialog.popup_centered_ratio(0.6)


func _write(path: String) -> void:
	if not path.ends_with(".json"):
		path += ".json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_msg = "Could not save: " + error_string(FileAccess.get_open_error())
		_update_status()
		return
	level["format"] = FORMAT_VERSION
	f.store_string(JSON.stringify(level, "\t"))
	f.close()
	_path = path
	_dirty = false
	_msg = "Saved " + path.get_file()
	_update_status()


func _slug(text: String) -> String:
	var re := RegEx.create_from_string("[^a-z0-9]+")
	var s := re.sub(text.to_lower(), "_", true).trim_prefix("_").trim_suffix("_")
	return s if s != "" else "level"
