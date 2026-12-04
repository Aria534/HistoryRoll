@tool
extends TextureRect
## Native lettering for the existing loading header; no gameplay behavior.

const FONT: FontFile = preload("res://assets/fonts/vintage_headings/IMFeENsc28P.ttf")
const BODY_FONT: FontFile = preload("res://assets/fonts/antique/UncialAntiqua-Regular.ttf")
const REFERENCE_FONT: FontFile = preload("res://assets/fonts/BreeSerif-Regular.ttf")
const ART_SIZE := Vector2(1448, 1086)
@export_enum("Loading", "Certificate", "Clean Loading Reference") var design: int = 0


func _ready() -> void:
	resized.connect(queue_redraw)
	queue_redraw()


func get_lettering_layout() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if texture == null or size.x <= 0.0 or size.y <= 0.0:
		return result
	var art_size := Vector2(1536, 896) if design == 2 else (Vector2(1536, 1024) if design == 1 else ART_SIZE)
	var factor := minf(size.x / art_size.x, size.y / art_size.y)
	var origin := (size - art_size * factor) * 0.5
	var definitions: Array[Dictionary] = [
		{"text": "HISTORYROLL", "rect": Rect2(175, 665, 1100, 185), "color": Color("74230C")},
		{"text": "Snake & Ladder", "rect": Rect2(450, 855, 570, 115), "color": Color("42200B")}
	]
	if design == 2:
		definitions = [
			{"text": "HistoryRoll", "rect": Rect2(140, 535, 1256, 245), "color": Color("351B08")},
			{"text": "Snake & Ladder", "rect": Rect2(408, 720, 720, 100), "color": Color("321508")}
		]
	if design == 1:
		definitions = [{"text": "HistoryRoll", "rect": Rect2(570, 150, 400, 72), "color": Color("FFE0A0")}]
	for definition: Dictionary in definitions:
		var font: Font = BODY_FONT if definition.text == "Snake & Ladder" else FONT
		if design == 2:
			font = REFERENCE_FONT
		var box: Rect2 = definition.rect
		box = Rect2(origin + box.position * factor, box.size * factor)
		var font_size := maxi(8, roundi(box.size.y * 0.9))
		while font_size > 8:
			if font.get_string_size(definition.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= box.size.x and font.get_height(font_size) <= box.size.y:
				break
			font_size -= 1
		var width := font.get_string_size(definition.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var baseline := box.get_center() + Vector2(-width * 0.5, (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
		result.append({"text": definition.text, "box": box, "baseline": baseline, "font_size": font_size, "color": definition.color, "scale": factor, "font": font})
	return result


func _draw() -> void:
	for line: Dictionary in get_lettering_layout():
		if (line.text == "HISTORYROLL" and design != 2) or design == 1:
			draw_string_outline(line.font, line.baseline, line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.font_size, maxi(1, roundi(7.0 * line.scale)), Color("49220B"))
			draw_string_outline(line.font, line.baseline, line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.font_size, maxi(1, roundi(4.0 * line.scale)), Color("FFE29B"))
		draw_string(line.font, line.baseline, line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.font_size, line.color)
