shader_type canvas_item;
render_mode unshaded;

uniform float label_width = 900.0;
uniform float curve_height : hint_range(0.0, 40.0) = 28.0;

void vertex() {
    // The zero-slice banner StyleBoxTexture uses the Label's outer edges.
    // Glyphs sit inside the content margins; curve only those interior vertices.
    if (VERTEX.x > 0.1 && VERTEX.x < label_width - 0.1) {
        float across = (VERTEX.x - label_width * 0.5) / max(label_width * 0.5, 1.0);
        VERTEX.y += curve_height * (across * across - 0.2);
    }
}
