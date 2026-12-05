@tool
extends TextureRect

# Decorative loading artwork only; playable level boards use their own rules.
# Keep the existing road coordinates; scenery and die scale with this artwork.
const ART_SIZE := Vector2(1536.0, 1024.0)
const ROAD_TOP := 235.0
const NUMBER_FONT := preload("res://assets/splash_ui/hero_board/clean_reference/tile_font.tres")
const LADDER_TEXTURE := preload("res://assets/splash_ui/hero_board/natural_ladder.png")
const LADDER_REGION := Rect2(48, 74, 628, 2031)
# Reuse the Castle node for the upright building grounded on the garden lawn.
# Enlarge from the centered ground line so the facade stays upright on the lawn.
const CASTLE_RECT := Rect2(224, -143.333333, 1088, 362.666667)
const DICE_RECT := Rect2(1350, 895, 145, 145)
# Draw the full book stack after the board; the existing Dice child stays in front.
const BOOKS_TEXTURE := preload("res://assets/splash_ui/hero_board/foreground_refinement/books.png")
const BOOKS_RECT := Rect2(1335, 725, 330, 330)
# Both ends rest within numbered road faces, away from the centered lettering.
const LADDER_PLACEMENTS := [
	{"bottom": Vector2(510, 850), "top": Vector2(570, 620), "width": 90.0},
	{"bottom": Vector2(925, 850), "top": Vector2(995, 620), "width": 90.0},
]
# Usable stone-top outlines in START-to-gate order. Keep lettering clear
# of the snake and START sign; both right bends have visible divider seams.
var TILE_POLYGONS: Array[PackedVector2Array] = [
	PackedVector2Array([Vector2(255,850), Vector2(407,850), Vector2(398,935), Vector2(253,935)]),
	PackedVector2Array([Vector2(421,850), Vector2(603,850), Vector2(596,938), Vector2(407,938)]),
	PackedVector2Array([Vector2(620,850), Vector2(793,850), Vector2(791,940), Vector2(607,940)]),
	PackedVector2Array([Vector2(811,850), Vector2(979,850), Vector2(982,940), Vector2(804,940)]),
	PackedVector2Array([Vector2(998,850), Vector2(1173,850), Vector2(1178,939), Vector2(995,939)]),
	PackedVector2Array([Vector2(1188,850), Vector2(1247,836), Vector2(1272,824), Vector2(1406,824), Vector2(1385,866), Vector2(1344,905), Vector2(1266,936), Vector2(1191,940)]),
	PackedVector2Array([Vector2(1154,699), Vector2(1235,700), Vector2(1318,725), Vector2(1368,764), Vector2(1402,810), Vector2(1270,810), Vector2(1230,785), Vector2(1162,785)]),
	PackedVector2Array([Vector2(960,701), Vector2(1135,701), Vector2(1145,783), Vector2(958,783)]),
	PackedVector2Array([Vector2(769,702), Vector2(942,702), Vector2(941,783), Vector2(768,783)]),
	PackedVector2Array([Vector2(574,702), Vector2(749,702), Vector2(746,783), Vector2(573,783)]),
	PackedVector2Array([Vector2(365,702), Vector2(550,702), Vector2(549,783), Vector2(360,783)]),
	PackedVector2Array([Vector2(234,703), Vector2(345,703), Vector2(328,773), Vector2(213,773), Vector2(177,750), Vector2(176,720)]),
	PackedVector2Array([Vector2(110,565), Vector2(180,549), Vector2(258,549), Vector2(264,623), Vector2(218,635), Vector2(186,615), Vector2(142,615), Vector2(111,639), Vector2(94,613), Vector2(100,585)]),
	PackedVector2Array([Vector2(284,546), Vector2(472,546), Vector2(466,628), Vector2(283,628)]),
	PackedVector2Array([Vector2(493,546), Vector2(682,546), Vector2(680,628), Vector2(490,628)]),
	PackedVector2Array([Vector2(701,549), Vector2(902,549), Vector2(900,630), Vector2(704,630)]),
	PackedVector2Array([Vector2(923,546), Vector2(1115,546), Vector2(1124,628), Vector2(921,628)]),
	PackedVector2Array([Vector2(1135,545), Vector2(1215,536), Vector2(1250,518), Vector2(1366,518), Vector2(1351,565), Vector2(1310,604), Vector2(1217,628), Vector2(1145,628)]),
	PackedVector2Array([Vector2(1107,401), Vector2(1190,401), Vector2(1272,425), Vector2(1332,457), Vector2(1361,502), Vector2(1245,502), Vector2(1201,481), Vector2(1110,481)]),
	PackedVector2Array([Vector2(919,401), Vector2(1090,401), Vector2(1092,481), Vector2(917,481)]),
	PackedVector2Array([Vector2(790,402), Vector2(896,402), Vector2(896,480), Vector2(795,480)]),
	PackedVector2Array([Vector2(539,402), Vector2(696,402), Vector2(695,481), Vector2(532,481)]),
	PackedVector2Array([Vector2(350,402), Vector2(514,402), Vector2(505,481), Vector2(337,480)]),
	PackedVector2Array([Vector2(188,397), Vector2(325,399), Vector2(318,474), Vector2(221,476), Vector2(177,453), Vector2(161,430)]),
	PackedVector2Array([Vector2(259,247), Vector2(409,244), Vector2(396,326), Vector2(255,324), Vector2(226,304), Vector2(231,272)]),
	PackedVector2Array([Vector2(425,246), Vector2(595,246), Vector2(588,326), Vector2(411,326)]),
	PackedVector2Array([Vector2(618,246), Vector2(774,247), Vector2(773,326), Vector2(610,326)]),
	PackedVector2Array([Vector2(811,246), Vector2(947,246), Vector2(942,326), Vector2(815,326)]),
	PackedVector2Array([Vector2(968,247), Vector2(1105,247), Vector2(1118,326), Vector2(963,326)]),
	PackedVector2Array([Vector2(1124,252), Vector2(1247,255), Vector2(1294,273), Vector2(1294,299), Vector2(1248,321), Vector2(1134,326)]),
]
var TILE_CENTERS: Array[Vector2] = []
var _number_font: FontVariation
var _ink_cache: Dictionary = {}
var _ladder_texture: AtlasTexture


