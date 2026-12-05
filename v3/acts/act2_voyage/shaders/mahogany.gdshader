shader_type spatial;

uniform vec4 varnish : source_color = vec4(0.22, 0.124, 0.081, 1.0);
uniform bool upright = false;
varying vec3 wood;

float grain_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 h = vec4(dot(cell, vec2(91.71, 183.59))) + vec4(0.0, 91.71, 183.59, 275.30);
	vec4 n = fract(sin(h) * 43758.54);
	return mix(mix(n.x, n.y, w.x), mix(n.z, n.w, w.x), w.y);
}

void vertex() {
	wood = VERTEX;
}

void fragment() {
	vec2 board = upright ? vec2(wood.y, wood.x + wood.z) : vec2(wood.x, wood.z + wood.y);
	float slow_grain = grain_noise(board * vec2(3.5, 29.0));
	float fibres = grain_noise(board * vec2(18.0, 480.0) + vec2(0.0, slow_grain * 5.0));
	float pores = grain_noise(board * vec2(105.0, 890.0));
	float grain = 0.83 + (slow_grain - 0.5) * 0.29 + (fibres - 0.5) * 0.20;
	float scuff = smoothstep(0.64, 0.95, grain_noise(board * vec2(7.0, 19.0)));
	ALBEDO = varnish.rgb * grain + vec3(0.025, 0.014, 0.009) * scuff;
	ROUGHNESS = 0.39 + 0.16 * fibres + 0.13 * scuff + 0.07 * pores;
	SPECULAR = 0.45;
}
