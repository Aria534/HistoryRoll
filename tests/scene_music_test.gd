extends SceneTree

const ProgressScript = preload("res://progress_manager.gd")
const AudioScript = preload("res://audio_manager.gd")
const TEST_SETTINGS := "user://historyroll_scene_music_test.cfg"
const TEST_PROGRESS := "user://historyroll_scene_music_test.json"

var passed := 0
var failed := 0
var audio: Node
var saved_music := true
var saved_sfx := true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	audio = get_root().get_node("AudioManager")
	saved_music = audio.is_music_enabled()
	saved_sfx = audio.is_sfx_enabled()
	for enabled: bool in [true, false]:
		_write_settings(enabled)
		await _test_loading_handoff(enabled)
		await _test_scene("res://settings.tscn", AudioScript.MAIN_MENU_TRACK, enabled)
		await _test_scene("res://player_name_entry.tscn", AudioScript.MAIN_MENU_TRACK, enabled)
		await _test_scene("res://certificate.tscn", AudioScript.MAIN_MENU_TRACK, enabled)
		await _test_scene("res://character_unlock.tscn", AudioScript.MAIN_MENU_TRACK, enabled)
		await _test_scene("res://level_selection.tscn", AudioScript.MAIN_MENU_TRACK, enabled)
		await _test_scene("res://hero_cards.tscn", AudioScript.MAIN_MENU_TRACK, enabled)
		await _test_scene("res://gameplay_placeholder.tscn", AudioScript.MAIN_MENU_TRACK, enabled)
		await _test_scene("res://story_mode.tscn", AudioScript.MAIN_MENU_TRACK, enabled)
		await _test_all_board_music(enabled)
		await _test_story_ending(enabled)
	audio.stop_music(0.0)
	audio.set_music_enabled(saved_music, false)
	audio.set_sfx_enabled(saved_sfx, false)
	_cleanup()
	await process_frame
	await process_frame
	print("Scene music tests: %d passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func _prepare_audio(enabled: bool) -> void:
	audio.stop_music(0.0)
	audio.set_music_enabled(enabled, false)


func _new_progress():
	var progress = ProgressScript.new()
	progress.save_path = TEST_PROGRESS
	progress.selected_level = 1
	progress.selected_story_level = 1
	return progress


func _test_loading_handoff(enabled: bool) -> void:
	_prepare_audio(enabled)
	var splash = load("res://splash_screen.tscn").instantiate()
	splash.hold_duration = 60.0
	get_root().add_child(splash)
	await create_timer(0.7).timeout
	_check_music(AudioScript.MAIN_MENU_TRACK, enabled, "loading")
	_check(is_equal_approx(splash.minimum_intro_duration, 9.0), "music keeps the nine-second loading requirement")
	if enabled:
		await _check_music_signal()
	var player := audio.get_node("MusicPlayer") as AudioStreamPlayer
	var original_stream := player.stream
	var original_position := player.get_playback_position()
	var menu = load("res://main_menu_tscn.tscn").instantiate()
	get_root().add_child(menu)
	await create_timer(0.12).timeout
	_check_music(AudioScript.MAIN_MENU_TRACK, enabled, "Main Menu after loading")
	_check(player.stream == original_stream, "loading and Main Menu share the same loaded track")
	if enabled:
		_check(player.get_playback_position() >= original_position, "Main Menu does not restart the loading soundtrack")
	# The actual menu scenes must keep the same playback through Choose Your
	# Level and back; matching a resource alone does not prove it did not restart.
	var progress = _new_progress()
	for scene_path: String in ["res://player_name_entry.tscn", "res://level_selection.tscn", "res://main_menu_tscn.tscn"]:
		var previous_position := player.get_playback_position()
		var screen = load(scene_path).instantiate()
		if scene_path != "res://main_menu_tscn.tscn":
			screen.progress_manager = progress
		get_root().add_child(screen)
		await create_timer(0.12).timeout
		var context := scene_path.get_file() + " menu handoff"
		_check_music(AudioScript.MAIN_MENU_TRACK, enabled, context)
		_check(player.stream == original_stream, context + " keeps the same Ogg stream")
		if enabled:
			_check(player.get_playback_position() >= previous_position,
				context + " continues playback without restarting")
		screen.queue_free()
		await process_frame
		await process_frame
	progress.free()
	menu.queue_free()
	splash.queue_free()
	await process_frame
	await process_frame


func _test_scene(scene_path: String, track_path: String, enabled: bool) -> void:
	_prepare_audio(enabled)
	var progress = _new_progress()
	if scene_path == "res://character_unlock.tscn":
		# A valid reward fixture, isolated from the real player save.
		progress.board_completed_levels.assign([1])
		progress.completed_story_chapters.assign([1])
		progress.pending_progression_level = 1
		progress.progression_stage = progress.STAGE_CHARACTER_UNLOCK
	var screen = load(scene_path).instantiate()
	if scene_path == "res://settings.tscn":
		screen.settings_path = TEST_SETTINGS
	else:
		screen.progress_manager = progress
	get_root().add_child(screen)
	await create_timer(0.7).timeout
	_check_music(track_path, enabled, scene_path.get_file())
	if scene_path == "res://settings.tscn":
		screen.help_button.pressed.emit()
		await process_frame
		_check(screen.how_to_play_overlay.visible and audio.get_current_track_path() == track_path,
			"Settings How to Play keeps the same soundtrack")
		screen.close_help_button.pressed.emit()
	elif scene_path == "res://level_selection.tscn":
		screen.help_button.pressed.emit()
		await process_frame
		_check(screen.help_overlay.visible and audio.get_current_track_path() == track_path,
			"Level Selection How to Play keeps the same soundtrack")
		screen.close_help_button.pressed.emit()
	elif scene_path == "res://story_mode.tscn":
		_check(not screen.music_player.playing and screen.procedural_music_playback == null,
			"cinematic Story Mode does not create a second background score")
		_check(screen.voice_player.playing, "cinematic narration still plays on its separate bus")
		screen.pause_button.pressed.emit()
		_check(not audio.is_music_playing(), "cinematic Pause also pauses the shared soundtrack")
		screen.pause_button.pressed.emit()
		_check(audio.is_music_playing() == enabled, "cinematic Resume respects the saved Music setting")
	elif scene_path == "res://character_unlock.tscn":
		_check(not screen.has_error and progress.highest_unlocked_level == 1,
			"unlock music preserves the valid reward flow and does not unlock the next level early")
		screen.continue_button.pressed.emit()
		_check(progress.progression_stage == progress.STAGE_LEVEL_UNLOCK,
			"the existing character Continue still opens level-unlock confirmation")
		_check_music(track_path, enabled, "level-unlock confirmation")
	screen.queue_free()
	await process_frame
	await process_frame
	progress.free()


func _test_all_board_music(enabled: bool) -> void:
	_prepare_audio(enabled)
	audio.play_music(AudioScript.MAIN_MENU_TRACK, 0.0)
	await create_timer(0.12).timeout
	var player := audio.get_node("MusicPlayer") as AudioStreamPlayer
	var original_stream := player.stream
	for level_id: int in range(1, 7):
		var progress = _new_progress()
		progress.selected_level = level_id
		progress.highest_unlocked_level = 6
		var previous_position := player.get_playback_position()
		var board = load("res://gameplay_placeholder.tscn").instantiate()
		board.progress_manager = progress
		get_root().add_child(board)
		await create_timer(0.12).timeout
		_check_music(AudioScript.MAIN_MENU_TRACK, enabled, "Level %d board" % level_id)
		_check(player.stream == original_stream, "Level %d board keeps the same shared stream" % level_id)
		if enabled:
			_check(player.get_playback_position() >= previous_position, "Level %d board does not restart music" % level_id)
		previous_position = player.get_playback_position()
		# Exercise results using an isolated completion fixture, without touching
		# the real player's levels or changing any movement/dice rules.
		board._complete_level()
		await create_timer(0.12).timeout
		_check_music(AudioScript.MAIN_MENU_TRACK, enabled, "Level %d results" % level_id)
		_check(player.stream == original_stream, "Level %d results keep the same shared stream" % level_id)
		if enabled:
			_check(player.get_playback_position() >= previous_position, "Level %d results do not restart music" % level_id)
		board.queue_free()
		await process_frame
		await process_frame
		progress.free()


func _test_story_ending(enabled: bool) -> void:
	_prepare_audio(enabled)
	var progress = _new_progress()
	var story = load("res://hero_story_video_player.tscn").instantiate()
	story.progress_manager = progress
	var requested: Array[String] = []
	story.scene_change_handler = func(path: String) -> void: requested.append(path)
	get_root().add_child(story)
	await process_frame
	story._show_ending(false)
	await create_timer(0.7).timeout
	_check_music(AudioScript.MAIN_MENU_TRACK, enabled, "Story ending / coming-soon screen")
	_check(not progress.is_story_watched(1), "ending music does not mark an unwatched story complete")
	var player := audio.get_node("MusicPlayer") as AudioStreamPlayer
	var original_stream := player.stream
	var original_position := player.get_playback_position()
	story.video_available = true
	story._on_replay_pressed()
	var paused_position := player.get_playback_position()
	await create_timer(0.15).timeout
	_check(not audio.is_music_playing() and audio.get_current_track_path() == AudioScript.MAIN_MENU_TRACK
		and player.stream == original_stream, "Replay pauses the shared music while preserving its stream")
	_check(absf(player.get_playback_position() - paused_position) < 0.03,
		"video playback holds the shared music at its paused position")
	story._show_ending(false)
	await create_timer(0.7).timeout
	_check_music(AudioScript.MAIN_MENU_TRACK, enabled, "Story ending after Replay")
	_check(player.stream == original_stream, "video ending resumes the original shared stream")
	if enabled:
		_check(player.get_playback_position() >= original_position, "video ending resumes without restarting the soundtrack")
	story._on_back_pressed()
	_check(requested == ["res://hero_cards.tscn"], "Story Back keeps the existing Hero Cards destination")
	story.queue_free()
	await process_frame
	await process_frame
	progress.free()


func _check_music(expected_path: String, enabled: bool, context: String) -> void:
	var player := audio.get_node("MusicPlayer") as AudioStreamPlayer
	_check(audio.get_current_track_path() == expected_path, context + " selects the correct background track")
	_check(audio.is_music_enabled() == enabled and audio.is_music_playing() == enabled,
		context + " respects Music " + ("ON" if enabled else "OFF"))
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) == not enabled,
		context + " preserves the Music bus mute state")
	_check(player.bus == "Music" and audio.get_child_count() == 1 + AudioScript.SFX_POOL_SIZE,
		context + " keeps one global music player separate from SFX")
	_check(audio.is_sfx_enabled() == saved_sfx, context + " does not change Sound Effects")
	if enabled:
		_check(player.volume_db > -12.0, context + " completes its audible fade-in")


func _check_music_signal() -> void:
	var music_bus := AudioServer.get_bus_index("Music")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 0.3
	var effect_index := AudioServer.get_bus_effect_count(music_bus)
	AudioServer.add_bus_effect(music_bus, capture)
	await create_timer(0.2).timeout
	var samples := capture.get_buffer(capture.get_frames_available())
	var peak := 0.0
	for sample: Vector2 in samples:
		peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
	AudioServer.remove_bus_effect(music_bus, effect_index)
	_check(not samples.is_empty() and peak > 0.001 and peak < 1.0,
		"loading produces non-silent, unclipped audio through the actual Music bus")
	print("Captured loading Music bus: %d frames, peak %.4f." % [samples.size(), peak])


func _write_settings(enabled: bool) -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "music_enabled", enabled)
	config.set_value("audio", "sfx_enabled", saved_sfx)
	_check(config.save(TEST_SETTINGS) == OK, "scene music preferences use an isolated test settings file")


func _check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for path: String in [TEST_SETTINGS, TEST_PROGRESS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
