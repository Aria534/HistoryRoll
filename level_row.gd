@tool
class_name LevelSelectionRow
extends Button

const UNLOCKED_FRAME := preload("res://assets/level_selection_pixel/level_row_unlocked_reference.png")
const LOCKED_FRAME := preload("res://assets/level_selection_pixel/level_row_locked_reference.png")

@export var level_id: int = 1
@export var level_title: String = "LEVEL 1 - LAPU-LAPU":
	set(value):
		level_title = value
		if is_node_ready():
			name_label.text = value
			_fit_name()
@export var portrait: Texture2D:
	set(value):
		portrait = value
		if is_node_ready():
			portrait_rect.texture = value
@export var row_texture: Texture2D
@export var use_embedded_artwork: bool = true
# Keep the separately framed pixel portrait when using editable row lettering.
@export var use_separate_portrait: bool = false:
	set(value):
		use_separate_portrait = value
		if is_node_ready():
			_fit_name()
@export_range(24, 56, 1) var name_font_size: int = 44

@onready var frame_rect: TextureRect = $Frame
@onready var portrait_rect: TextureRect = $Portrait
@onready var name_label: Label = $Name
@onready var lock_icon: Control = $LockIcon
@onready var status_label: Label = $Status


func _ready() -> void:
	name_label.text = level_title
	name_label.add_theme_font_size_override("font_size", name_font_size)
	portrait_rect.texture = portrait
	if row_texture != null and use_embedded_artwork:
		# Keep the approved lettering while optionally replacing its portrait.
		portrait_rect.visible = use_separate_portrait
		name_label.hide()
	else:
		portrait_rect.show()
		name_label.show()
	resized.connect(_fit_name)
	_fit_name.call_deferred()
	set_locked(disabled)


func set_locked(locked: bool) -> void:
	disabled = locked
	if not is_node_ready():
		return
	lock_icon.visible = locked
	frame_rect.texture = row_texture if row_texture != null else (LOCKED_FRAME if locked else UNLOCKED_FRAME)
	status_label.text = "LOCKED" if locked else "UNLOCKED"
	status_label.modulate = Color("#2A2D30") if locked else Color("#075F3E")
	portrait_rect.self_modulate = Color.WHITE if row_texture != null else (Color(0.68, 0.68, 0.68, 1.0) if locked else Color.WHITE)
	_fit_name()


func _update_portrait_layout() -> void:
	var separate := use_separate_portrait and row_texture != null
	var embedded := use_embedded_artwork and row_texture != null
	portrait_rect.visible = separate or not embedded
	# The first 200 pixels of the 1168-pixel source row contain the old portrait.
	# Keep the remaining lettering at exactly its original scale and position.
	frame_rect.offset_left = size.x * (200.0 / 1168.0) if separate else 0.0
	portrait_rect.position = Vector2.ZERO
	portrait_rect.size = Vector2(frame_rect.offset_left + 12.0, size.y) if separate else Vector2(180.0, 148.0)
	portrait_rect.stretch_mode = TextureRect.STRETCH_SCALE if separate else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var framed_material := portrait_rect.material as ShaderMaterial
	if framed_material != null:
		framed_material.set_shader_parameter("framed", separate)
		framed_material.set_shader_parameter("portrait_aspect", portrait_rect.size.x / maxf(portrait_rect.size.y, 1.0))


func _fit_name() -> void:
	if not is_node_ready():
		return
	_update_portrait_layout()
	if use_embedded_artwork or not name_label.visible:
		return
	var font := name_label.get_theme_font("font")
	# Derive bounds from the button, never from a Label minimum size that may
	# already have grown after changing typefaces.
	var inset_top := 26.0
	var inset_bottom := 26.0
	var available_width := maxf(1.0, size.x - name_label.offset_left + name_label.offset_right - 12.0)
	var available_height := maxf(1.0, size.y - inset_top - inset_bottom)
	var font_size := name_font_size
	var display_title := level_title
	# Keep shorter names on one line, with a modest reduction before wrapping.
	var single_size := name_font_size
	var single_minimum := maxi(24, roundi(name_font_size * 0.8))
	while single_size > single_minimum and font.get_string_size(level_title, HORIZONTAL_ALIGNMENT_LEFT, -1, single_size).x > available_width:
		single_size -= 1
	if font.get_string_size(level_title, HORIZONTAL_ALIGNMENT_LEFT, -1, single_size).x <= available_width:
		font_size = single_size
	else:
		var last_space := level_title.rfind(" ")
		if last_space > 0:
			display_title = level_title.substr(0, last_space) + "\n" + level_title.substr(last_space + 1)
	while font_size > 18:
		var measured := font.get_multiline_string_size(display_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var line_count := display_title.count("\n") + 1
		var required_height := font.get_height(font_size) * line_count
		if line_count <= 2 and measured.x <= available_width and required_height <= available_height:
			break
		font_size -= 1
	# Explicit line breaks keep the fitting measurement identical to Label.
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.clip_text = true
	name_label.add_theme_font_size_override("font_size", font_size)
	name_label.text = display_title
	name_label.offset_top = inset_top
	name_label.offset_bottom = -inset_bottom



func is_lock_visible() -> bool:
	return lock_icon.visible
