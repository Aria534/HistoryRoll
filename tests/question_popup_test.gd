extends SceneTree

const GameplayScene = preload("res://gameplay_placeholder.tscn")
const GameplayScript = preload("res://gameplay_placeholder.gd")

var passed := 0
var failed := 0


class MockProgress:
	extends Node
	var selected_level := 1

	func record_board_completion(_level: int, _score: int, _stats: Dictionary) -> bool:
		return true

	func finish_level_results(_level: int) -> bool:
		return true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var progress := MockProgress.new()
	var game = GameplayScene.instantiate()
	game.progress_manager = progress
	game.shuffle_questions = false
	game.enable_test_dice_controls = true
	game.dice_animation_steps = 4
	game.dice_animation_interval = 0.15
	game.movement_step_duration = 0.01
	get_root().add_child(game)
	await process_frame
	await process_frame

	_check(game.question_popup_layer.visible, "question popup opens at the start of a turn")
	_check(game.question_popup_layer.get_node("ModalDim").visible, "popup dims the board behind it")
	_check(game.quiz_panel.scale.x >= 0.88 and game.quiz_panel.scale.x <= 1.08, "popup uses the entrance scale animation")
	_check(game.state == GameplayScript.GameplayState.QUESTION, "popup waits for one answer")

	var correct_index := int(game.current_question.get("correct_index", 0))
	game.answer_buttons[correct_index].pressed.emit()
	_check(game.question_popup_layer.visible, "popup briefly remains open to present answer feedback")
	_check(not game.roll_button.disabled, "answer enables the bottom Roll Dice button")
	_check(game.reaction_popup.visible and game.reaction_title.text == "HOORAY!", "correct answer displays the hero score reaction")
	await create_timer(1.3).timeout
	_check(not game.question_popup_layer.visible, "question popup closes after answer feedback")

	var controlled_roll: Array[int] = [1]
	game.set_controlled_dice_results(controlled_roll)
	game.roll_button.pressed.emit()
	await create_timer(0.24).timeout
	_check(not game.question_popup_layer.visible, "popup closes before the dice animation")
	_check(game.state == GameplayScript.GameplayState.DICE_ROLLING, "board interaction continues after the popup closes")

	for frame_index: int in range(240):
		if game.state == GameplayScript.GameplayState.QUESTION and game.player_position == 2:
			break
		await process_frame
	_check(game.player_position == 2, "hero movement still matches the rolled result")
	_check(game.question_popup_layer.visible, "next turn opens a new question popup")

	if game.question_popup_tween != null and game.question_popup_tween.is_valid():
		game.question_popup_tween.kill()
	game.progress_manager = null
	game.queue_free()
	await process_frame
	progress.free()
	await _test_back_during_questions()
	var audio := root.get_node_or_null("AudioManager")
	if audio != null:
		audio.stop_music(0.0)
	await process_frame
	print("Question popup tests: %d passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_back_during_questions() -> void:
	var original_size := root.size
	var original_touch_emulation := Input.emulate_mouse_from_touch
	root.size = Vector2i(442, 663)
	Input.emulate_mouse_from_touch = true
	for level: int in range(1, 7):
		for touch: bool in [false, true]:
			var progress := MockProgress.new()
			progress.selected_level = level
			var game = GameplayScene.instantiate()
			game.progress_manager = progress
			game.shuffle_questions = false
			root.add_child(game)
			current_scene = game
			await create_timer(0.35).timeout
			var context := "Level %d %s" % [level, "touch" if touch else "mouse"]
			_check(game.question_popup_layer.visible and not game.back_button.disabled, context + " shows Back beside an unanswered question")
			await _pointer_click(game.roll_button.get_global_rect().get_center(), touch)
			_check(game.state == GameplayScript.GameplayState.QUESTION and game.player_position == 1 and game.score == 0 and game.correct_answers == 0 and game.incorrect_answers == 0, context + " outside tap cannot roll or submit an answer")
			if level == 1 and not touch:
				RenderingServer.force_draw(false)
				var capture := root.get_texture().get_image()
				_check(capture != null and capture.save_png("user://gameplay_back_question_442x663.png") == OK, "actual gameplay question and Back screenshot saved")
			await _pointer_click(game.back_button.get_global_rect().get_center(), touch)
			for frame in 3:
				await process_frame
			_check(current_scene != null and current_scene.scene_file_path == "res://level_selection.tscn", context + " Back opens real Level Selection before answering")
			if current_scene != null:
				var screen := current_scene
				current_scene = null
				screen.queue_free()
			await process_frame
			progress.free()
	root.size = original_size
	Input.emulate_mouse_from_touch = original_touch_emulation


func _pointer_click(logical_point: Vector2, touch: bool) -> void:
	var point := root.get_final_transform() * logical_point
	for down: bool in [true, false]:
		if touch:
			var event := InputEventScreenTouch.new()
			event.position = point
			event.index = 0
			event.pressed = down
			Input.parse_input_event(event)
		else:
			var event := InputEventMouseButton.new()
			event.position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			Input.parse_input_event(event)
		await process_frame


func _check(value: bool, description: String) -> void:
	if value:
		passed += 1
		print("PASS: ", description)
	else:
		failed += 1
		push_error("FAIL: %s" % description)
