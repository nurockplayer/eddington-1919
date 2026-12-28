shader_type canvas_item;
render_mode unshaded;

uniform float opacity = 0.0;

void fragment() {
	vec2 frame = round(1.0 / SCREEN_PIXEL_SIZE);
	vec2 pixel = floor(FRAGCOORD.xy) - floor(frame * 0.5);
	vec2 field = pixel / (0.35 * frame.y);
	float r = length(field);
	float offset = round(22.0 * frame.y / 1080.0);
	if (r >= 0.97 || abs(abs(pixel.y) - offset) >= 0.5) {
		discard;
	}
	// Match the ocular's dark wire against the field's radial falloff.
	COLOR = vec4(vec3(0.305 - 0.105 * r * r), opacity);
}
