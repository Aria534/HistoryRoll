extends Node

## Global music and sound-effects controller.
##
## Scene scripts request a track by path. Only this Autoload owns the music
## player, so changing scenes cannot create overlapping background tracks.

const DEFAULT_SETTINGS_PATH := "user://historyroll_settings.cfg"
const MAIN_MENU_TRACK := "res://assets/audio/music/main_menu.ogg"
const LEVEL_SELECT_TRACK := "res://assets/audio/music/level_select.ogg"
const GAMEPLAY_TRACK := "res://assets/audio/music/gameplay.ogg"
const VICTORY_TRACK := "res://assets/audio/music/victory.ogg"
const BUTTON_CLICK_SFX := "res://assets/audio/sfx/menu_press.ogg"
const CORRECT_ANSWER_SFX := "res://assets/audio/sfx/correct_answer.ogg"
const INCORRECT_ANSWER_SFX := "res://assets/audio/sfx/incorrect_answer.ogg"
const SILENCE_DB := -60.0
const FALLBACK_MIX_RATE := 22050.0
const FALLBACK_GAIN := 2.6
const SFX_POOL_SIZE := 4
const FALLBACK_MELODIES := {
	"main_menu": [72, 76, 79, 76, 74, 77, 81, 79, 72, 76, 79, 84, 81, 79, 77, 74],
	"level_select": [76, 79, 81, 84, 81, 79, 77, 79, 76, 81, 84, 86, 84, 81, 79, 77],
	"gameplay": [69, 72, 76, 72, 67, 71, 74, 71, 69, 72, 77, 76, 74, 71, 67, 71],
	"victory": [72, 76, 79, 84, 79, 84, 88, 84, 81, 84, 88, 91, 88, 84, 81, 79],
}
const FALLBACK_BASS := {
	"main_menu": [48, 48, 53, 55],
	"level_select": [53, 55, 57, 52],
	"gameplay": [45, 48, 43, 47],
	"victory": [48, 53, 55, 48],
}
const FALLBACK_TEMPO := {
	"main_menu": 88.0,
	"level_select": 96.0,
	"gameplay": 104.0,
	"victory": 116.0,
}

@export_range(-40.0, 6.0, 0.5) var music_volume_db := -8.0
@export_range(-40.0, 6.0, 0.5) var sfx_volume_db := -3.0

var settings_path := DEFAULT_SETTINGS_PATH
var music_enabled := true
var sfx_enabled := true
var current_track_path := ""
var last_sfx_role := ""

var _player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _fade_tween: Tween
var _transition_serial := 0
var _music_paused := false
var _reported_missing_tracks: Dictionary = {}
var _fallback_playback: AudioStreamGeneratorPlayback
var _fallback_role := ""
var _fallback_time := 0.0
var _fallback_sfx_cache: Dictionary = {}


func _ready() -> void:
	_ensure_audio_buses()
	_player = AudioStreamPlayer.new()
	_player.name = "MusicPlayer"
	_player.bus = "Music"
	_player.volume_db = SILENCE_DB
	add_child(_player)
	for index: int in range(SFX_POOL_SIZE):
		var sfx_player := AudioStreamPlayer.new()
		sfx_player.name = "SFXPlayer%d" % (index + 1)
		sfx_player.bus = "SFX"
		sfx_player.volume_db = sfx_volume_db
		add_child(sfx_player)
		_sfx_players.append(sfx_player)
	_load_audio_settings()
	_apply_bus_mute()
	# Only the real Autoload registers the global hook. Isolated test managers
	# may own their own players without adding a second click to every button.
	if get_node_or_null("/root/AudioManager") == self:
		get_tree().node_added.connect(_register_button_click)
		for node: Node in get_tree().root.find_children("*", "BaseButton", true, false):
			_register_button_click(node)


func _register_button_click(node: Node) -> void:
	if not node is BaseButton:
		return
	var button := node as BaseButton
	var callback := _on_button_click.bind(button)
	if not button.button_down.is_connected(callback):
		button.button_down.connect(callback)


func _on_button_click(button: BaseButton) -> void:
	# button_down gives immediate mouse, touch and keyboard feedback. Using it
	# also avoids sounds from programmatic pressed relays used by Help/Back.
	if is_instance_valid(button) and not button.disabled and button.is_visible_in_tree():
		play_button_click()


