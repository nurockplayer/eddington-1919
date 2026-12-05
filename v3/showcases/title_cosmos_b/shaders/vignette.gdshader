shader_type canvas_item;

void fragment() {
	vec2 p = UV;
	float edge = smoothstep(0.36, 0.74, length((p - 0.5) * vec2(0.85, 1.0)));
	float left = (1.0 - smoothstep(0.13, 0.49, p.x)) * 0.73;
	float base = 0.34 * smoothstep(0.79, 1.0, p.y);
	COLOR = vec4(0.014, 0.022, 0.042, clamp(left + 0.25 * edge + base, 0.0, 0.92));
}
