extends SceneTree

const AudioManagerScript = preload("res://audio_manager.gd")
const TEST_SETTINGS_PATH := "user://historyroll_audio_manager_test.cfg"
const TEST_TRACK_A := "user://historyroll_test_track_a.tres"
const TEST_TRACK_B := "user://historyroll_test_track_b.tres"

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	_create_silent_track(TEST_TRACK_A)
	_create_silent_track(TEST_TRACK_B)

	var manager = AudioManagerScript.new()
	manager.settings_path = TEST_SETTINGS_PATH
	get_root().add_child(manager)
	await process_frame

	_check(AudioServer.get_bus_index("Music") >= 0, "Music bus is available")
	_check(AudioServer.get_bus_index("SFX") >= 0, "SFX bus is available")
	_check(manager.get_child_count() == 1 + AudioManagerScript.SFX_POOL_SIZE, "one music player and a reusable SFX pool are created")
	_check(manager.is_music_enabled(), "music defaults to enabled when no setting exists")
	var menu_started: bool = manager.play_music(AudioManagerScript.MAIN_MENU_TRACK, 0.0)
	var menu_stream := manager.get_child(0).stream as AudioStreamOggVorbis
	_check(menu_started and menu_stream != null and not manager.is_using_fallback_music(), "Main Menu loads the installed Ogg soundtrack instead of fallback music")
	_check(menu_stream != null and absf(menu_stream.get_length() - 80.0) < 0.02, "the custom 32-bar instrumental lasts exactly 80 seconds")
	_check(menu_stream != null and menu_stream.loop, "installed menu excerpt loops through the existing AudioManager")
	await create_timer(0.12).timeout
	var music_player := manager.get_child(0) as AudioStreamPlayer
	var original_serial: int = manager._transition_serial
	var original_position := music_player.get_playback_position()
	for role: String in [AudioManagerScript.LEVEL_SELECT_TRACK, AudioManagerScript.GAMEPLAY_TRACK, AudioManagerScript.VICTORY_TRACK]:
		_check(manager.play_music(role, 0.6) and manager.get_current_track_path() == AudioManagerScript.MAIN_MENU_TRACK,
			"built-in role %s resolves to the shared soundtrack" % role.get_file())
		_check(music_player.stream == menu_stream and manager._transition_serial == original_serial
			and music_player.get_playback_position() >= original_position,
			"role %s keeps the same player position without a new fade or restart" % role.get_file())
	music_player.seek(music_player.stream.get_length() - 0.1)
	await create_timer(0.35).timeout
	_check(manager.is_music_playing() and music_player.get_playback_position() < 1.0,
		"actual Ogg playback wraps to the beginning at the installed track loop boundary")
	music_player.seek(1.0)
	await create_timer(0.08).timeout
	manager.set_music_paused(true)
	var paused_position := music_player.get_playback_position()
	await create_timer(0.12).timeout
	_check(not manager.is_music_playing() and music_player.stream == menu_stream,
		"temporary video pause keeps the shared stream loaded without audible music")
	_check(absf(music_player.get_playback_position() - paused_position) < 0.03,
		"temporary video pause freezes the actual Ogg playback position")
	manager.set_music_paused(false)
	await create_timer(0.08).timeout
	_check(manager.is_music_playing() and music_player.get_playback_position() >= paused_position,
		"ending the video pause resumes the same Ogg position")
	manager.set_music_paused(true)
	manager.set_music_enabled(false, false)
	_check(not manager.is_music_playing(), "Music OFF remains silent during a video pause")
	manager.set_music_enabled(true, false)
	_check(not manager.is_music_playing(), "Music ON cannot start playback while the video pause is active")
	manager.set_music_paused(false)
	_check(manager.is_music_playing(), "the enabled soundtrack resumes only after the video pause ends")
	menu_stream = null
	var fallback_started: bool = manager.play_music("user://historyroll_missing_music_test.ogg", 0.0)
	_check(fallback_started and manager.is_using_fallback_music(), "missing OGG files use audible built-in fallback music")
	_check(manager.is_music_playing(), "fallback music starts when Music is ON")
	var fallback_peak := 0.0
	for sample_index: int in range(400):
		fallback_peak = maxf(fallback_peak, absf(manager._sample_fallback_music(float(sample_index) / 200.0, "main_menu")))
	_check(fallback_peak >= 0.10 and fallback_peak <= 0.28, "fallback music has a clear but clipping-safe output level")
	await _check_reference_effect(manager, true)
	await _check_reference_effect(manager, false)
	var correct_stream := manager._get_fallback_sfx("correct")
	var incorrect_stream := manager._get_fallback_sfx("incorrect")
	_check(correct_stream.data.size() > 1000 and incorrect_stream.data.size() > 1000, "offline answer sounds contain generated PCM audio")

	var first_started: bool = manager.play_music(TEST_TRACK_A, 0.0)
	_check(first_started and manager.get_current_track_path() == TEST_TRACK_A, "a requested track starts")
	_check(manager.is_music_playing(), "the enabled track is playing")
	var original_stream: AudioStream = manager.get_child(0).stream
	var same_track_result: bool = manager.play_music(TEST_TRACK_A, 0.0)
	_check(same_track_result and manager.get_child(0).stream == original_stream, "requesting the same track does not reload or restart it")

	var second_started: bool = manager.play_music(TEST_TRACK_B, 0.0)
	_check(second_started and manager.get_current_track_path() == TEST_TRACK_B, "changing roles replaces the previous track")
	_check(manager.get_child_count() == 1 + AudioManagerScript.SFX_POOL_SIZE, "track changes cannot create overlapping music players")
	_check(int(manager.get_child(0).stream.loop_mode) == AudioStreamWAV.LOOP_FORWARD, "background tracks are configured to loop")

	var sfx_bus := AudioServer.get_bus_index("SFX")
	var previous_sfx_mute := AudioServer.is_bus_mute(sfx_bus) if sfx_bus >= 0 else false
	manager.set_music_enabled(false, true)
	_check(not manager.is_music_enabled() and not manager.is_music_playing(), "Music OFF stops global playback")
	_check(sfx_bus < 0 or AudioServer.is_bus_mute(sfx_bus) == previous_sfx_mute, "Music OFF does not change SFX")
	var config := ConfigFile.new()
	_check(config.load(TEST_SETTINGS_PATH) == OK and not bool(config.get_value("audio", "music_enabled", true)), "Music OFF persists in the existing config format")

	var selected_while_muted: bool = manager.play_music(TEST_TRACK_A, 0.0)
	_check(selected_while_muted and manager.get_current_track_path() == TEST_TRACK_A and not manager.is_music_playing(), "scene changes select tracks without audible playback while Music is OFF")
	manager.set_music_enabled(true, false)
	_check(manager.is_music_playing(), "Music ON resumes the track requested by the current scene")
	manager.set_sfx_enabled(false, true)
	_check(not manager.play_correct_answer() and not manager.play_incorrect_answer(), "Sound Effects OFF blocks both installed answer effects")
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "Sound Effects OFF mutes the SFX bus")
	_check(config.load(TEST_SETTINGS_PATH) == OK and not bool(config.get_value("audio", "sfx_enabled", true)), "Sound Effects OFF persists in the existing config format")
	manager.set_sfx_enabled(true, false)

	manager.stop_music(0.0)
	_check(manager.get_current_track_path().is_empty() and not manager.is_music_playing(), "stop_music clears the active track")
	original_stream = null
	correct_stream = null
	incorrect_stream = null
	manager.queue_free()
	manager = null
	await process_frame
	await process_frame
	_cleanup()
	call_deferred("_finish")


