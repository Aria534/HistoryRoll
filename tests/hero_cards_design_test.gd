@tool
extends SceneTree

const HeroCardsScene = preload("res://hero_cards.tscn")

var passed := 0
var failed := 0


class MockProgress:
	extends Node
	signal progress_changed
	var selected_hero := "historyroll_explorer"
	var selected_story_level := 0
	var unlocked_characters: Array[String] = []
	var watched_stories: Array[int] = []

	func is_story_watched(level_id: int) -> bool:
		return watched_stories.has(level_id)

	func is_character_unlocked(character_id: String) -> bool:
		return unlocked_characters.has(character_id)

	func select_hero(character_id: String) -> bool:
		if not is_character_unlocked(character_id):
			return false
		selected_hero = character_id
		progress_changed.emit()
		return true

	func select_story_level(level_id: int) -> bool:
		selected_story_level = level_id
		return level_id >= 1 and level_id <= 6


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if Engine.is_editor_hint():
		await create_timer(4.0).timeout
	await _capture(Vector2i(1024, 1536), "hero_cards_1024x1536.png")
	await _capture(Vector2i(442, 663), "hero_cards_442x663.png")
	await _capture(Vector2i(1188, 1324), "hero_cards_1188x1324.png")
	await _capture(Vector2i(720, 1280), "hero_cards_720x1280.png")
	await _capture(Vector2i(1080, 1920), "hero_cards_1080x1920.png")
	await _capture(Vector2i(1080, 2400), "hero_cards_1080x2400.png")
	if not Engine.is_editor_hint():
		await _test_actual_window_readability()
	var audio: Node = get_root().get_node_or_null("AudioManager") if not Engine.is_editor_hint() else null
	if audio != null:
		audio.stop_music(0.0)
	await process_frame
	await process_frame
	print("Hero Cards design tests: %d passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func _capture(viewport_size: Vector2i, filename: String) -> void:
	if Engine.is_editor_hint():
		filename = "editor_" + filename
	var viewport := SubViewport.new()
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)

	var progress := MockProgress.new()
	var cards = HeroCardsScene.instantiate()
	cards.progress_manager = null if Engine.is_editor_hint() else progress
	viewport.add_child(cards)
	await process_frame
	await process_frame
	await process_frame
	await process_frame
	if Engine.is_editor_hint():
		RenderingServer.force_draw(false)
	else:
		await RenderingServer.frame_post_draw
	print("Hero viewport %s initial scroll: %d, viewport height: %.1f, first cards: %s" % [viewport_size, cards.scroll_container.scroll_vertical, cards.scroll_container.size.y, [cards.hero_list.get_child(0).size.y, cards.hero_list.get_child(1).size.y, cards.hero_list.get_child(2).size.y]])
	_check(cards.scroll_container.scroll_vertical == 0, "%s fresh Hero Cards starts at the first hero" % viewport_size)
	_check_card_layout(cards, viewport_size)

	_check(cards.title_label.text == "FILIPINO HERO", "title omits Collection at %s" % viewport_size)
	_check(cards.hero_list.get_child_count() == 6, "all six hero cards render at %s" % viewport_size)
	_check(cards.back_button.custom_minimum_size.y >= 64.0, "Back button remains touch friendly at %s" % viewport_size)
	for child: Node in cards.hero_list.get_children():
		_check(child is Button, "hero entry remains an interactive Button")
		if child is Button:
			var button := child as Button
			_check(not button.disabled, "%s keeps WATCH STORY available independently of gameplay unlocks" % button.name)
			_check(not button.text.contains("GAMEPLAY TOKEN"), "%s removes the gameplay-token status text" % button.name)
			_check(button.get_meta("character_id", "") != "", "%s preserves its hero ID" % button.name)
			_check(_has_loaded_portrait(button), "%s displays its full-body chibi portrait" % button.name)

	var image: Image = viewport.get_texture().get_image()
	var save_error := image.save_png(ProjectSettings.globalize_path("user://%s" % filename)) if image != null and not image.is_empty() else ERR_CANT_CREATE
	_check(save_error == OK, "%s rendered capture is saved" % filename)
	if not Engine.is_editor_hint():
		await _test_routes(cards, progress, viewport)
	cards.scroll_container.ensure_control_visible(cards.hero_list.get_child(5))
	await process_frame
	await process_frame
	var last: Control = cards.hero_list.get_child(5)
	_check(cards.scroll_container.get_global_rect().intersects(last.get_global_rect()), "%s can scroll to the sixth hero" % viewport_size)
	if Engine.is_editor_hint():
		RenderingServer.force_draw(false)
	else:
		await RenderingServer.frame_post_draw
	image = viewport.get_texture().get_image()
	_check(image != null and image.save_png("user://" + filename.trim_suffix(".png") + "_last_heroes.png") == OK, "%s lower hero cards capture is saved" % viewport_size)

	cards.progress_manager = null
	cards.queue_free()
	viewport.queue_free()
	await process_frame
	progress.free()


