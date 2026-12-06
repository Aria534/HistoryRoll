@tool
extends "res://storybook_heading.gd"

@export_range(0.0, 40.0, 0.5) var curve_height: float = 18.0:
	set(value):
		curve_height = value
		if is_node_ready():
			_update_curve()


# Opt in for uppercase banner titles. Font ascenders/descenders leave unequal
# visible padding even when the native Label is vertically centered.
@export var center_visible_letters := false:
	set(value):
		center_visible_letters = value
		_queue_fit()


func _ready() -> void:
	super._ready()
	resized.connect(_update_curve)
	_update_curve()


func _fit_heading() -> void:
	super._fit_heading()
	_update_curve()


func _update_curve() -> void:
	# Keep the wider title canvas centered when its letter width is condensed.
	pivot_offset = size * 0.5
	var curved_material := material as ShaderMaterial
	if curved_material == null:
		return
	curved_material.set_shader_parameter("label_width", maxf(size.x, 1.0))
	curved_material.set_shader_parameter("curve_height", curve_height)
	# Other existing curved-title shaders retain their original layout.
	for uniform: Dictionary in curved_material.shader.get_shader_uniform_list():
		if uniform.name == "vertical_offset":
			var offset := size.y * 0.5 - _visible_letter_center_y() if center_visible_letters else 0.0
			curved_material.set_shader_parameter("vertical_offset", offset)
			break


func _visible_letter_center_y() -> float:
	var font := get_theme_font("font")
	var font_size := get_theme_font_size("font_size")
	var line := TextLine.new()
	line.add_string(text, font, font_size)
	var server := TextServerManager.get_primary_interface()
	var bounds := Rect2()
	var has_ink := false
	for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
		var raster_size := Vector2i(glyph.font_size, 0)
		var glyph_size := server.font_get_glyph_size(glyph.font_rid, raster_size, glyph.index)
		if glyph_size.x > 0.0 and glyph_size.y > 0.0:
			var offset := server.font_get_glyph_offset(glyph.font_rid, raster_size, glyph.index)
			var box := Rect2(glyph.offset + offset, glyph_size)
			bounds = bounds.merge(box) if has_ink else box
			has_ink = true
	if not has_ink:
		return size.y * 0.5
	var baseline := (size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	return baseline + bounds.get_center().y