func _check_reference_effect(manager: Node, correct: bool) -> void:
	for player: AudioStreamPlayer in manager._sfx_players:
		player.stop()
	var role := "correct" if correct else "incorrect"
	var expected_path: String = AudioManagerScript.CORRECT_ANSWER_SFX if correct else AudioManagerScript.INCORRECT_ANSWER_SFX
	var music_stream: AudioStream = manager.get_child(0).stream
	var bus := AudioServer.get_bus_index("SFX")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1.0
	var effect_index := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, capture)
	var started: bool = manager.play_correct_answer() if correct else manager.play_incorrect_answer()
	_check(started and manager.get_last_sfx_role() == role, role + " answers start their feedback sound immediately")
	var active: AudioStreamPlayer
	for player: AudioStreamPlayer in manager._sfx_players:
		if player.playing and player.stream != null and player.stream.resource_path == expected_path:
			active = player
	_check(active != null and active.stream is AudioStreamOggVorbis, role + " uses the installed reference Ogg rather than the generated fallback")
	if active != null:
		var stream := active.stream as AudioStreamOggVorbis
		_check(stream != null and not stream.loop and stream.get_length() > 0.25 and stream.get_length() < 2.0, role + " cue has no video intro silence and does not loop")
		await create_timer(0.25).timeout
		var samples := capture.get_buffer(capture.get_frames_available())
		var peak := 0.0
		for sample: Vector2 in samples:
			peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
		_check(samples.size() > 1000 and peak > 0.02 and peak < 1.0, role + " reference audio reaches the SFX bus with audible unclipped output")
		await create_timer(stream.get_length() + 0.1).timeout
		_check(not active.playing, role + " reference cue finishes naturally after one play")
		print("Reference %s cue: %.3f seconds, captured peak %.4f." % [role, stream.get_length(), peak])
	_check(manager.get_child(0).stream == music_stream, role + " cue leaves background music unchanged")
	AudioServer.remove_bus_effect(bus, effect_index)


func _finish() -> void:
	print("AudioManager tests: %d passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func _create_silent_track(path: String) -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = 8000
	stream.stereo = false
	var data := PackedByteArray()
	data.resize(8000)
	data.fill(128)
	stream.data = data
	ResourceSaver.save(stream, path)


func _check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
		print("PASS: %s" % message)
	else:
		failed += 1
		push_error("FAIL: %s" % message)


func _cleanup() -> void:
	for path: String in [TEST_SETTINGS_PATH, TEST_TRACK_A, TEST_TRACK_B]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
