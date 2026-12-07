extends SceneTree

const FONT: FontFile = preload("res://assets/fonts/antique/UncialAntiqua-Regular.ttf")
const TITLE_FONT: FontFile = preload("res://assets/fonts/vintage_headings/IMFeENsc28P.ttf")
const NAME_ENTRY_FONT: FontFile = preload("res://assets/fonts/CherryBombOne-Regular.ttf")
const FontLogo = preload("res://antique_logo.gd")
const SCENES := [
	"main_menu_tscn", "level_selection", "level_row", "settings", "hero_cards",
	"gameplay_placeholder", "story_mode", "hero_story_video_player",
	"player_name_entry", "certificate", "character_unlock", "splash_screen",
]
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_check(TITLE_FONT.get_font_name().contains("FELL"), "screen headings use the licensed vintage font")
	_check(FONT.get_font_name().contains("Uncial"), "the offline font is Uncial Antiqua")
	for character: String in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789ñÑáéíóúÁÉÍÓÚ.,;:!?&'\"()/-+%":
		_check(FONT.has_char(character.unicode_at(0)), "font covers required game character: " + character)
	_check(FileAccess.file_exists("res://assets/fonts/antique/OFL.txt"), "the bundled font keeps its license")
	_check(ProjectSettings.get_setting("gui/theme/custom") == "res://assets/fonts/antique/theme.tres", "project default typography uses the shared theme")
	var plain_label := Label.new()
	plain_label.text = "Inherited game text"
	if Engine.is_editor_hint():
		# The Editor owns the host root theme; project scenes explicitly assign
		# the game theme while runtime controls inherit it from ProjectSettings.
		plain_label.theme = load("res://assets/fonts/antique/theme.tres")
	root.add_child(plain_label)
	_check(_is_antique(plain_label.get_theme_font("font")), "new labels inherit the global font without an override")
	plain_label.queue_free()
	for scene_name: String in SCENES:
		var scene := load("res://" + scene_name + ".tscn").instantiate() as Node
		if scene_name == "player_name_entry":
			# Its restored local theme must be resolved from the live owner.
			root.add_child(scene)
			for frame in 4:
				await process_frame
		_audit_fonts(scene, scene_name)
		scene.free()
	_test_logo(0, Vector2(1448, 1086), 2)
	_test_logo(1, Vector2(1536, 1024), 1)
	_test_logo(2, Vector2(1536, 1024), 2)
	_test_resized_level_rows()
	if Engine.is_editor_hint():
		await _capture_editor()
	print("Antique typography tests: %d passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)

func _is_antique(font: Font, expected: Font = FONT) -> bool:
	if font is FontVariation:
		return _is_antique((font as FontVariation).base_font, expected)
	return font != null and font.resource_path == expected.resource_path

func _audit_fonts(node: Node, context: String) -> void:
	var has_text := false
	if node is Label or node is Button or node is LineEdit or node is RichTextLabel:
		has_text = not str(node.get("text")).is_empty() or node is LineEdit
	if has_text and node is Control:
		var keys: Array = ["normal_font", "bold_font", "italics_font", "bold_italics_font", "mono_font"] if node is RichTextLabel else ["font"]
		for key: String in keys:
			# Off-tree Editor Controls do not resolve inherited theme owners.
			# Check their explicit overrides here; the in-tree Editor captures
			# below also exercise actual inherited defaults.
			if Engine.is_editor_hint() and not node.is_inside_tree() and not (node as Control).has_theme_font_override(key):
				continue
			var is_heading := str(node.name) in ["WelcomeHeading", "HeroNameLabel", "LevelLabel", "ReactionTitle", "GreatJobLabel", "LevelCompletionTitle"]
			if node.has_method("_fit_heading"):
				is_heading = node.get("heading_font") == null
			var expected: Font = TITLE_FONT if is_heading else FONT
			# Name Entry uses reference serif headings/body and rounded action buttons.
			if context.begins_with("player_name_entry") or context.begins_with("editor/player_name_entry"):
				expected = load("res://assets/fonts/Nunito-Variable.ttf") if node is Button else load("res://assets/fonts/BreeSerif-Regular.ttf")
			# Certificate wording is live reference serif/italic text on blank art.
			if (context.begins_with("certificate") or context.begins_with("editor/certificate")) and context.contains("CertificateCanvas"):
				expected = load("res://assets/fonts/BreeSerif-Regular.ttf") if str(node.name) in ["CertificateTitle", "AchievementTitle", "GameTitle"] else load("res://assets/fonts/Lora-Italic.ttf")
			if context.begins_with("hero_story_video_player") and str(node.name) in ["PauseResumeButton", "SkipButton"]:
				expected = load("res://assets/fonts/BreeSerif-Regular.ttf")
			if context.begins_with("hero_cards") and str(node.name) == "StatusLabel":
				expected = load("res://assets/fonts/BreeSerif-Regular.ttf")
			if (context.begins_with("settings") or context.begins_with("editor/settings")) and not context.contains("HowToPlayOverlay"):
				expected = load("res://assets/fonts/BreeSerif-Regular.ttf") if node.name == "Title" else load("res://assets/fonts/Nunito-Variable.ttf")
			if context.contains("HowToPlayOverlay") or context.contains("HelpOverlay"):
				if str(node.name) in ["Heading", "Number", "Description", "HelpHintButton"]:
					expected = load("res://assets/fonts/BreeSerif-Regular.ttf")
				elif node.name == "CloseHelpButton":
					expected = load("res://assets/fonts/Nunito-Variable.ttf")
			if context.begins_with("main_menu_tscn"):
				expected = NAME_ENTRY_FONT
			if context.begins_with("gameplay_placeholder") and str(node.name) in ["QuestionLabel", "AnswerButton0", "AnswerButton1", "AnswerButton2", "AnswerButton3", "PositionLabel", "ScoreLabel", "PowerStatusLabel", "RollTitle"]:
				expected = load("res://assets/fonts/BreeSerif-Regular.ttf")
			if (context.begins_with("level_selection") or context.begins_with("editor/level_selection")) and str(node.name) in ["TitleLabel", "PlayLabel", "Name", "Symbol"]:
				expected = load("res://assets/fonts/BreeSerif-Regular.ttf")
			if context.begins_with("level_row") and node.name == "Name":
				expected = load("res://assets/fonts/BreeSerif-Regular.ttf")
			if context.begins_with("splash_screen"):
				expected = load("res://assets/fonts/Nunito-Variable.ttf") if node.name == "Tagline" else FontLogo.REFERENCE_FONT
			_check(_is_antique((node as Control).get_theme_font(key), expected), context + "/" + str(node.name) + " retains its heading/body font role")
	for child: Node in node.get_children():
		_audit_fonts(child, context + "/" + str(node.name))

func _test_logo(design: int, dimensions: Vector2, expected_lines: int) -> void:
	var logo := FontLogo.new()
	logo.design = design
	logo.texture = load("res://assets/splash_ui/hero_board/clean_reference/hero_header.png" if design == 2 else ("res://assets/fonts/antique/hero_header_blank.png" if design == 0 else "res://assets/fonts/antique/certificate_blank.png"))
	for factor: float in [1.0, 0.5, 0.3]:
		logo.size = dimensions * factor
		var lines := logo.get_lettering_layout()
		_check(lines.size() == expected_lines, "logo design %d retains native lettering at %.1f scale" % [design, factor])
		for line: Dictionary in lines:
			var line_font: Font = line.font
			var width := line_font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.font_size).x
			_check(width <= line.box.size.x and line_font.get_height(line.font_size) <= line.box.size.y, "logo line fits " + line.text)
			_check(Rect2(Vector2.ZERO, logo.size).encloses(line.box), "logo text area stays inside artwork")
			_check(_is_antique(line_font, FontLogo.REFERENCE_FONT if design == 2 else (FONT if line.text == "Snake & Ladder" else TITLE_FONT)), "logo keeps title and subtitle font roles distinct")
	logo.free()