func play_button_click() -> bool:
	return play_sfx(BUTTON_CLICK_SFX, "menu_press")


func play_music(track_path: String, fade_duration := 0.6) -> bool:
	var normalized_path := track_path.strip_edges()
	if normalized_path.is_empty():
		stop_music(fade_duration)
		return true
	# All built-in screen roles share one soundtrack. Custom tracks remain
	# available through the reusable API, including isolated test fixtures.
	if normalized_path in [LEVEL_SELECT_TRACK, GAMEPLAY_TRACK, VICTORY_TRACK]:
		normalized_path = MAIN_MENU_TRACK
	# Check the resolved path before loading or fading anything.
	if normalized_path == current_track_path and _player.stream != null:
		if music_enabled and not _player.playing:
			_start_loaded_track(fade_duration)
		return true

	var next_stream: AudioStream
	if ResourceLoader.exists(normalized_path, "AudioStream"):
		next_stream = load(normalized_path) as AudioStream
	else:
		if not _reported_missing_tracks.has(normalized_path):
			_reported_missing_tracks[normalized_path] = true
			print("AudioManager: using built-in fallback until installed: %s" % normalized_path)
		next_stream = _create_fallback_stream()

	if next_stream == null:
		push_warning("Background music could not be loaded: %s" % normalized_path)
		return false
	_configure_loop(next_stream)

	_transition_serial += 1
	var serial := _transition_serial
	_kill_fade()
	if _player.playing and music_enabled and fade_duration > 0.0:
		_fade_tween = create_tween()
		_fade_tween.tween_property(_player, "volume_db", SILENCE_DB, fade_duration)
		_fade_tween.tween_callback(_finish_track_change.bind(serial, next_stream, normalized_path, fade_duration))
	else:
		_finish_track_change(serial, next_stream, normalized_path, fade_duration)
	return true


func stop_music(fade_duration := 0.6) -> void:
	_transition_serial += 1
	var serial := _transition_serial
	_kill_fade()
	if _player.playing and music_enabled and fade_duration > 0.0:
		_fade_tween = create_tween()
		_fade_tween.tween_property(_player, "volume_db", SILENCE_DB, fade_duration)
		_fade_tween.tween_callback(_finish_stop.bind(serial))
	else:
		_finish_stop(serial)


func _finish_track_change(serial: int, stream: AudioStream, track_path: String, fade_duration: float) -> void:
	if serial != _transition_serial:
		return
	_player.stop()
	_player.stream = stream
	current_track_path = track_path
	_fallback_role = _get_track_role(track_path) if stream is AudioStreamGenerator else ""
	_fallback_playback = null
	_fallback_time = 0.0
	if music_enabled:
		_start_loaded_track(fade_duration)


func _finish_stop(serial: int) -> void:
	if serial != _transition_serial:
		return
	_player.stop()
	_player.stream = null
	_music_paused = false
	_player.stream_paused = false
	current_track_path = ""
	_fallback_playback = null
	_fallback_role = ""
	_fallback_time = 0.0


func set_music_enabled(enabled: bool, save_setting := true) -> void:
	music_enabled = enabled
	_apply_bus_mute()
	_transition_serial += 1
	_kill_fade()
	if music_enabled:
		if _player.stream != null and not _player.playing:
			_start_loaded_track(0.35)
	else:
		# Keep the requested stream/path, but stop its playback so a disabled
		# soundtrack never consumes resources or leaks across scene changes.
		_player.stop()
		_player.volume_db = SILENCE_DB
	if save_setting:
		_save_music_setting()


func set_music_paused(paused: bool) -> void:
	# Story videos suspend this existing player without losing the stream or
	# playback position. This never changes the saved Music ON/OFF setting.
	_music_paused = paused
	if _player == null:
		return
	_player.stream_paused = paused
	if not paused and music_enabled and _player.stream != null and not _player.playing:
		_start_loaded_track(0.35)


func is_music_enabled() -> bool:
	return music_enabled


func is_music_playing() -> bool:
	return _player != null and _player.playing and music_enabled and not _music_paused


func get_current_track_path() -> String:
	return current_track_path


func play_correct_answer() -> bool:
	return play_sfx(CORRECT_ANSWER_SFX, "correct")


