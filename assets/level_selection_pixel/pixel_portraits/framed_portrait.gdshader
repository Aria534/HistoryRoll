shader_type canvas_item;
render_mode unshaded;

uniform bool framed = false;
uniform float portrait_aspect = 1.0;
uniform float alpha_cutoff : hint_range(0.0, 1.0) = 0.6;
varying vec4 sprite_tint;

void vertex() {
    sprite_tint = COLOR;
}

void fragment() {
    if (framed) {
        // Draw a gold octagonal socket around the existing transparent portrait.
        vec2 corner = abs(UV * 2.0 - 1.0);
        float edge = max(max(corner.x, corner.y), (corner.x + corner.y) * 0.70710678);
        if (edge > 1.0) {
            discard;
        }
        vec3 color = mix(vec3(0.42, 0.20, 0.045), vec3(0.22, 0.07, 0.015), UV.y);
        if (edge > 0.965) {
            color = vec3(0.23, 0.085, 0.015);
        } else if (edge > 0.915) {
            color = mix(vec3(1.0, 0.97, 0.68), vec3(0.92, 0.52, 0.055), UV.y);
        } else if (edge > 0.825) {
            color = mix(vec3(1.0, 0.82, 0.16), vec3(0.98, 0.57, 0.025), UV.y);
        } else if (edge > 0.79) {
            color = vec3(0.32, 0.12, 0.015);
        } else {
            // Compensate for the socket aspect so the face keeps its proportions.
            vec2 portrait_uv = (UV - 0.5) * vec2(portrait_aspect, 1.0) / 0.86 + 0.5;
            if (all(greaterThanEqual(portrait_uv, vec2(0.0))) && all(lessThanEqual(portrait_uv, vec2(1.0)))) {
                vec4 portrait_pixel = texture(TEXTURE, portrait_uv);
                if (portrait_pixel.a >= alpha_cutoff) {
                    color = portrait_pixel.rgb;
                }
            }
        }
        COLOR = vec4(color, 1.0) * sprite_tint;
    } else {
        // Preserve the existing unframed cutout behavior for legacy row artwork.
        vec4 pixel = texture(TEXTURE, UV);
        if (pixel.a < alpha_cutoff) {
            discard;
        }
        COLOR = vec4(pixel.rgb, 1.0) * sprite_tint;
    }
}