func _test_actual_window_readability() -> void:
	var original_size := root.size
	var progress := MockProgress.new()
	var cards = HeroCardsScene.instantiate()
	cards.progress_manager = progress
	root.add_child(cards)
	current_scene = cards
	# Resize the same running scene. Its logical viewport remains 1024 wide
	# under the production canvas_items stretch settings.
	for window_size: Vector2i in [Vector2i(442,663), Vector2i(720,1280), Vector2i(1024,1536)]:
		root.size = window_size
		for frame in 12:
			await process_frame
		var display_scale := root.get_stretch_transform().get_scale().y
		_check_selected_header(cards, "%s actual game" % window_size)
		_check(cards.hero_list.get_child_count() == 6, "%s actual game resize retains six heroes" % window_size)
		for card: Button in cards.hero_list.get_children():
			var details: VBoxContainer = card.get_child(0).get_child(0).get_child(1)
			var cream := _parchment_rect(card.get_global_rect(), 1.0)
			for fact: Label in details.get_children().slice(2):
				_check(cream.encloses(fact.get_global_rect()), "%s actual game biography clears the painted gold rim" % window_size)
				var rendered_size := float(fact.get_theme_font_size("font_size")) * fact.get_global_transform().get_scale().y * display_scale
				_check(fact.get_theme_font_size("font_size") == 20, "%s actual game uses the original biography font size plus two" % window_size)
				if window_size == Vector2i(442,663):
					_check(rendered_size >= 8.5 and rendered_size <= 9.0, "compact actual game preserves the requested original layout scale")
				_check(fact.get_line_count() <= fact.get_visible_line_count(), "%s actual game keeps the full biography unclipped" % window_size)
		RenderingServer.force_draw(false)
		var capture := root.get_texture().get_image()
		_check(capture != null and capture.save_png("user://hero_cards_actual_%dx%d.png" % [window_size.x,window_size.y]) == OK, "%s actual game window screenshot saved" % window_size)
	current_scene = null
	cards.queue_free()
	await process_frame
	progress.free()
	root.size = original_size


func _labels(node: Node) -> Array[Label]:
	var result: Array[Label] = []
	if node is Label:
		result.append(node as Label)
	for child: Node in node.get_children():
		result.append_array(_labels(child))
	return result


