class_name FogLayer
extends Node2D
## Low ground mist drawn entirely by shaders/fog.gdshader. Size is set by the level before add_child.

const SHADER := preload("res://shaders/fog.gdshader")

var size := Vector2(6400, 150)
var _t := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("size", size)
	material = _mat
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter("t", _t)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
