shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float clock = 0.0;
uniform float flash = 0.0;

float hash(float n) {
	return fract(sin(n * 41.733) * 15731.743);
}

float rain(vec2 uv, float columns, float rate) {
	float stripe = uv.x * columns + uv.y * 0.81;
	float column = floor(stripe);
	float age = fract(uv.y * 1.5 - clock * rate * (0.65 + hash(column)) + hash(column + 7.0));
	float width = 1.0 - smoothstep(0.015, 0.095, abs(fract(stripe) - 0.5));
	return width * smoothstep(0.64, 1.0, age) * hash(column + 16.0);
}

void fragment() {
	vec2 uv = UV;
	float water = rain(uv, 57.0, 3.1) + 0.55 * rain(uv + vec2(0.022, 0.08), 31.0, 2.2);
	float cloud = 0.5 + 0.5 * sin(8.2 * uv.y + 2.2 * sin(5.0 * uv.x - clock * 0.13));
	vec3 night = vec3(0.013, 0.038, 0.091) * (0.65 + 0.70 * cloud);
	vec3 lightning = vec3(0.17, 0.41, 0.89) * (0.17 + 0.83 * cloud);
	ALBEDO = night + flash * lightning + water * vec3(0.12, 0.29, 0.51) * (0.7 + flash);
}