func _check_card_layout(cards, viewport_size: Vector2i) -> void:
	_check(cards.get_node("Background").texture.resource_path.ends_with("gallery_reference/background.png"), "%s uses the indoor gallery scenery" % viewport_size)
	_check(not cards.title_label.visible, "%s uses the selected-hero header without a duplicate title" % viewport_size)
	_check(cards.status_label.get_theme_stylebox("normal") is StyleBoxTexture, "%s selected-hero strip uses cream and gold artwork" % viewport_size)
	_check(cards.status_label.get_global_rect().encloses(cards.back_button.get_global_rect()), "%s circular Back stays inside the header" % viewport_size)
	_check(cards.back_button.get_theme_stylebox("normal") is StyleBoxTexture, "%s displays the reference Back artwork" % viewport_size)
	_check_selected_header(cards, str(viewport_size))
	for child: Node in cards.hero_list.get_children():
		var button := child as Button
		var rect := button.get_global_rect()
		for label: Label in _labels(button):
			_check(_parchment_rect(rect, cards.get_viewport_rect().size.x / 1024.0).encloses(label.get_global_rect()), "%s %s lettering stays within the card" % [viewport_size, button.name])
		var details: Control = button.get_child(0).get_child(0).get_child(1)
		var badge: Label = button.get_child(0).get_child(0).get_child(2).get_child(0)
		_check_story_spacing(badge, "%s %s" % [viewport_size, button.name])
		var factor: float = cards.get_viewport_rect().size.x / 1024.0
		_check(badge.get_global_rect().position.x - details.get_global_rect().end.x >= 19.9 * factor, "%s %s Watch Story has a clear gap from the biography" % [viewport_size, button.name])
		_check(rect.end.x - badge.get_global_rect().end.x >= 27.9 * factor, "%s %s Watch Story clears the card rim" % [viewport_size, button.name])
		var biography_labels := _labels(button)
		_check(button.text.contains("Death:") and button.text.contains("Key contribution"), "%s retains historical dates and death information" % button.name)
		for fact: Label in biography_labels:
			_check(fact.get_theme_font("font").resource_path == "res://assets/fonts/BreeSerif-Regular.ttf", "%s uses the reference serif consistently" % button.name)
			_check(fact.get_line_count() <= fact.get_visible_line_count(), "%s text is not clipped" % button.name)
			if fact.get_parent() == button.get_child(0).get_child(0).get_child(1) and fact.get_index() >= 2:
				_check(fact.get_theme_font_size("font_size") == 20, "%s biography is the original 18 plus 2 font-size steps at %s" % [button.name, viewport_size])
		var portrait: TextureRect = button.get_child(0).get_child(0).get_child(0).get_child(0)
		var atlas := portrait.texture as AtlasTexture
		_check(atlas != null and atlas.atlas.resource_path.ends_with("_chibi.png"), "%s %s retains its full-body hero artwork" % [viewport_size, button.name])
		if atlas != null:
			_check(_portrait_is_complete(atlas, int(button.get_meta("source_level"))), "%s %s retains all nontransparent portrait pixels" % [viewport_size, button.name])
		var portrait_height := minf(portrait.size.y, portrait.size.x * portrait.texture.get_height() / portrait.texture.get_width())
		_check(portrait_height >= portrait.size.y * 0.65, "%s %s portrait fills its socket without clipping" % [viewport_size, button.name])
		_check(portrait.modulate.is_equal_approx(Color.WHITE), "%s %s story portrait keeps its original colors" % [viewport_size, button.name])
	var first: Control = cards.hero_list.get_child(0)
	_check(cards.scroll_container.get_global_rect().intersects(first.get_global_rect()), "%s readable first biography is visible in the scroll area" % viewport_size)


func _check_selected_header(cards, context: String) -> void:
	var header: Label = cards.status_label
	var back: Button = cards.back_button
	var style := header.get_theme_stylebox("normal")
	var content := Rect2(style.get_offset(), header.size - style.get_minimum_size())
	var lettering := header.get_theme_font("font").get_string_size(header.text, HORIZONTAL_ALIGNMENT_LEFT, -1, header.get_theme_font_size("font_size"))
	_check(is_equal_approx(style.get_content_margin(SIDE_LEFT), style.get_content_margin(SIDE_RIGHT)) and is_equal_approx(content.get_center().x, header.size.x * 0.5), context + " selected-hero text is centered on the entire strip")
	_check(header.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and header.vertical_alignment == VERTICAL_ALIGNMENT_CENTER, context + " selected-hero lettering stays centered")
	_check(lettering.x <= content.size.x and lettering.y <= content.size.y, context + " complete selected-hero name fits with vertical padding")
	_check(back.get_rect().end.x + 12.0 <= content.position.x, context + " Back has a clear gap before the caption area")
	_check(Rect2(Vector2(10, 10), header.size - Vector2(20, 20)).encloses(back.get_rect()), context + " Back clears the rounded gold rim")
	_check(absf(back.get_rect().get_center().y - content.get_center().y) <= 0.5, context + " Back and caption share the same vertical center")


func _check_story_spacing(badge: Label, context: String) -> void:
	var style := badge.get_theme_stylebox("normal")
	var available := badge.size - style.get_minimum_size()
	var measured := badge.get_theme_font("font").get_multiline_string_size(badge.text, HORIZONTAL_ALIGNMENT_LEFT, -1, badge.get_theme_font_size("font_size"))
	_check(measured.x + 4.0 <= available.x and measured.y <= available.y, context + " story caption fits its padded green button")
	var arrow: TextureRect = badge.get_child(0)
	_check(style.get_content_margin(SIDE_LEFT) - arrow.get_rect().end.x >= 11.9, context + " arrow has clear space before the caption")
	_check(style.get_content_margin(SIDE_TOP) >= 16.0 and style.get_content_margin(SIDE_BOTTOM) >= 16.0, context + " story caption has top and bottom padding")


