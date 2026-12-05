shader_type canvas_item;
render_mode unshaded;

uniform float rain_strength;

float specks(vec2 uv, vec2 scale, float speed) {
	vec2 p = vec2(uv.x + uv.y * 0.24, uv.y) * scale + vec2(TIME * 1.3, -TIME * speed);
	vec2 tile = floor(p);
	float seed = fract(sin(dot(tile, vec2(115.3, 278.4))) * 43758.5453);
	vec2 f = fract(p);
	float thread = 1.0 - smoothstep(0.012, 0.105, abs(f.x - 0.5));
	return thread * sin(f.y * PI) * smoothstep(0.79, 0.99, seed);
}

void fragment() {
	float drops = specks(SCREEN_UV, vec2(156, 24), 24.0) * 0.23;
	drops += specks(SCREEN_UV, vec2(74, 13), 11.0) * 0.12;
	float mist = (0.028 + 0.017 * sin(TIME * 0.51 + SCREEN_UV.x * 5.0))
		* smoothstep(0.34, 0.92, SCREEN_UV.y);
	COLOR = vec4(0.64, 0.75, 0.83, rain_strength * (drops + mist));
}
