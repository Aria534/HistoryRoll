extends SceneTree

const MainMenuScene = preload("res://main_menu_tscn.tscn")
const SettingsScene = preload("res://settings.tscn")
const ProgressManagerScript = preload("res://progress_manager.gd")
const TEST_PROGRESS_PATH := "user://historyroll_main_menu_progress_test.json"
const TEST_SETTINGS_PATH := "user://historyroll_main_menu_settings_test.cfg"

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup_settings()
	var audio_manager: Node = get_root().get_node_or_null("AudioManager")
	var saved_music: bool = audio_manager.is_music_enabled()
	var saved_sfx: bool = audio_manager.is_sfx_enabled()
	audio_manager.set_music_enabled(true, false)
	await _test_main_menu_viewport(Vector2i(720, 1280))
	await _test_main_menu_viewport(Vector2i(941, 1672))
	await _test_main_menu_viewport(Vector2i(1080, 1920))
	await _test_main_menu_viewport(Vector2i(1080, 2340))
	await _test_main_menu_viewport(Vector2i(1080, 2400))
	await _test_main_menu_viewport(Vector2i(1024, 1536))
	await _test_main_menu_viewport(Vector2i(1086, 1448))
	await _test_main_menu_viewport(Vector2i(442, 663))
	await _test_main_menu_viewport(Vector2i(390, 844))
	await _test_progress_counters()
	await _test_touch_entry()
	await _test_settings()
	audio_manager.set_music_enabled(saved_music, false)
	audio_manager.set_sfx_enabled(saved_sfx, false)
	_cleanup_settings()
	print("Main Menu redesign tests: %d passed, %d failed." % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_main_menu_viewport(viewport_size: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var menu = MainMenuScene.instantiate()
	var requested: Array[String] = []
	var exit_state := {"requested": false}
	menu.scene_change_handler = func(path: String) -> void: requested.append(path)
	menu.quit_handler = func() -> void: exit_state["requested"] = true
	viewport.add_child(menu)
	await process_frame
	await process_frame
	var audio_manager: Node = get_root().get_node_or_null("AudioManager")
	var label := "%dx%d" % [viewport_size.x, viewport_size.y]
	_check(audio_manager.get_current_track_path() == "res://assets/audio/music/main_menu.ogg", "%s Main Menu requests its music" % label)
	_check(audio_manager.is_music_playing(), "%s enabled music is playing" % label)
	var music_stream: AudioStream = audio_manager._player.stream
	menu._request_music("res://assets/audio/music/main_menu.ogg")
	_check(audio_manager._player.stream == music_stream, "%s the same music stream is retained" % label)
	_check(menu.size.round() == Vector2(viewport_size), "%s menu fills the portrait viewport" % label)
	_check(not menu.menu_logo.visible, "%s Main Menu title remains hidden" % label)
	_check(menu.menu_logo.texture != null, "%s hidden title artwork is preserved" % label)
	_check(not menu.get_node("AnimatedPlants").visible and not menu.get_node("BoardDecoration").visible, "%s retired decorations do not cover the approved scenery" % label)
	var background: AnimatedSprite2D = menu.get_node("LiveBackground")
	var texture := background.sprite_frames.get_frame_texture("default", 0)
	_check(texture.resource_path.ends_with("rounded_reference/background.png"), "%s uses the separated forest scenery" % label)
	_check(is_equal_approx(background.scale.x, background.scale.y), "%s scenery is not stretched" % label)
	var background_size := texture.get_size() * background.scale
	_check(background_size.x >= viewport_size.x and background_size.y >= viewport_size.y, "%s scenery covers the viewport without black bars" % label)
	_check(background.position.is_equal_approx(Vector2(viewport_size) * 0.5), "%s scenery remains centered" % label)
	var stars: TextureRect = menu.get_node("SkyFill")
	_check(stars.visible and stars.texture.resource_path.ends_with("rounded_reference/shooting_stars.svg"), "%s shooting stars use the existing decoration node" % label)
	_check(stars.mouse_filter == Control.MOUSE_FILTER_IGNORE and _rect_inside(stars.get_global_rect(), viewport_size), "%s star decorations stay inside the screen without intercepting input" % label)
	_check(stars.get_global_rect().position.y + 0.01 >= menu.score_panel.get_global_rect().end.y and stars.get_global_rect().end.y <= menu.start_button.get_global_rect().position.y, "%s stars remain between the counters and signs" % label)
	_check(menu.menu_explorers.visible and _rect_inside(menu.menu_explorers.get_global_rect(), viewport_size), "%s both full-body explorers stay inside the screen" % label)
	_check(menu.menu_explorers.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s explorer art cannot consume menu input" % label)
	_check(menu.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "%s illustrated menu uses smooth filtering" % label)
	_check(_rect_inside(menu.score_panel.get_global_rect(), viewport_size) and _rect_inside(menu.heroes_panel.get_global_rect(), viewport_size), "%s progress panels remain fully visible" % label)
	_check(not menu.score_panel.get_global_rect().intersects(menu.heroes_panel.get_global_rect()), "%s progress panels do not overlap" % label)
	_check(menu.score_panel.get_global_rect().end.y < menu.start_button.position.y, "%s progress panels stay above the buttons" % label)
	_check(menu.hero_segments.get_child_count() == 6, "%s hero indicator has six progress segments" % label)
	for panel: Panel in [menu.score_panel, menu.heroes_panel]:
		var panel_rect := panel.get_global_rect()
		var hud_icon: TextureRect = panel.get_node("Icon")
		var icon_rect := hud_icon.get_global_rect()
		var hud_label: Label = menu.score_label if panel == menu.score_panel else menu.heroes_label
		_check(panel_rect.grow(-panel_rect.size.y * 0.18).encloses(icon_rect), "%s %s icon stays inside the rounded container with visible inset" % [label, panel.name])
		_check(icon_rect.size.y <= panel_rect.size.y * 0.66, "%s %s icon leaves vertical breathing room" % [label, panel.name])
		var text_gap := hud_label.get_global_rect().position.x - icon_rect.end.x
		_check(hud_label.horizontal_alignment == (HORIZONTAL_ALIGNMENT_CENTER if panel == menu.score_panel else HORIZONTAL_ALIGNMENT_LEFT) and text_gap > 0.0 and text_gap < panel_rect.size.y * 0.22, "%s %s text sits directly beside its icon" % [label, panel.name])
	_check(menu.heroes_label.get_global_rect().end.y < menu.hero_segments.get_global_rect().position.y, "%s hero text and six segments remain separate" % label)
	var buttons: Array[TextureButton] = [menu.start_button, menu.hero_cards_button, menu.settings_button, menu.quit_button]
	var previous_rect := Rect2()
	var gap := -1.0
	for index: int in buttons.size():
		var button := buttons[index]
		var rect := button.get_global_rect()
		var caption := button.get_node("Caption") as Label
		var text_size := caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size("font_size"))
		_check(_rect_inside(rect, viewport_size) and rect.size.y + 0.01 >= (44.0 if viewport_size.x < 720 else 64.0), "%s button %d stays visible and touch-friendly" % [label, index + 1])
		_check(rect.size.is_equal_approx(buttons[0].size), "%s button %d has the same dimensions" % [label, index + 1])
		_check(caption.text == menu.BUTTON_LABELS[index], "%s button %d has the approved wording" % [label, index + 1])
		_check(text_size.x <= caption.size.x and text_size.y < rect.size.y, "%s button %d lettering fits its wooden sign" % [label, index + 1])
		var icon := button.get_node("ActionIcon") as TextureRect
		_check(icon.texture != null and icon.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s button %d icon preserves pointer input" % [label, index + 1])
		_check(icon.texture.get_width() >= 128 and icon.texture.get_height() >= 128, "%s button %d icon uses a high-resolution vector import" % [label, index + 1])
		_check(icon.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "%s button %d icon keeps smooth readable outlines" % [label, index + 1])
		_check(icon.get_global_rect().size.x >= (24.0 if viewport_size.x < 720 else 48.0) and icon.get_global_rect().size.y >= (24.0 if viewport_size.x < 720 else 48.0), "%s button %d icon has a clearly visible display area" % [label, index + 1])
		_check(icon.get_global_rect().end.x < caption.get_global_rect().position.x, "%s button %d icon and lettering do not overlap" % [label, index + 1])
		var icon_rect := icon.get_global_rect()
		_check(icon_rect.position.y >= rect.position.y + rect.size.y * 0.18 and icon_rect.end.y <= rect.end.y - rect.size.y * 0.18, "%s button %d icon has top and bottom padding" % [label, index + 1])
		_check(rect.size.y >= rect.size.x * 0.23, "%s button %d has roomier wooden-sign height" % [label, index + 1])
		if index > 0:
			var current_gap := rect.position.y - previous_rect.end.y
			if gap < 0.0:
				gap = current_gap
			_check(not rect.intersects(previous_rect) and current_gap >= 12.0, "%s button rows do not overlap" % label)
			_check(is_equal_approx(gap, current_gap), "%s button rows have equal spacing" % label)
		previous_rect = rect
	_check(buttons[0].position.y >= menu._get_safe_rect().position.y, "%s menu controls begin within the safe area" % label)
	_check(buttons[3].get_global_rect().end.y < menu.menu_explorers.get_global_rect().position.y, "%s Quit remains above the explorer artwork" % label)
	menu._on_button_mouse_entered(buttons[2])
	await create_timer(menu.anim_time + 0.03).timeout
	_check(menu._selected_button == buttons[2] and buttons[2].scale.x > 1.0 and not menu.selection_arrow.visible, "%s the hovered sign enlarges without an extra external arrow" % label)
	var rest: Vector2 = menu._button_rest_positions[buttons[2]]
	menu._on_button_down(buttons[2])
	await create_timer(menu.anim_time + 0.03).timeout
	_check(buttons[2].position.y > rest.y and buttons[2].self_modulate.r < 1.0, "%s pressing shifts and dims the button" % label)
	menu._on_button_up(buttons[2])
	menu._on_button_mouse_exited(buttons[2])
	await create_timer(menu.anim_time + 0.03).timeout
	_check(buttons[2].position.is_equal_approx(rest) and buttons[2].self_modulate == Color.WHITE, "%s release restores the button" % label)
	# Exercise actual GUI hit-testing, including the nonblocking text and scenery.
	var center := buttons[0].get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = center
	viewport.push_input(motion, true)
	var press := InputEventMouseButton.new()
	press.position = center
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	viewport.push_input(press, true)
	var release := InputEventMouseButton.new()
	release.position = center
	release.button_index = MOUSE_BUTTON_LEFT
	viewport.push_input(release, true)
	_check(requested == ["res://player_name_entry.tscn"], "%s mouse/touch-emulation hit-test opens Player Name Entry" % label)
	var routes := ["res://player_name_entry.tscn", "res://hero_cards.tscn", "res://settings.tscn"]
	for index: int in range(3):
		menu._scene_transition_pending = false
		menu._set_buttons_disabled(false)
		requested.clear()
		buttons[index].pressed.emit()
		buttons[index].pressed.emit()
		_check(requested == [routes[index]], "%s %s navigates once" % [label, menu.BUTTON_LABELS[index]])
		menu._scene_transition_pending = false
		menu._set_buttons_disabled(false)
		requested.clear()
		_click(viewport, buttons[index].get_node("ActionIcon").get_global_rect().get_center())
		_check(requested == [routes[index]], "%s clicking the %s icon opens the correct screen" % [label, menu.BUTTON_LABELS[index]])
	menu._scene_transition_pending = false
	menu._set_buttons_disabled(false)
	_click(viewport, menu.quit_button.get_node("ActionIcon").get_global_rect().get_center())
	_check(bool(exit_state["requested"]), "%s Quit icon requests quit" % label)
	menu._scene_transition_pending = false
	menu._set_buttons_disabled(false)
	menu._on_button_mouse_exited(buttons[0])
	menu._select_button(buttons[0])
	await create_timer(menu.anim_time + 0.03).timeout
	await RenderingServer.frame_post_draw
	var capture := viewport.get_texture().get_image()
	var capture_path := ProjectSettings.globalize_path("user://main_menu_%dx%d.png" % [viewport_size.x, viewport_size.y])
	_check(capture != null and not capture.is_empty() and capture.save_png(capture_path) == OK, "%s actual rendered capture is saved" % label)
	# Verify live resize, rather than only correctly sized initial instances.
	viewport.size = Vector2i(720, 1280) if viewport_size.x != 720 else Vector2i(1080, 2400)
	await process_frame
	await process_frame
	_check(_rect_inside(menu.quit_button.get_global_rect(), viewport.size), "%s live resize keeps Quit in bounds" % label)
	menu.queue_free()
	viewport.queue_free()
	await process_frame


func _test_progress_counters() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1024, 1536)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var progress = ProgressManagerScript.new()
	progress.save_path = TEST_PROGRESS_PATH
	var menu = MainMenuScene.instantiate()
	menu.progress_manager = progress
	viewport.add_child(menu)
	await process_frame
	_check(menu.score_label.text == "Score: 0", "fresh menu starts with zero saved score")
	_check(menu.heroes_label.text == "0 / 6 Heroes", "fresh progress has no completed hero levels")
	progress.best_scores = {"1": 100, "2": 330, "3": -50, "4": "invalid", "99": 5000}
	progress.unlocked_characters.append("lapulapu")
	progress.unlocked_characters.append("andres_bonifacio")
	progress.unlocked_characters.append("andres_bonifacio")
	progress.progress_changed.emit()
	_check(menu.heroes_label.text == "0 / 6 Heroes", "unlocked characters and saved scores alone never grant completion stars")
	progress.completed_levels.assign([1, 2, 2, 99])
	progress.progress_changed.emit()
	_check(menu.score_label.text == "Score: 430", "menu totals supported nonnegative saved best scores and ignores invalid values")
	_check(menu.heroes_label.text == "2 / 6 Heroes", "menu counts each completed catalog level once and ignores unsupported records")
	var filled := 0
	for segment: Panel in menu.hero_segments.get_children():
		if segment.self_modulate == Color("FFD737"):
			filled += 1
	_check(filled == 2, "hero progress fills exactly the completed-level count")
	progress.completed_levels.append(3)
	progress.unlocked_characters.assign([progress.DEFAULT_HERO_ID])
	progress.progress_changed.emit()
	_check(menu.heroes_label.text == "3 / 6 Heroes", "new completion updates immediately even when a legacy save lacks character records")
	await RenderingServer.frame_post_draw
	var capture := viewport.get_texture().get_image()
	_check(capture != null and capture.save_png("user://main_menu_reference_1024x1536.png") == OK, "nonzero score and three-hero menu preview is saved")
	progress.best_scores["1"] = 120
	progress.progress_changed.emit()
	_check(menu.score_label.text == "Score: 450", "progress_changed refreshes the score without another scene instance")
	_check(progress.save_progress(), "menu HUD fixture saves through the existing progress system")
	menu.queue_free()
	await process_frame
	progress.free()
	var reloaded = ProgressManagerScript.new()
	reloaded.save_path = TEST_PROGRESS_PATH
	reloaded.load_progress()
	var reopened = MainMenuScene.instantiate()
	reopened.progress_manager = reloaded
	viewport.add_child(reopened)
	await process_frame
	_check(reopened.score_label.text == "Score: 450" and reopened.heroes_label.text == "3 / 6 Heroes", "menu HUD restores the same saved progress after reload")
	reopened.queue_free()
	await process_frame
	reloaded.free()
	viewport.queue_free()
	await process_frame
	if FileAccess.file_exists(TEST_PROGRESS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS_PATH))


func _test_touch_entry() -> void:
	var menu = MainMenuScene.instantiate()
	var requested: Array[String] = []
	menu.scene_change_handler = func(path: String) -> void: requested.append(path)
	get_root().add_child(menu)
	await process_frame
	var was_emulating := Input.emulate_mouse_from_touch
	Input.emulate_mouse_from_touch = true
	var point: Vector2 = get_root().get_final_transform() * menu.start_button.get_global_rect().get_center()
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.index = 0
	touch.pressed = true
	Input.parse_input_event(touch)
	await process_frame
	var release := InputEventScreenTouch.new()
	release.position = point
	release.index = 0
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame
	_check(requested == ["res://player_name_entry.tscn"], "a simulated touch tap opens Player Name Entry through input emulation")
	Input.emulate_mouse_from_touch = was_emulating
	menu.queue_free()
	await process_frame


func _test_settings() -> void:
	var requested_scenes: Array[String] = []
	var settings = SettingsScene.instantiate()
	settings.settings_path = TEST_SETTINGS_PATH
	settings.scene_change_handler = func(path: String): requested_scenes.append(path)
	get_root().add_child(settings)
	await process_frame
	_check(settings.name == "Settings", "Settings scene no longer uses Achievements root")
	_check(settings.music_enabled and settings.sfx_enabled, "audio preferences default to enabled")
	_check(not settings.how_to_play_overlay.visible, "How to Play starts closed")
	settings.help_button.pressed.emit()
	_check(settings.how_to_play_overlay.visible, "question-mark option opens How to Play")
	_check(settings.get_node("%Instructions").text.contains("exact dice roll"), "How to Play contains exact-roll rule")
	settings.close_help_button.pressed.emit()
	_check(not settings.how_to_play_overlay.visible, "How to Play closes")
	settings._on_music_toggled(false)
	settings._on_sfx_toggled(false)
	_check(FileAccess.file_exists(TEST_SETTINGS_PATH), "settings preferences save locally")
	settings.back_button.pressed.emit()
	_check(requested_scenes == ["res://main_menu_tscn.tscn"], "Settings Back returns to Main Menu")
	settings.queue_free()
	await process_frame
	var reloaded = SettingsScene.instantiate()
	reloaded.settings_path = TEST_SETTINGS_PATH
	get_root().add_child(reloaded)
	await process_frame
	_check(not reloaded.music_enabled and not reloaded.sfx_enabled, "audio preferences survive scene reload")
	reloaded.queue_free()
	await process_frame


func _rect_inside(rect: Rect2, viewport_size: Vector2i) -> bool:
	return rect.position.x >= 0.0 and rect.position.y >= 0.0 and rect.end.x <= viewport_size.x and rect.end.y <= viewport_size.y


func _click(viewport: SubViewport, point: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.position = point
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	viewport.push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	viewport.push_input(release, true)


func _cleanup_settings() -> void:
	if FileAccess.file_exists(TEST_SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS_PATH))


func _check(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", description)
	else:
		_failed += 1
		push_error("FAIL: %s" % description)
