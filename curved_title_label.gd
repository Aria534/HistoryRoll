@tool
extends "res://storybook_heading.gd"

@export_range(0.0, 40.0, 0.5) var curve_height: float = 18.0:
	set(value):
		curve_height = value
		if is_node_ready():
			_update_curve()


func _ready() -> void:
	super._ready()
	resized.connect(_update_curve)
	_update_curve()


func _update_curve() -> void:
	# Keep the wider title canvas centered when its letter width is condensed.
	pivot_offset = size * 0.5
	var curved_material := material as ShaderMaterial
	if curved_material == null:
		return
	curved_material.set_shader_parameter("label_width", maxf(size.x, 1.0))
	curved_material.set_shader_parameter("curve_height", curve_height)