func _ready() -> void:
	_prepare_number_font()
	if not resized.is_connected(_update_decoration_layout):
		resized.connect(_update_decoration_layout)
	# Editor instances can finish their initial anchor pass after _ready.
	_update_decoration_layout.call_deferred()


func _update_decoration_layout() -> void:
	if not is_node_ready() or size.x <= 0.0 or size.y <= 0.0:
		return
	var factor := minf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	var origin := (size - ART_SIZE * factor) * 0.5
	var castle := get_node_or_null("Castle") as TextureRect
	var dice := get_node_or_null("Dice") as TextureRect
	if castle != null:
		castle.position = origin + CASTLE_RECT.position * factor
		var castle_height := CASTLE_RECT.size.x / castle.texture.get_size().aspect()
		castle.size = Vector2(CASTLE_RECT.size.x, castle_height) * factor
	if dice != null:
		dice.position = origin + DICE_RECT.position * factor
		dice.size = DICE_RECT.size * factor
	queue_redraw()


func _prepare_number_font() -> void:
	if TILE_CENTERS.is_empty():
		for polygon: PackedVector2Array in TILE_POLYGONS:
			TILE_CENTERS.append(_polygon_center(polygon))
	if _number_font != null:
		return
	# Keep raster settings local to the decorative loading board.
	_number_font = NUMBER_FONT.duplicate() as FontVariation
	var font_face := _number_font.base_font.duplicate() as FontFile
	font_face.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font_face.oversampling = 2.0
	_number_font.base_font = font_face


func _polygon_center(polygon: PackedVector2Array) -> Vector2:
	var twice_area := 0.0
	var weighted_sum := Vector2.ZERO
	for index: int in polygon.size():
		var a := polygon[index]
		var b := polygon[(index + 1) % polygon.size()]
		var cross := a.cross(b)
		twice_area += cross
		weighted_sum += (a + b) * cross
	var centroid := weighted_sum / (3.0 * twice_area)
	# A concave bend can put its area centroid beside/outside the usable face.
	# Use the deepest interior center, preferring the centroid on broad flat faces.
	var best := centroid
	var best_score := _center_score(best, polygon, centroid)
	var search := Rect2(polygon[0], Vector2.ZERO)
	for point: Vector2 in polygon:
		search = search.expand(point)
	for step: float in [16.0, 4.0, 1.0]:
		var y := search.position.y
		while y <= search.end.y:
			var x := search.position.x
			while x <= search.end.x:
				var point := Vector2(x, y)
				var score := _center_score(point, polygon, centroid)
				if score > best_score:
					best = point
					best_score = score
				x += step
			y += step
		search = Rect2(best - Vector2.ONE * step, Vector2.ONE * step * 2.0)
	return best


func _center_score(point: Vector2, polygon: PackedVector2Array, centroid: Vector2) -> float:
	if not Geometry2D.is_point_in_polygon(point, polygon):
		return -INF
	var distance := INF
	for index: int in polygon.size():
		var a := polygon[index]
		var edge := polygon[(index + 1) % polygon.size()] - a
		var amount := clampf((point - a).dot(edge) / edge.length_squared(), 0.0, 1.0)
		distance = minf(distance, point.distance_to(a + edge * amount))
	return distance - point.distance_to(centroid) * 0.01