func play_incorrect_answer() -> bool:
	return play_sfx(INCORRECT_ANSWER_SFX, "incorrect")


func play_sfx(stream_path: String, fallback_role := "") -> bool:
	if not sfx_enabled or _sfx_players.is_empty():
		return false
	var stream: AudioStream
	if ResourceLoader.exists(stream_path, "AudioStream"):
		stream = load(stream_path) as AudioStream
	elif not fallback_role.is_empty():
		stream = _get_fallback_sfx(fallback_role)
	if stream == null:
		push_warning("Sound effect could not be loaded: %s" % stream_path)
		return false
	var player := _get_available_sfx_player()
	player.stop()
	player.stream = stream
	player.volume_db = sfx_volume_db
	player.play()
	last_sfx_role = fallback_role if not fallback_role.is_empty() else stream_path.get_file().get_basename()
	return true


func set_sfx_enabled(enabled: bool, save_setting := true) -> void:
	sfx_enabled = enabled
	var bus_index := AudioServer.get_bus_index("SFX")
	if bus_index >= 0:
		AudioServer.set_bus_mute(bus_index, not sfx_enabled)
	if not sfx_enabled:
		for sfx_player: AudioStreamPlayer in _sfx_players:
			sfx_player.stop()
	if save_setting:
		_save_sfx_setting()


func is_sfx_enabled() -> bool:
	return sfx_enabled


func get_last_sfx_role() -> String:
	return last_sfx_role


func is_using_fallback_music() -> bool:
	return _player != null and _player.stream is AudioStreamGenerator


func _start_loaded_track(fade_duration: float) -> void:
	if _player.stream == null or not music_enabled or _music_paused:
		return
	_kill_fade()
	_player.volume_db = SILENCE_DB if fade_duration > 0.0 else music_volume_db
	_player.play()
	if _player.stream is AudioStreamGenerator:
		_fallback_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	if fade_duration > 0.0:
		_fade_tween = create_tween()
		_fade_tween.tween_property(_player, "volume_db", music_volume_db, fade_duration)


func _kill_fade() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


func _configure_loop(stream: AudioStream) -> void:
	if _has_property(stream, &"loop"):
		stream.set("loop", true)
	elif _has_property(stream, &"loop_mode"):
		stream.set("loop_mode", AudioStreamWAV.LOOP_FORWARD)


func _create_fallback_stream() -> AudioStreamGenerator:
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = FALLBACK_MIX_RATE
	generator.buffer_length = 0.5
	return generator


func _get_available_sfx_player() -> AudioStreamPlayer:
	for sfx_player: AudioStreamPlayer in _sfx_players:
		if not sfx_player.playing:
			return sfx_player
	return _sfx_players[0]


func _get_fallback_sfx(role: String) -> AudioStreamWAV:
	if _fallback_sfx_cache.has(role):
		return _fallback_sfx_cache[role] as AudioStreamWAV
	var stream := _create_fallback_sfx(role)
	_fallback_sfx_cache[role] = stream
	return stream


func _create_fallback_sfx(role: String) -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.58 if role == "correct" else (0.07 if role == "menu_press" else 0.46)
	var frame_count := int(sample_rate * duration)
	var pcm := PackedByteArray()
	pcm.resize(frame_count * 2)
	for frame: int in range(frame_count):
		var time := float(frame) / float(sample_rate)
		var progress := time / duration
		var frequency := 330.0
		if role == "menu_press":
			frequency = lerpf(760.0, 540.0, progress)
		elif role == "correct":
			var notes := [523.25, 659.25, 783.99]
			frequency = float(notes[mini(int(time / 0.17), notes.size() - 1)])
		else:
			frequency = 293.66 if time < duration * 0.48 else 220.0
		var attack := minf(time / 0.018, 1.0)
		var release := pow(maxf(0.0, 1.0 - progress), 1.6)
		var envelope := attack * release
		var sample := sin(TAU * frequency * time) * 0.46
		sample += sin(TAU * frequency * 2.0 * time) * (0.12 if role == "correct" else 0.07)
		if role == "incorrect":
			sample += sin(TAU * 74.0 * time) * 0.06
		var encoded := clampi(int(sample * envelope * 32767.0), -32768, 32767)
		pcm.encode_s16(frame * 2, encoded)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = pcm
	return stream


