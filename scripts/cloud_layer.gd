class_name CloudLayer
extends Node2D
## One deck of clouds drawn by shaders/clouds.gdshader. Put it under a Parallax2D so the deck
## slides with the camera at its own speed; `drift` is the deck's own wind on top of that.
## Set the exported fields before add_child.

const SHADER := preload("res://shaders/clouds.gdshader")

var span := Vector2(-1000, 6400 + 2000)   # x extent in layer space; wider than the view on both ends
var band_height := 100.0
var drift := 4.0
var cloud_scale := 180.0
var coverage := 0.5
var opacity := 0.6
var seed_value := 0.0
var _t := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("drift", drift)
	_mat.set_shader_parameter("cloud_scale", cloud_scale)
	_mat.set_shader_parameter("coverage", coverage)
	_mat.set_shader_parameter("opacity", opacity)
	_mat.set_shader_parameter("seed", seed_value)
	_mat.set_shader_parameter("size", Vector2(span.y, band_height))
	material = _mat
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter("t", _t)


func _draw() -> void:
	draw_rect(Rect2(span.x, 0, span.y, band_height), Color.WHITE)
