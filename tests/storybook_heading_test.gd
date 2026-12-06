extends SceneTree

const Heading = preload("res://storybook_heading.gd")
const FONT: FontFile = preload("res://assets/fonts/storybook/heading.fnt")
const ACTIVE_FONT: FontFile = preload("res://assets/fonts/vintage_headings/IMFeENsc28P.ttf")
const TARGETS := {
	"level_selection.tscn": ["UIRoot/TitleBanner/TitleLabel", "UIRoot/HelpOverlay/Panel/Margin/Content/Heading"],
	"settings.tscn": ["Title", "HowToPlayOverlay/HelpAspect/Canvas/Heading"],
	"hero_cards.tscn": ["SafeArea/WoodFrame/FrameMargin/Content/TitleLabel"],
	"character_unlock.tscn": ["MarginContainer/Panel/Content/TitleLabel"],
	"story_mode.tscn": ["StoryUI/TopMargin/TopRow/TitleStack/SceneTitleLabel", "EndingPanel/Margin/Content/EndingTitle"],
	"hero_story_video_player.tscn": ["EndingPanel/EndingMargin/EndingContent/HeroTitleLabel"],
	"player_name_entry.tscn": ["Presentation/Form/WelcomeHeading"],
	"certificate.tscn": ["CertificateCanvas/CertificateTitle", "CertificateCanvas/AchievementTitle", "CertificateCanvas/GameTitle"],
	"gameplay_placeholder.tscn": ["ResultsPanel/ResultsMargin/ResultsContent/GreatJobLabel", "ResultsPanel/ResultsMargin/ResultsContent/LevelCompletionTitle"],
}
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	for character: String in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789&!?-:.'()/+ ":
		_check(FONT.has_char(character.unicode_at(0)), "font supports " + character)
	var regions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/fonts/storybook/glyph_regions.json"))
	var atlas := FONT.get_texture_image(0, Vector2i(FONT.fixed_size, 0), 0)
	_check(atlas != null and atlas.detect_alpha() != Image.ALPHA_NONE, "glyph atlas preserves real transparency")
	var bounds := Rect2(Vector2.ZERO, atlas.get_size())
	var rectangles: Array[Rect2] = []
	for key: String in regions:
		var r: Array = regions[key]
		var rectangle := Rect2(r[0], r[1], r[2], r[3])
		_check(bounds.encloses(rectangle), "glyph region stays within atlas: " + key)
		var separated := true
		for other: Rect2 in rectangles:
			separated = separated and not rectangle.intersects(other)
		_check(separated, "glyph never bleeds into its neighbors: " + key)
		rectangles.append(rectangle)
	for filename: String in TARGETS:
		var scene := load("res://" + filename).instantiate() as Node
		for path: String in TARGETS[filename]:
			var label := scene.get_node_or_null(path) as Label
			_check(label != null, filename + " keeps existing heading " + path)
			if label != null:
				var rounded_entry := filename == "player_name_entry.tscn"
				var reference_selection := filename == "level_selection.tscn" and path == "UIRoot/TitleBanner/TitleLabel"
				var reference_settings := filename == "settings.tscn" and path == "Title"
				var reference_certificate := filename == "certificate.tscn"
				var reference_help := path.contains("HowToPlayOverlay") or path.contains("HelpOverlay")
				var expected_font: Font = load("res://assets/fonts/BreeSerif-Regular.ttf") if rounded_entry or reference_selection or reference_settings or reference_certificate or reference_help else ACTIVE_FONT
				_check(label.get_theme_font("font") == expected_font, filename + " assigns its screen heading font")
				_check(label.get_theme_constant("outline_size") == (6 if rounded_entry else (5 if reference_settings else 0)), filename + " uses the outline appropriate to its heading font")
		scene.free()
	var label := Heading.new()
	label.maximum_font_size = 100
	label.size = Vector2(320, 72)
	root.add_child(label)
	for title: String in ["SETTINGS", "CHOOSE YOUR LEVEL", "FILIPINO HERO", "HOW TO PLAY", "CHARACTER UNLOCKED!", "LEVEL 2 UNLOCKED!", "CERTIFICATE OF ACHIEVEMENT"]:
		label.text = title
		for frame in 4:
			await process_frame
		var measured := ACTIVE_FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size"))
		_check(measured.x <= label.size.x and measured.y <= label.size.y, "dynamic title fits: " + title)
		_check(label.get_theme_font("font") == ACTIVE_FONT, "dynamic title retains style: " + title)
	label.size = Vector2(180, 48)
	label.text = "CHOOSE YOUR LEVEL"
	for frame in 4:
		await process_frame
	var measured := ACTIVE_FONT.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size"))
	_check(measured.x <= 180 and measured.y <= 48, "resized title refits inside the smaller plaque")
	var body_font: Font = load("res://assets/fonts/antique/UncialAntiqua-Regular.ttf")
	label.heading_font = body_font
	label.text = "PLAY"
	for frame in 4:
		await process_frame
	_check(label.get_theme_font("font") == body_font, "shared fitting keeps PLAY on its explicitly assigned button font")
	var play_size := body_font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size"))
	_check(play_size.x <= label.size.x and play_size.y <= label.size.y, "button font override still fits its bounds")
	label.heading_font = null
	for frame in 4:
		await process_frame
	_check(label.get_theme_font("font") == ACTIVE_FONT, "clearing the override restores the vintage heading font")
	label.queue_free()
	await process_frame
	print("Storybook heading tests: %d passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)

func _check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + message)
