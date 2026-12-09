extends SceneTree

const AudioManagerScript = preload("res://audio_manager.gd")
const MainMenuScene = preload("res://main_menu_tscn.tscn")
const LevelSelectionScene = preload("res://level_selection.tscn")
const ProgressManagerScript = preload("res://progress_manager.gd")
const TEST_PROGRESS_PATH := "user://historyroll_button_click_test.json"

var _passed := 0
var _failed := 0
var _audio: Node
var _capture: AudioEffectCapture
var _bus := -1
var _effect_index := -1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_audio = root.get_node("AudioManager")
	var saved_sfx: bool = _audio.is_sfx_enabled()
	var saved_music: bool = _audio.is_music_enabled()
	var saved_touch_emulation := Input.emulate_mouse_from_touch
	_audio.set_sfx_enabled(true, false)
	_audio.play_music(AudioManagerScript.MAIN_MENU_TRACK, 0.0)
	var music_stream: AudioStream = _audio._player.stream
	_capture = AudioEffectCapture.new()
	_capture.buffer_length = 1.0
	_bus = AudioServer.get_bus_index("SFX")
	_effect_index = AudioServer.get_bus_effect_count(_bus)
	AudioServer.add_bus_effect(_bus, _capture)
	Input.emulate_mouse_from_touch = true
	await create_timer(0.35).timeout

	var fixture := Control.new()
	root.add_child(fixture)
	var button := Button.new()
	button.text = "Click test"
	button.position = Vector2(100, 220)
	button.size = Vector2(240, 100)
	fixture.add_child(button)
	await process_frame
	await _exercise(button, "mouse", "ordinary Button mouse")
	await _exercise(button, "touch", "ordinary Button touch")
	await _exercise(button, "keyboard", "ordinary Button keyboard")
	# Registering again cannot create another callback or double the sound.
	_audio._register_button_click(button)
	_audio._register_button_click(button)
	await _exercise(button, "mouse", "idempotent registration")

	button.disabled = true
	await _prepare_capture()
	await _input(button, "mouse", true)
	await _input(button, "mouse", false)
	await create_timer(0.08).timeout
	_check(_active_players() == 0 and _captured_peak() < 0.0001, "disabled button produces no click audio")
	button.disabled = false
	button.hide()
	await _prepare_capture()
	button.button_down.emit()
	await create_timer(0.08).timeout
	_check(_active_players() == 0 and _captured_peak() < 0.0001, "hidden button produces no click audio")
	button.show()

	_audio.set_sfx_enabled(false, false)
	await _prepare_capture()
	await _input(button, "touch", true)
	await _input(button, "touch", false)
	await create_timer(0.08).timeout
	_check(_active_players() == 0 and _captured_peak() < 0.0001, "Sound Effects OFF blocks touchscreen click audio")
	_audio.set_sfx_enabled(true, false)
	_audio.set_music_enabled(false, false)
	await _exercise(button, "mouse", "Music OFF with Sound Effects ON")
	_check(not _audio.is_music_enabled(), "click playback does not re-enable music")
	_audio.set_music_enabled(true, false)

	# Help/Back sometimes relay pressed to another button. Only physical down
	# should sound; a programmatic relay must never play the click twice.
	var relay := Button.new()
	fixture.add_child(relay)
	button.pressed.connect(func() -> void: relay.pressed.emit())
	await _exercise(button, "mouse", "programmatic pressed relay")
	button.queue_free()
	await process_frame
	var texture_button := TextureButton.new()
	texture_button.texture_normal = load("res://assets/story/playback_button.svg")
	texture_button.ignore_texture_size = true
	texture_button.stretch_mode = TextureButton.STRETCH_SCALE
	texture_button.position = Vector2(100, 220)
	texture_button.size = Vector2(240, 100)
	fixture.add_child(texture_button)
	await process_frame
	await _exercise(texture_button, "mouse", "dynamically added TextureButton mouse")
	await _exercise(texture_button, "touch", "dynamically added TextureButton touch")
	fixture.queue_free()
	await process_frame

	# Native presses on the actual scenes catch duplicate legacy menu hooks
	# and confirm navigation still receives the original pressed signal.
	var menu = MainMenuScene.instantiate()
	var requested: Array[String] = []
	menu.scene_change_handler = func(path: String) -> void: requested.append(path)
	root.add_child(menu)
	await process_frame
	await process_frame
	await _exercise(menu.start_button, "mouse", "actual Main Menu Start button")
	_check(requested == ["res://player_name_entry.tscn"], "Main Menu navigation receives one native click")
	menu.queue_free()
	await process_frame
	var progress = ProgressManagerScript.new()
	progress.save_path = TEST_PROGRESS_PATH
	var levels = LevelSelectionScene.instantiate()
	levels.progress_manager = progress
	requested.clear()
	levels.scene_change_handler = func(path: String) -> void: requested.append(path)
	root.add_child(levels)
	await process_frame
	await process_frame
	await _exercise(levels.back_button, "touch", "actual Level Selection Back button")
	_check(requested == ["res://main_menu_tscn.tscn"], "Level Selection Back navigation receives one touch")
	levels.queue_free()
	await process_frame
	progress.free()
	_check(_audio._player.stream == music_stream, "buttons and scene changes retain the original background music stream")

	await create_timer(0.3).timeout
	_check(_active_players() == 0, "click audio finishes naturally without looping")
	AudioServer.remove_bus_effect(_bus, _effect_index)
	_capture = null
	_audio.set_sfx_enabled(saved_sfx, false)
	_audio.set_music_enabled(saved_music, false)
	Input.emulate_mouse_from_touch = saved_touch_emulation
	if FileAccess.file_exists(TEST_PROGRESS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS_PATH))
	print("Button click audio tests: %d passed, %d failed." % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _exercise(button: BaseButton, kind: String, label: String) -> void:
	await _prepare_capture()
	var presses := [0]
	var count_press := func() -> void: presses[0] += 1
	button.pressed.connect(count_press)
	await _input(button, kind, true)
	_check(_active_players() == 1, label + " starts exactly one immediate sound")
	var installed := false
	for player: AudioStreamPlayer in _audio._sfx_players:
		if player.playing and player.stream is AudioStreamOggVorbis:
			var stream := player.stream as AudioStreamOggVorbis
			installed = stream.resource_path == AudioManagerScript.BUTTON_CLICK_SFX and not stream.loop and absf(stream.get_length() - 0.245) < 0.01
	_check(installed, label + " uses the actual short reference Ogg, not fallback")
	await _input(button, kind, false)
	await create_timer(0.09).timeout
	var peak := _captured_peak()
	_check(peak > 0.02 and peak < 1.0, label + " reaches the SFX bus with unclipped audio")
	_check(presses[0] == 1, label + " preserves one button action")
	_check(_active_players() <= 1, label + " release does not play a second click")
	print("Click capture %s: peak %.4f" % [label, peak])
	button.pressed.disconnect(count_press)


func _prepare_capture() -> void:
	for player: AudioStreamPlayer in _audio._sfx_players:
		player.stop()
	await create_timer(0.3).timeout
	_capture.clear_buffer()


func _input(button: BaseButton, kind: String, down: bool) -> void:
	var center := root.get_final_transform() * button.get_global_rect().get_center()
	if kind == "touch":
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = center
		touch.pressed = down
		Input.parse_input_event(touch)
	elif kind == "keyboard":
		button.grab_focus()
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.pressed = down
		Input.parse_input_event(key)
	else:
		if down:
			var motion := InputEventMouseMotion.new()
			motion.position = center
			Input.parse_input_event(motion)
		var click := InputEventMouseButton.new()
		click.position = center
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		Input.parse_input_event(click)
	await process_frame


func _active_players() -> int:
	var count := 0
	for player: AudioStreamPlayer in _audio._sfx_players:
		if player.playing:
			count += 1
	return count


func _captured_peak() -> float:
	var peak := 0.0
	for sample: Vector2 in _capture.get_buffer(_capture.get_frames_available()):
		peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
	return peak


func _check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + message)