func get_number_layout(index: int) -> Dictionary:
	_prepare_number_font()
	if index < 0 or index >= TILE_CENTERS.size() or size.x <= 0.0 or size.y <= 0.0:
		return {}
	var factor := minf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	var origin := (size - ART_SIZE * factor) * 0.5
	var center := origin + TILE_CENTERS[index] * factor
	var font_size := maxi(12, roundi(72.0 * factor))
	var text := str(index + 1)
	var ink := _measure_ink(text, font_size)
	# Center visible ink, including italic overhang, rather than advance/line height.
	var baseline := (center - ink.get_center()).round()
	while font_size > 8 and not _fits_face(index, Rect2(baseline + ink.position, ink.size), origin, factor):
		font_size -= 1
		ink = _measure_ink(text, font_size)
		baseline = (center - ink.get_center()).round()
	return {"text": text, "center": center, "baseline": baseline,
		"bounds": Rect2(baseline + ink.position, ink.size), "font_size": font_size}


func _fits_face(index: int, bounds: Rect2, origin: Vector2, factor: float) -> bool:
	for corner: Vector2 in [bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y)]:
		if not Geometry2D.is_point_in_polygon((corner - origin) / factor, TILE_POLYGONS[index]):
			return false
	return true

func _measure_ink(text: String, font_size: int) -> Rect2:
	var key := "%s:%d" % [text, font_size]
	if _ink_cache.has(key):
		return _ink_cache[key]
	var line := TextLine.new()
	line.add_string(text, _number_font, font_size)
	var server := TextServerManager.get_primary_interface()
	var bounds := Rect2()
	var has_ink := false
	var advance := 0.0
	for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
		var raster_size := Vector2i(glyph.font_size, 0)
		var offset := server.font_get_glyph_offset(glyph.font_rid, raster_size, glyph.index)
		var glyph_size := server.font_get_glyph_size(glyph.font_rid, raster_size, glyph.index)
		for repeat_index: int in int(glyph.repeat):
			if glyph_size.x > 0.0 and glyph_size.y > 0.0:
				var box := Rect2(Vector2(advance, 0.0) + glyph.offset + offset, glyph_size)
				bounds = bounds.merge(box) if has_ink else box
				has_ink = true
			advance += float(glyph.advance)
	_ink_cache[key] = bounds
	return bounds


func _draw() -> void:
	if texture == null or size.x <= 0.0 or size.y <= 0.0:
		return
	_prepare_number_font()
	var factor := minf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	var origin := (size - ART_SIZE * factor) * 0.5
	_draw_ladder(origin, factor)
	_draw_start_sign(origin, factor)
	for index: int in TILE_CENTERS.size():
		var layout := get_number_layout(index)
		draw_string(_number_font, layout.baseline, layout.text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, layout.font_size, Color("#261006"))

	var books_size := Vector2(BOOKS_RECT.size.x, BOOKS_RECT.size.x / BOOKS_TEXTURE.get_size().aspect())
	draw_texture_rect(BOOKS_TEXTURE, Rect2(origin + BOOKS_RECT.position * factor, books_size * factor), false)


func _draw_start_sign(origin: Vector2, factor: float) -> void:
	var word := "START"
	var font_size := 52
	var width := _number_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_set_transform(origin + Vector2(124, 884) * factor, deg_to_rad(-12.0), Vector2.ONE * factor)
	var baseline := Vector2(-width * 0.5, (_number_font.get_ascent(font_size) - _number_font.get_descent(font_size)) * 0.5)
	draw_string_outline(_number_font, baseline, word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2, Color("FFF0C8"))
	draw_string(_number_font, baseline, word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("44210D"))
	draw_set_transform(Vector2.ZERO)


func _draw_ladder(origin: Vector2, factor: float) -> void:
	if _ladder_texture == null:
		_ladder_texture = AtlasTexture.new()
		_ladder_texture.atlas = LADDER_TEXTURE
		_ladder_texture.region = LADDER_REGION
		_ladder_texture.filter_clip = true
	for placement: Dictionary in LADDER_PLACEMENTS:
		var bottom: Vector2 = placement.bottom
		var top: Vector2 = placement.top
		var width: float = placement.width
		var direction := top - bottom
		var angle := direction.angle() + PI * 0.5
		var across := Vector2.RIGHT.rotated(angle)
		# Small floor-contact shadows under each rail end anchor the wood to the tiles.
		for end: Vector2 in [bottom, top]:
			var spread := width * (0.38 if end == bottom else 0.32)
			for side: float in [-1.0, 1.0]:
				var foot := end + across * spread * side
				draw_set_transform(origin + foot * factor, 0.0, Vector2(width * 0.13, 3.5) * factor)
				draw_circle(Vector2.ZERO, 1.0, Color(0.22, 0.10, 0.03, 0.25))
		var center := origin + (bottom + top) * 0.5 * factor
		draw_set_transform(center, angle, Vector2.ONE * factor)
		var sprite_rect := Rect2(Vector2(-width * 0.5, -direction.length() * 0.5),
			Vector2(width, direction.length()))
		draw_texture_rect(_ladder_texture, sprite_rect, false)
	# Restore the board's coordinates before the number labels are drawn.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
