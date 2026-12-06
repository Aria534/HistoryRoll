shader_type canvas_item;
render_mode unshaded;

uniform float label_width = 792.0;
uniform float vertical_offset = 0.0;
uniform float curve_height : hint_range(0.0, 40.0) = 18.0;

void vertex() {
	// A gentle upward arch: middle letters rise, both ends sit lower.
	// Local label coordinates keep the curve consistent at every UI scale.
	float across = (VERTEX.x - label_width * 0.5) / max(label_width * 0.5, 1.0);
	VERTEX.y += vertical_offset + curve_height * (across * across - 0.5);
}