func _test_resized_level_rows() -> void:
	var scene := load("res://level_selection.tscn").instantiate() as Control
	var source: LevelSelectionRow = scene.get_node("UIRoot/LevelButtonsArea/Level2Button")
	var row := source.duplicate() as LevelSelectionRow
	root.add_child(row)
	for dimensions: Vector2 in [Vector2(880, 180), Vector2(760, 160), Vector2(700, 148)]:
		row.size = dimensions
		row._fit_name()
		_check(row.name_label.get_minimum_size().y <= row.name_label.size.y + 0.5, "manually resized row fits its complete name")
		_check(row.name_label.text.replace("\n", " ") == row.level_title, "font fitting preserves the complete hero name")
		row.set_locked(true)
		_check(row.disabled and row.is_lock_visible(), "typography preserves locked behavior")
		row.set_locked(false)
		_check(not row.disabled and not row.is_lock_visible(), "unlocking removes the lock without duplicate lettering")
	row.free()
	scene.free()

func _capture_editor() -> void:
	await create_timer(5.0).timeout
	for scene_name: String in ["level_selection", "settings", "player_name_entry", "certificate"]:
		for dimensions: Vector2i in [Vector2i(1024, 1536), Vector2i(720, 1280)]:
			var viewport := SubViewport.new()
			viewport.size = dimensions
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(viewport)
			var scene := load("res://" + scene_name + ".tscn").instantiate() as Control
			viewport.add_child(scene)
			# These controllers intentionally do not execute gameplay in Editor.
			# Fit their existing design canvas as their runtime layout does.
			if scene_name == "level_selection":
				var ui := scene.get_node("UIRoot") as Control
				var factor := minf(float(dimensions.x) / 1086.0, float(dimensions.y) / 1448.0)
				ui.scale = Vector2.ONE * factor
				ui.size = Vector2(dimensions) / factor
				scene.get_node("Background").size = Vector2(dimensions)
			elif scene_name == "settings":
				# Its tool controller now previews the production responsive layout.
				scene.scale = Vector2.ONE
			for frame in 10:
				await process_frame
			_audit_fonts(scene, "editor/" + scene_name)
			if scene_name == "level_selection":
				for level: int in range(1, 7):
					var row: LevelSelectionRow = scene.get_node("UIRoot/LevelButtonsArea/Level%dButton" % level)
					_check(row.name_label.visible and row.name_label.get_minimum_size().y <= row.name_label.size.y + 0.5, "Editor row shows fitted editable text")
			RenderingServer.force_draw(false)
			var capture := viewport.get_texture().get_image()
			_check(capture != null and capture.save_png("user://antique_editor_%s_%dx%d.png" % [scene_name, dimensions.x, dimensions.y]) == OK, "actual Editor typography render saved")
			viewport.queue_free()
			await process_frame

func _check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + message)