func _parchment_rect(rect: Rect2, factor: float) -> Rect2:
	# CARD_ART's cream starts below the rounded gold rim, about 10% down.
	# Check breathing room inside the painted area, not only the outer Button.
	var inset := Vector2(16.0 * factor, rect.size.y * 0.10 + 8.0 * factor)
	return Rect2(rect.position + inset, rect.size - inset * 2.0)


func _portrait_is_complete(atlas: AtlasTexture, level_id: int) -> bool:
	var row := floori(float(level_id - 1) / 2.0)
	var cell := Rect2i(((level_id - 1) % 2) * 512, row * 512, 512, 512)
	var image := atlas.atlas.get_image()
	if not Rect2(cell).encloses(atlas.region):
		return false
	# Verify actual visible pixels rather than the atlas's faint empty padding.
	for y: int in range(cell.position.y, cell.end.y):
		for x: int in range(cell.position.x, cell.end.x):
			if image.get_pixel(x, y).a > 16.0 / 255.0 and not atlas.region.has_point(Vector2(x, y)):
				return false
	return atlas.region.size.x < 300.0


func _test_routes(cards, progress: MockProgress, viewport: SubViewport) -> void:
	var requested: Array[String] = []
	cards.scene_change_handler = func(path: String) -> void: requested.append(path)
	var first := cards.hero_list.get_child(0) as Button
	var story_label: Label = first.get_child(0).get_child(0).get_child(2).get_child(0)
	var point := story_label.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	viewport.push_input(motion, true)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = point
	press.pressed = true
	viewport.push_input(press, true)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = point
	viewport.push_input(release, true)
	_check(requested == ["res://hero_story_video_player.tscn"] and progress.selected_story_level == 1, "pointer input on Watch Story reaches the existing player route")
	_check(progress.selected_hero == "historyroll_explorer", "watching a locked hero never selects its gameplay token")
	for index: int in range(6):
		requested.clear()
		(cards.hero_list.get_child(index) as Button).pressed.emit()
		_check(requested == ["res://hero_story_video_player.tscn"] and progress.selected_story_level == index + 1, "Hero Card %d retains its correct story route" % (index + 1))
	requested.clear()
	var first_id := str(first.get_meta("character_id"))
	progress.unlocked_characters.append(first_id)
	progress.watched_stories.append(1)
	first.pressed.emit()
	await process_frame
	await process_frame
	await process_frame
	_check(progress.selected_hero == first_id, "an unlocked hero can still be selected")
	_check(requested == ["res://hero_story_video_player.tscn"] and progress.selected_story_level == 1, "unlocked hero still opens its own story")
	_check(cards.status_label.text == "Selected Hero: Lapulapu", "selected-hero strip refreshes after selection")
	var watched_badge: Label = cards.hero_list.get_child(0).get_child(0).get_child(0).get_child(2).get_child(0)
	_check(watched_badge.text == "STORY\nWATCHED", "returning players retain the watched-story indicator")
	_check_story_spacing(watched_badge, "watched story state")
	for index: int in range(6):
		var hero_id := str(cards.hero_list.get_child(index).get_meta("character_id"))
		if not progress.unlocked_characters.has(hero_id):
			progress.unlocked_characters.append(hero_id)
		_check(progress.select_hero(hero_id), "returning player can select unlocked hero %d" % (index + 1))
		for frame in 4:
			await process_frame
		var font_size: int = cards.status_label.get_theme_font_size("font_size")
		var text_width: float = cards.TITLE_FONT.get_string_size(cards.status_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var header_style: StyleBox = cards.status_label.get_theme_stylebox("normal")
		_check(text_width <= cards.status_label.size.x - header_style.get_minimum_size().x, "selected hero %d full name fits the header" % (index + 1))
		_check_selected_header(cards, "selected hero %d" % (index + 1))
		_check(Rect2(Vector2.ZERO, Vector2(viewport.size)).encloses(cards.status_label.get_global_rect()), "selected hero %d header stays inside the viewport" % (index + 1))
	requested.clear()
	cards.back_button.pressed.emit()
	_check(requested == ["res://main_menu_tscn.tscn"], "Back retains the Main Menu route")


func _has_loaded_portrait(node: Node) -> bool:
	if node is TextureRect and (node as TextureRect).texture != null:
		return true
	for child: Node in node.get_children():
		if _has_loaded_portrait(child):
			return true
	return false


func _check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
		print("PASS: %s" % message)
	else:
		failed += 1
		push_error("FAIL: %s" % message)
