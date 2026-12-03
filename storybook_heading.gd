@tool
extends Label

# Vintage title typeface; body text and button captions keep their existing font.
const HEADING_FONT: FontFile = preload("res://assets/fonts/vintage_headings/IMFeENsc28P.ttf")

@export_range(8, 180, 1) var maximum_font_size: int = 64:
	set(value):
		maximum_font_size = value
		_queue_fit()

# Shared fitting is also used by PLAY, which explicitly keeps its button font.
@export var heading_font: Font:
	set(value):
		heading_font = value
		_queue_fit()

@export var heading_color := Color("FFE0A0")

var _fit_queued := false
var _applying := false
var _last_text := ""


func _ready() -> void:
	# Keep long titles from widening their parent containers.
	clip_text = true
	resized.connect(_queue_fit)
	theme_changed.connect(_queue_fit)
	_queue_fit()


func _process(_delta: float) -> void:
	# Label has no text_changed signal; dynamic story/unlock titles need refitting.
	if text != _last_text:
		_last_text = text
		_queue_fit()


func _queue_fit() -> void:
	if not is_node_ready() or _applying or _fit_queued:
		return
	_fit_queued = true
	_fit_heading.call_deferred()


func _fit_heading() -> void:
	_fit_queued = false
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_applying = true
	var font: Font = heading_font if heading_font != null else HEADING_FONT
	add_theme_font_override("font", font)
	# Keep the antique heading legible against the existing colored banners.
	add_theme_color_override("font_color", heading_color)
	add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	add_theme_color_override("font_outline_color", Color("44210D"))
	add_theme_constant_override("outline_size", 2)
	add_theme_constant_override("shadow_offset_x", 0)
	add_theme_constant_override("shadow_offset_y", 0)
	var available := size - get_theme_stylebox("normal").get_minimum_size()
	available = available.max(Vector2.ONE)
	var fitted := maximum_font_size
	while fitted > 8:
		var measured := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted)
		if autowrap_mode != TextServer.AUTOWRAP_OFF:
			measured = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, available.x, fitted)
		if measured.x <= available.x and measured.y <= available.y:
			break
		fitted -= 1
	add_theme_font_size_override("font_size", fitted)
	_applying = false
