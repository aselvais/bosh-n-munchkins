class_name MudPit
extends Node2D
## Bubbling, heat-shimmering mud filling a gap in the ground. Falling in is instant death (handled by the player).
## Look comes from shaders/mud_pit.gdshader; this node only sizes it and feeds it time.

const SURFACE := 336.0      # world y of the mud surface
const BAND := 14.0          # px of heat shimmer above the surface
const DEPTH := 140.0        # px of mud below the surface
const SHADER := preload("res://shaders/mud_pit.gdshader")

var x0 := 0.0
var x1 := 0.0
var _t := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("surface_y", BAND)
	_mat.set_shader_parameter("mud_bottom", BAND + DEPTH)
	material = _mat
	position = Vector2(x0, SURFACE - BAND)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter("t", _t)


func _draw() -> void:
	draw_rect(Rect2(0, 0, x1 - x0, BAND + DEPTH), Color.WHITE)
