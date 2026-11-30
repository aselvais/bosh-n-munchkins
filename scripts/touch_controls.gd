class_name TouchControls
extends CanvasLayer
## On-screen buttons for phones and tablets. Each button drives one of the normal input actions
## (move, jump, fire, crouch, pause) by injecting an InputEventAction, so the menu and the level
## react to a tap exactly as they do to a key press. Shown when the "ON-SCREEN CONTROLS" option
## is on (the menu checkbox; on by default on mobile).

const PRESSED_ALPHA := 0.55
const IDLE_ALPHA := 0.22

## Button layout in the 640x360 design space. Buttons with "level_only" are hidden in the menu.
const BUTTONS := [
	{"action": "move_left", "label": "<", "rect": Rect2(8, 270, 40, 40), "round": false},
	{"action": "move_right", "label": ">", "rect": Rect2(96, 270, 40, 40), "round": false},
	{"action": "move_up", "label": "^", "rect": Rect2(52, 226, 40, 40), "round": false},
	{"action": "crouch", "label": "DUCK", "rect": Rect2(452, 244, 56, 40), "round": false},
	{"action": "fire", "label": "FIRE", "rect": Rect2(452, 296, 56, 56), "round": true},
	{"action": "jump", "label": "JUMP", "rect": Rect2(520, 256, 68, 68), "round": true},
	{"action": "pause", "label": "II", "rect": Rect2(588, 40, 44, 20), "round": false, "level_only": true},
]

## Whether the pause button is offered (it is only useful in the level).
var show_pause := true

var _canvas: Control
var _touch_button := {}   # finger index -> button index
var _holds := {}          # button index -> number of fingers currently on it

signal action_pressed(event: InputEventAction)


## True on phones and tablets, the default for the "ON-SCREEN CONTROLS" option.
static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_canvas = _Canvas.new()
	_canvas.pad = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)


func _exit_tree() -> void:
	# never leave an action stuck down when the scene changes under a held finger
	_release_all()


func set_enabled(on: bool) -> void:
	if not on:
		_release_all()
	visible = on


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			var b := _button_at(st.position)
			if b >= 0:
				_touch_button[st.index] = b
				_press(b)
				get_viewport().set_input_as_handled()
		elif _touch_button.has(st.index):
			_release(_touch_button[st.index])
			_touch_button.erase(st.index)
	elif event is InputEventScreenDrag:
		# a finger that slides onto another button presses that one instead
		var sd := event as InputEventScreenDrag
		if _touch_button.has(sd.index):
			var old: int = _touch_button[sd.index]
			var now := _button_at(sd.position)
			if now != old:
				_release(old)
				if now >= 0:
					_touch_button[sd.index] = now
					_press(now)
				else:
					_touch_button.erase(sd.index)


func _button_at(p: Vector2) -> int:
	for i in BUTTONS.size():
		var b: Dictionary = BUTTONS[i]
		if b.get("level_only", false) and not show_pause:
			continue
		if (b["rect"] as Rect2).has_point(p):
			return i
	return -1


func _press(i: int) -> void:
	var n: int = _holds.get(i, 0) + 1
	_holds[i] = n
	if n == 1:
		_send(BUTTONS[i]["action"], true)
	_redraw()


func _release(i: int) -> void:
	if not _holds.has(i):
		return
	var n: int = _holds[i] - 1
	if n <= 0:
		_holds.erase(i)
		_send(BUTTONS[i]["action"], false)
	else:
		_holds[i] = n
	_redraw()


func _release_all() -> void:
	for i in _holds.keys():
		_send(BUTTONS[i]["action"], false)
	_holds.clear()
	_touch_button.clear()
	_redraw()


## Sets the action state the game polls (Input.is_action_pressed / just_pressed). Presses are also
## announced as an InputEventAction, for listeners that work from events (the title menu).
func _send(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = true
		ev.strength = 1.0
		action_pressed.emit(ev)
	else:
		Input.action_release(action)


func _redraw() -> void:
	if _canvas:
		_canvas.queue_redraw()


func _draw_buttons(c: Control) -> void:
	var font := ThemeDB.fallback_font
	for i in BUTTONS.size():
		var b: Dictionary = BUTTONS[i]
		if b.get("level_only", false) and not show_pause:
			continue
		var r: Rect2 = b["rect"]
		var down: bool = _holds.has(i)
		var fill := Color(1, 1, 1, PRESSED_ALPHA if down else IDLE_ALPHA)
		var edge := Color(1, 0.85, 0.3, 0.9 if down else 0.55)
		var center := r.get_center()
		if b["round"]:
			c.draw_circle(center, r.size.x / 2.0, fill)
			c.draw_arc(center, r.size.x / 2.0, 0.0, TAU, 32, edge, 2.0)
		else:
			c.draw_rect(r, fill)
			c.draw_rect(r, edge, false, 2.0)
		var label: String = b["label"]
		var size := 16 if label.length() == 1 else 9
		c.draw_string(font, Vector2(r.position.x, center.y + size * 0.35), label,
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, Color(1, 1, 1, 0.9))


## Draws the buttons. Lives on a Control inside the CanvasLayer so it sits above the HUD.
class _Canvas extends Control:
	var pad: TouchControls

	func _draw() -> void:
		pad._draw_buttons(self)
