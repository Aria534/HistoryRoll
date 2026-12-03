extends Control

const MAIN_MENU_SCENE := "res://main_menu_tscn.tscn"
const BoardArtwork = preload("res://splash_board_art.gd")

@export_range(0.0, 5.0, 0.05) var fade_in_duration := 0.45
@export_range(0.0, 30.0, 0.05) var hold_duration := 8.1
@export_range(0.0, 30.0, 0.1) var minimum_intro_duration := 9.0
@export_range(0.0, 5.0, 0.05) var fade_out_duration := 0.45
@export_range(0.0, 5.0, 0.05) var minimum_skip_delay := 0.45

@onready var presentation: Control = %Presentation
@onready var logo: TextureRect = %Logo
@onready var fade_overlay: ColorRect = %FadeOverlay
@onready var explorers: TextureRect = $Presentation/Explorers
@onready var tagline: Label = $Presentation/Tagline
@onready var subject: Label = $Presentation/Subject
@onready var loading_label: Label = $Presentation/LoadingLabel
@onready var loading_bar: ProgressBar = $Presentation/LoadingBar

var scene_change_handler: Callable
var _elapsed := 0.0
var _transitioning := false
var _sequence_tween: Tween
var _menu_scene: PackedScene
var _load_requested := false
var _load_failed := false
var _skip_requested := false
var _scene_opened := false
var _resource_progress := 0.0


func _ready() -> void:
	var audio_manager := get_node_or_null("/root/AudioManager")
	if audio_manager != null and audio_manager.has_method("play_music"):
		audio_manager.play_music("res://assets/audio/music/main_menu.ogg", 0.45)
	fade_overlay.show()
	fade_overlay.modulate.a = 1.0
	presentation.modulate.a = 0.0
	logo.scale = Vector2(0.9, 0.9)
	# Each viewport needs its own scalable nine-slice borders.
	for target: Control in [tagline, loading_bar]:
		var style_name := "normal" if target == tagline else "fill"
		target.add_theme_stylebox_override(style_name, target.get_theme_stylebox(style_name).duplicate())
	resized.connect(_update_layout)
	_update_layout()
	_begin_menu_load()
	call_deferred("_start_sequence")


func _process(delta: float) -> void:
	_elapsed += delta
	_poll_menu_load()
	_update_loading_progress()
	if _skip_requested and not _transitioning and _menu_scene != null:
		skip_splash()


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or _elapsed < minimum_skip_delay:
		return
	var requested_skip := false
	if event is InputEventScreenTouch:
		requested_skip = event.pressed
	elif event is InputEventMouseButton:
		requested_skip = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventKey:
		requested_skip = event.pressed and not event.echo
	if requested_skip:
		get_viewport().set_input_as_handled()
		skip_splash()


func _start_sequence() -> void:
	if _transitioning or is_queued_for_deletion():
		return
	_update_layout()
	_set_logo_pivot()
	_sequence_tween = create_tween().set_parallel(true)
	_sequence_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_sequence_tween.tween_property(fade_overlay, "modulate:a", 0.0, fade_in_duration)
	_sequence_tween.tween_property(presentation, "modulate:a", 1.0, fade_in_duration)
	_sequence_tween.tween_property(logo, "scale", Vector2.ONE, fade_in_duration)
	_sequence_tween.chain().tween_interval(hold_duration)
	_sequence_tween.chain().tween_callback(skip_splash)


func _begin_menu_load() -> void:
	_load_failed = false
	_menu_scene = null
	_resource_progress = 0.0
	loading_bar.value = 0.0
	loading_label.text = "LOADING HISTORYROLL..."
	loading_label.hide()
	$Presentation/LoadingBanner.hide()
	var error := ResourceLoader.load_threaded_request(MAIN_MENU_SCENE, "PackedScene")
	if error != OK:
		_report_load_failure("Unable to request the Main Menu: %s" % error_string(error))
		return
	_load_requested = true