func _get_track_role(track_path: String) -> String:
	var filename := track_path.get_file().get_basename()
	return filename if FALLBACK_MELODIES.has(filename) else "main_menu"


func _process(_delta: float) -> void:
	if _fallback_playback == null or not music_enabled or _music_paused or not _player.playing:
		return
	var available_frames := mini(_fallback_playback.get_frames_available(), 2048)
	for _frame: int in range(available_frames):
		var sample := _sample_fallback_music(_fallback_time, _fallback_role)
		_fallback_playback.push_frame(Vector2(sample, sample))
		_fallback_time += 1.0 / FALLBACK_MIX_RATE


func _sample_fallback_music(time: float, role: String) -> float:
	var melody: Array = FALLBACK_MELODIES.get(role, FALLBACK_MELODIES["main_menu"])
	var bass_notes: Array = FALLBACK_BASS.get(role, FALLBACK_BASS["main_menu"])
	var tempo := float(FALLBACK_TEMPO.get(role, FALLBACK_TEMPO["main_menu"]))
	var eighth_position := time * tempo / 30.0
	var melody_index := int(eighth_position) % melody.size()
	var note_phase := fmod(eighth_position, 1.0)
	var melody_frequency := _midi_to_frequency(int(melody[melody_index]))
	var melody_envelope := 0.18 + 0.82 * exp(-note_phase * 4.6)
	var melody_sample := sin(TAU * melody_frequency * time) * 0.035 * melody_envelope
	# A quiet second harmonic gives the fallback a soft bell/woodwind quality.
	melody_sample += sin(TAU * melody_frequency * 2.0 * time) * 0.009 * melody_envelope

	var bass_position := time * tempo / 120.0
	var bass_index := int(bass_position) % bass_notes.size()
	var bass_frequency := _midi_to_frequency(int(bass_notes[bass_index]))
	var bass_sample := sin(TAU * bass_frequency * time) * 0.022
	var warm_pad := sin(TAU * bass_frequency * 1.5 * time) * 0.008
	return clampf((melody_sample + bass_sample + warm_pad) * FALLBACK_GAIN, -0.28, 0.28)


func _midi_to_frequency(note: int) -> float:
	return 440.0 * pow(2.0, (float(note) - 69.0) / 12.0)


func _has_property(object: Object, property_name: StringName) -> bool:
	for property: Dictionary in object.get_property_list():
		if property.get("name", &"") == property_name:
			return true
	return false


func _ensure_audio_buses() -> void:
	for bus_name: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		AudioServer.add_bus()
		var bus_index := AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(bus_index, bus_name)


func _apply_bus_mute() -> void:
	var bus_index := AudioServer.get_bus_index("Music")
	if bus_index >= 0:
		AudioServer.set_bus_mute(bus_index, not music_enabled)
	bus_index = AudioServer.get_bus_index("SFX")
	if bus_index >= 0:
		AudioServer.set_bus_mute(bus_index, not sfx_enabled)


func _load_audio_settings() -> void:
	var config := ConfigFile.new()
	if config.load(settings_path) != OK:
		music_enabled = true
		sfx_enabled = true
		return
	music_enabled = bool(config.get_value("audio", "music_enabled", true))
	sfx_enabled = bool(config.get_value("audio", "sfx_enabled", true))


func _save_music_setting() -> bool:
	var config := ConfigFile.new()
	config.load(settings_path)
	config.set_value("audio", "music_enabled", music_enabled)
	var error := config.save(settings_path)
	if error != OK:
		push_warning("Unable to save HistoryRoll music setting: %s" % error_string(error))
		return false
	return true


func _save_sfx_setting() -> bool:
	var config := ConfigFile.new()
	config.load(settings_path)
	config.set_value("audio", "sfx_enabled", sfx_enabled)
	var error := config.save(settings_path)
	if error != OK:
		push_warning("Unable to save HistoryRoll SFX setting: %s" % error_string(error))
		return false
	return true


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_register_button_click):
		get_tree().node_added.disconnect(_register_button_click)
	_kill_fade()
	if _player != null:
		_player.stop()
		_player.stream = null
	for sfx_player: AudioStreamPlayer in _sfx_players:
		sfx_player.stop()
		sfx_player.stream = null
	_sfx_players.clear()
	_fallback_sfx_cache.clear()
	_fallback_playback = null
