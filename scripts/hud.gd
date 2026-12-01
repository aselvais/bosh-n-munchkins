class_name Hud
extends CanvasLayer
## Arcade HUD: score, top score, timer, lives, current weapon, boss health and big centre messages.
## Score, top score and timer keep the plain font so the numbers read at a glance;
## the centre messages (level title, pause, game over...) and the boss name use the gothic pixel font.

var score_l: Label
var top_l: Label
var time_l: Label
var msg_l: Label
var sub_l: Label
var lives_box: HBoxContainer
var weapon_icon: TextureRect
var boss_bar: ProgressBar
var boss_name: Label

## Pause keys, read here because the level stops processing while the game is paused.
signal pause_pressed
signal quit_pressed


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	score_l = _label(Vector2(10, 6), 12, HORIZONTAL_ALIGNMENT_LEFT)
	top_l = _label(Vector2(220, 6), 12, HORIZONTAL_ALIGNMENT_CENTER, 200)
	time_l = _label(Vector2(470, 6), 12, HORIZONTAL_ALIGNMENT_RIGHT, 160)
	msg_l = _label(Vector2(0, 122), 32, HORIZONTAL_ALIGNMENT_CENTER, 640, true)
	msg_l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	sub_l = _label(Vector2(0, 166), 16, HORIZONTAL_ALIGNMENT_CENTER, 640, true)

	lives_box = HBoxContainer.new()
	lives_box.position = Vector2(10, 334)
	lives_box.add_theme_constant_override("separation", 2)
	add_child(lives_box)

	var frame := Panel.new()
	frame.position = Vector2(596, 318)
	frame.size = Vector2(36, 36)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.55)
	sb.border_color = Color(0.85, 0.7, 0.3)
	sb.set_border_width_all(2)
	frame.add_theme_stylebox_override("panel", sb)
	add_child(frame)
	weapon_icon = TextureRect.new()
	weapon_icon.position = Vector2(600, 322)
	weapon_icon.size = Vector2(28, 28)
	weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(weapon_icon)

	boss_name = _label(Vector2(170, 20), 16, HORIZONTAL_ALIGNMENT_CENTER, 300, true)
	boss_name.text = "Der Eiserne Grenadier"
	boss_bar = ProgressBar.new()
	boss_bar.position = Vector2(170, 40)
	boss_bar.size = Vector2(300, 10)
	boss_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.05, 0.05, 0.8)
	bg.border_color = Color.BLACK
	bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(0.8, 0.12, 0.1)
	boss_bar.add_theme_stylebox_override("background", bg)
	boss_bar.add_theme_stylebox_override("fill", fg)
	add_child(boss_bar)
	show_boss(false)


func _label(pos: Vector2, size: int, align: int, width := 300.0, gothic := false) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = Vector2(width, size + 6)
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	if gothic:
		l.add_theme_font_override("font", Game.pixel_font(Game.FONT_GOTHIC))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	add_child(l)
	return l


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		pause_pressed.emit()
	elif get_tree().paused and Input.is_key_pressed(KEY_Q):
		quit_pressed.emit()


func update(time_left: float) -> void:
	score_l.text = "1UP  %06d" % Game.score
	top_l.text = "TOP  %06d" % Game.hi_score
	var t := maxi(0, int(ceil(time_left)))
	time_l.text = "TIME  %d:%02d" % [t / 60, t % 60]
	time_l.add_theme_color_override("font_color", Color(1, 0.3, 0.3) if t <= 30 else Color.WHITE)
	if lives_box.get_child_count() != Game.lives:
		for c in lives_box.get_children():
			c.queue_free()
		var tex: Texture2D = load("res://assets/sprites/hero_armor.png")
		for i in Game.lives:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.custom_minimum_size = Vector2(16, 20)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			lives_box.add_child(tr)
	var wtex: String = Projectile.DATA[Game.weapon]["tex"]
	if weapon_icon.texture == null or weapon_icon.texture.resource_path != wtex:
		weapon_icon.texture = load(wtex)


func message(text: String, sub := "") -> void:
	msg_l.text = Game.title_case(text)
	sub_l.text = Game.title_case(sub)


func show_boss(on: bool) -> void:
	boss_bar.visible = on
	boss_name.visible = on


func set_boss_hp(hp: int, max_hp: int) -> void:
	boss_bar.max_value = max_hp
	boss_bar.value = hp