func _poll_menu_load() -> void:
	if not _load_requested or _load_failed or _menu_scene != null:
		return
	var progress: Array = []
	match ResourceLoader.load_threaded_get_status(MAIN_MENU_SCENE, progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not progress.is_empty():
				_resource_progress = maxf(_resource_progress, clampf(float(progress[0]), 0.0, 0.99))
		ResourceLoader.THREAD_LOAD_LOADED:
			_menu_scene = ResourceLoader.load_threaded_get(MAIN_MENU_SCENE) as PackedScene
			_load_requested = false
			if _menu_scene == null:
				_report_load_failure("The Main Menu resource is not a valid PackedScene.")
				return
			_resource_progress = 1.0
			if _skip_requested:
				skip_splash()
		_:
			_report_load_failure("The HistoryRoll Main Menu could not be loaded.")


func _update_loading_progress() -> void:
	# Overall startup progress includes the requested presentation time and the
	# real resource load. Neither requirement can finish the bar on its own.
	var fill_duration := maxf(0.0, minimum_intro_duration - fade_out_duration)
	var time_progress := clampf(_elapsed / fill_duration, 0.0, 1.0) if fill_duration > 0.0 else 1.0
	loading_bar.value = minf(_resource_progress, time_progress) * 100.0


func _report_load_failure(message: String) -> void:
	_load_requested = false
	_load_failed = true
	_transitioning = false
	loading_label.text = "LOAD FAILED - TAP TO RETRY"
	loading_label.show()
	$Presentation/LoadingBanner.show()
	fade_overlay.modulate.a = 0.0
	presentation.modulate.a = 1.0
	_update_layout()
	push_error(message)


func skip_splash() -> void:
	if _transitioning or _scene_opened:
		return
	if _load_failed:
		_begin_menu_load()
	_skip_requested = true
	# Input cannot shorten the requested nine-second intro, including fade-out.
	var earliest_fade := maxf(0.0, minimum_intro_duration - fade_out_duration)
	if _menu_scene == null or _elapsed < earliest_fade:
		return
	_transitioning = true
	if _sequence_tween != null and _sequence_tween.is_valid():
		_sequence_tween.kill()
	fade_overlay.show()
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(fade_overlay, "modulate:a", 1.0, fade_out_duration)
	fade.tween_callback(_open_main_menu)


func _open_main_menu() -> void:
	if _scene_opened or _menu_scene == null:
		return
	_scene_opened = true
	if scene_change_handler.is_valid():
		scene_change_handler.call(MAIN_MENU_SCENE)
		return
	var error := get_tree().change_scene_to_packed(_menu_scene)
	if error != OK:
		_scene_opened = false
		_report_load_failure("Unable to open the HistoryRoll Main Menu: %s" % error_string(error))


func _update_layout() -> void:
	if not is_node_ready() or size.x <= 0.0 or size.y <= 0.0:
		return
	var safe := Rect2(Vector2.ZERO, size).grow(-minf(24.0, size.x * 0.022))
	if OS.has_feature("android"):
		var screen_size := Vector2(DisplayServer.screen_get_size())
		var device_safe := Rect2(DisplayServer.get_display_safe_area())
		if screen_size.x > 0.0 and screen_size.y > 0.0 and device_safe.has_area():
			safe = Rect2(device_safe.position / screen_size * size, device_safe.size / screen_size * size).grow(-12.0)
	var subject_banner := $Presentation/SubjectBanner as TextureRect
	var loading_banner := $Presentation/LoadingBanner as TextureRect
	var bar_frame := $Presentation/LoadingBarFrame as TextureRect
	for control: Control in [logo, explorers, tagline, subject, loading_label, loading_bar, subject_banner, loading_banner, bar_frame]:
		control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	# Fit the complete reference composition, keeping the two PNGs proportional.
	# Lower the old font minimum before assigning smaller portrait rectangles.
	for caption: Label in [tagline, subject, loading_label]:
		caption.add_theme_font_size_override("font_size", 12)
	# Fit the reference from the available portrait height, preserving each asset's
	# aspect ratio while reserving room for the complete road and loading controls.
	var factor := safe.size.x / 1086.0
	var board_width := 1120.0 * factor
	var board_scale := board_width / BoardArtwork.ART_SIZE.x
	var palace_to_road := (BoardArtwork.ROAD_TOP - BoardArtwork.CASTLE_RECT.position.y) * board_scale
	var road_height := (BoardArtwork.ART_SIZE.y - BoardArtwork.ROAD_TOP) * board_scale
	var bar_height := maxf(18.0, 46.0 * factor)
	var other_height := 176.0 * factor + palace_to_road + road_height + bar_height
	var logo_texture_size := logo.texture.get_size()
	var logo_fit := minf(950.0 * factor / logo_texture_size.x,
		maxf(1.0, safe.size.y - other_height) / logo_texture_size.y)
	logo.size = logo_texture_size * logo_fit
	# Match the scenery horizon on tall phones while keeping the complete stack
	# inside the safe area. The palace now stands on grass, without a reflection.
	var latest_top := maxf(safe.position.y, safe.end.y - logo.size.y - other_height)
	var desired_top := size.y * 0.60 - logo.size.y - 148.0 * factor - palace_to_road
	var top := clampf(desired_top, safe.position.y, latest_top)
	var center_x := safe.get_center().x
	logo.position = Vector2(center_x - logo.size.x * 0.5, top)
	tagline.position = Vector2(center_x - 830.0 * factor * 0.5, logo.position.y + logo.size.y + 6.0 * factor)
	tagline.size = Vector2(830.0, 68.0) * factor
	_fit_caption(tagline, 52.0 * factor)
	subject_banner.position = Vector2(center_x - 980.0 * factor * 0.5, tagline.position.y + tagline.size.y + 8.0 * factor)
	subject_banner.size = Vector2(980.0, 64.0) * factor
	subject.position = subject_banner.position + Vector2(subject_banner.size.x * 0.03, 0.0)
	subject.size = subject_banner.size * Vector2(0.94, 1.0)
	_fit_caption(subject, 40.0 * factor)
	# Keep the existing Explorers and Castle names for scene/script compatibility.
	var palace_top := subject_banner.position.y + subject_banner.size.y + 2.0 * factor
	explorers.size = Vector2(board_width, BoardArtwork.ART_SIZE.y * board_scale)
	explorers.position = Vector2(center_x - board_width * 0.5,
		palace_top - BoardArtwork.CASTLE_RECT.position.y * board_scale)
	bar_frame.size = Vector2(810.0 * factor, bar_height)
	bar_frame.position = Vector2(center_x - bar_frame.size.x * 0.5,
		explorers.position.y + explorers.size.y + 28.0 * factor)
	# Keep fill minimums proportional; fixed 10 px borders overflow phone bars.
	var fill_style := loading_bar.get_theme_stylebox("fill") as StyleBoxTexture
	fill_style.texture_margin_left = 20.0 * factor
	fill_style.texture_margin_right = 20.0 * factor
	fill_style.texture_margin_top = 10.0 * factor
	fill_style.texture_margin_bottom = 10.0 * factor
	var caption_style := tagline.get_theme_stylebox("normal") as StyleBoxTexture
	caption_style.texture_margin_left = 32.0 * factor
	caption_style.texture_margin_right = 32.0 * factor
	caption_style.texture_margin_top = 8.0 * factor
	caption_style.texture_margin_bottom = 8.0 * factor
	var inset := maxf(2.0, bar_frame.size.y * 0.17)
	loading_bar.size = bar_frame.size - Vector2.ONE * inset * 2.0
	loading_bar.position = bar_frame.position + Vector2.ONE * inset
	# Error/retry feedback stays usable, while the normal loading caption is hidden.
	loading_banner.size = Vector2(740.0, 68.0) * factor
	loading_banner.position = safe.get_center() - loading_banner.size * 0.5
	loading_label.position = loading_banner.position + Vector2(loading_banner.size.x * 0.04, 0.0)
	loading_label.size = loading_banner.size * Vector2(0.92, 1.0)
	_fit_caption(loading_label, 38.0 * factor)
	_set_logo_pivot()


func _fit_caption(label: Label, requested_size: float) -> void:
	var font_size := maxi(14, roundi(requested_size))
	var font := label.get_theme_font("font")
	while font_size > 12 and (
		font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > label.size.x - 8.0
		or font.get_height(font_size) > label.size.y * 0.92
	):
		font_size -= 1
	label.add_theme_font_size_override("font_size", font_size)


func _set_logo_pivot() -> void:
	logo.pivot_offset = logo.size * 0.5
