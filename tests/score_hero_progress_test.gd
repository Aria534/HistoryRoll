extends SceneTree

const MainMenuScene = preload("res://main_menu_tscn.tscn")
const ProgressScript = preload("res://progress_manager.gd")
const TEST_SAVE := "user://historyroll_score_hero_restart_test.json"
const LEGACY_SAVE := "user://historyroll_score_hero_restart_legacy.json"
const INVALID_SAVE := "user://historyroll_score_hero_restart_invalid.json"

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.has("--write-fixture"):
		await _write_fixture()
	elif arguments.has("--read-fixture"):
		await _read_fixture()
	else:
		_cleanup()
		for mode: String in ["--write-fixture", "--read-fixture"]:
			var output: Array = []
			var command := PackedStringArray([
				"--headless", "--path", ProjectSettings.globalize_path("res://"),
				"--audio-driver", "Dummy", "--script",
				"res://tests/score_hero_progress_test.gd", "--", mode
			])
			var exit_code := OS.execute(OS.get_executable_path(), command, output, true)
			var transcript := "\n".join(output)
			print(transcript)
			_check(exit_code == 0, "%s completes in a separate Godot process" % mode)
			var summary := RegEx.new()
			summary.compile("Score/Hero child tests: (\\d+) passed, (\\d+) failed")
			var match := summary.search(transcript)
			_check(match != null, "%s returns an executed assertion summary" % mode)
			if match != null:
				passed += int(match.get_string(1))
				failed += int(match.get_string(2))
		_cleanup()
		var audio := root.get_node_or_null("AudioManager")
		if audio != null:
			audio.stop_music(0.0)
		print("Score and Hero Progress tests: %d passed, %d failed." % [passed, failed])
		quit(0 if failed == 0 else 1)
		return
	var audio := root.get_node_or_null("AudioManager")
	if audio != null:
		audio.stop_music(0.0)
	print("Score/Hero child tests: %d passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func _write_fixture() -> void:
	var progress = ProgressScript.new()
	progress.save_path = TEST_SAVE
	var menu = MainMenuScene.instantiate()
	menu.progress_manager = progress
	root.add_child(menu)
	await process_frame
	_check(menu.score_label.text == "Score: 0" and menu.heroes_label.text == "0 / 6 Heroes", "new player has no score or completion stars")
	for level_id: int in range(1, 4):
		_check(progress.record_board_completion(level_id, level_id * 10, {}), "real progress API records completed Level %d" % level_id)
		_check(menu.heroes_label.text == "%d / 6 Heroes" % level_id and _filled(menu) == level_id, "Level %d immediately updates its text and segment count" % level_id)
	_check(menu.score_label.text == "Score: 60", "three distinct saved best scores total sixty points")
	_check(progress.record_board_completion(2, 0, {}), "a completed level can be replayed")
	_check(menu.heroes_label.text == "3 / 6 Heroes" and _filled(menu) == 3 and progress.completed_levels.size() == 3, "replay awards no duplicate completion star")
	_check(menu.score_label.text == "Score: 60" and progress.best_scores["2"] == 20, "lower replay cannot add or erase a saved best score")
	_check(progress.is_level_unlocked(4) and not progress.is_level_completed(4), "unlocked next level is not counted as completed")
	_check(FileAccess.file_exists(TEST_SAVE), "completed progress is saved to the isolated local fixture")
	menu.queue_free()
	await process_frame
	progress.free()


func _read_fixture() -> void:
	_check(FileAccess.file_exists(TEST_SAVE), "reader sees the save written before the first process closed")
	var progress = ProgressScript.new()
	progress.save_path = TEST_SAVE
	progress.load_progress()
	var menu = MainMenuScene.instantiate()
	menu.progress_manager = progress
	root.add_child(menu)
	await process_frame
	_check(menu.score_label.text == "Score: 60", "a new Godot process restores the saved best-score total")
	_check(menu.heroes_label.text == "3 / 6 Heroes" and _filled(menu) == 3, "a new Godot process restores three completed heroes")
	_check(progress.is_level_unlocked(4) and not progress.is_level_completed(4), "restart preserves level unlocks separately from completion stars")
	_check(progress.record_board_completion(4, 0, {}), "legitimate zero-score completion remains accepted")
	_check(menu.heroes_label.text == "4 / 6 Heroes" and _filled(menu) == 4 and menu.score_label.text == "Score: 60", "zero-score completion adds exactly one star without inventing points")
	menu.queue_free()
	await process_frame
	progress.free()
	var file := FileAccess.open(LEGACY_SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"version": 3, "highest_unlocked_level": 4,
		"best_scores": {"1": 10, "2": 20, "3": 30},
		"unlocked_characters": ["historyroll_explorer", "lapulapu", "andres_bonifacio", "jose_rizal"]
	}))
	file.close()
	var legacy_hash := FileAccess.get_sha256(LEGACY_SAVE)
	var legacy = ProgressScript.new()
	legacy.save_path = LEGACY_SAVE
	legacy.load_progress()
	var legacy_menu = MainMenuScene.instantiate()
	legacy_menu.progress_manager = legacy
	root.add_child(legacy_menu)
	await process_frame
	_check(legacy_menu.heroes_label.text == "0 / 6 Heroes" and _filled(legacy_menu) == 0, "missing completion records never infer stars from unlocked heroes or levels")
	_check(legacy_menu.score_label.text == "Score: 60" and FileAccess.get_sha256(LEGACY_SAVE) == legacy_hash, "existing version-three scores and save contents remain intact")
	legacy_menu.queue_free()
	await process_frame
	legacy.free()
	var invalid_file := FileAccess.open(INVALID_SAVE, FileAccess.WRITE)
	invalid_file.store_string("{invalid save")
	invalid_file.close()
	var invalid = ProgressScript.new()
	invalid.save_path = INVALID_SAVE
	invalid.load_progress()
	var invalid_menu = MainMenuScene.instantiate()
	invalid_menu.progress_manager = invalid
	root.add_child(invalid_menu)
	await process_frame
	_check(invalid_menu.score_label.text == "Score: 0" and invalid_menu.heroes_label.text == "0 / 6 Heroes" and _filled(invalid_menu) == 0, "existing corrupted-save recovery displays safe zero defaults")
	invalid_menu.queue_free()
	await process_frame
	invalid.free()


func _filled(menu: Node) -> int:
	var count := 0
	for segment: Panel in menu.hero_segments.get_children():
		if segment.self_modulate == Color("FFD737"):
			count += 1
	return count


func _cleanup() -> void:
	for path: String in [TEST_SAVE, LEGACY_SAVE, INVALID_SAVE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
		print("PASS: ", description)
	else:
		failed += 1
		push_error("FAIL: " + description)
