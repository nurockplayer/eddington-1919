shader_type canvas_item;
// Self-authored procedural glass and developer, over the existing bench engraving.
// Art direction: clear red-lit glass in the tray, with dark silver gathering as it develops.

uniform float develop_progress : hint_range(0.0, 1.0) = 0.0;
uniform float slosh_energy : hint_range(0.0, 1.0) = 0.0;
uniform float slosh_phase = 0.0;

void fragment() {
	vec2 uv = UV;
	float wave_x = sin(uv.y * 18.0 + slosh_phase * 5.2) * cos(uv.x * 9.0 - slosh_phase * 3.1);
	float wave_y = cos(uv.x * 16.0 - slosh_phase * 4.4) * sin(uv.y * 10.0 + slosh_phase * 2.7);
	vec2 sample_uv = clamp(uv + vec2(wave_x, wave_y) * 0.005 * slosh_energy, vec2(0.0), vec2(1.0));
	// Recover the exposure density from the glass tones used by plate_render.gd.
	float density = clamp((0.81 - texture(TEXTURE, sample_uv).r) / 0.72, 0.0, 1.0);
	float reveal = smoothstep(0.02, 0.96, develop_progress);
	float developed = pow(density, mix(3.0, 1.0, reveal)) * reveal;

	vec3 glass = mix(vec3(0.76, 0.53, 0.45), vec3(0.61, 0.40, 0.34), uv.x);
	vec3 col = mix(glass, vec3(0.17, 0.073, 0.063), developed);
	float band = uv.x * 1.4 - uv.y * 0.8 - sin(slosh_phase * 2.1) * 0.35;
	float sheen = exp(-band * band * 32.0);
	col += vec3(0.94, 0.59, 0.44) * sheen * (0.075 + 0.12 * slosh_energy);

	// A reflected rim on the lamp side and a darker glass edge toward the viewer.
	float near_edge = 1.0 - smoothstep(0.0, 0.018, min(uv.x, uv.y));
	float far_edge = smoothstep(0.976, 1.0, max(uv.x, uv.y));
	col = mix(col, vec3(0.92, 0.68, 0.57), near_edge * 0.75);
	col = mix(col, vec3(0.28, 0.13, 0.10), far_edge * 0.92);
	COLOR = vec4(col, 0.82 + 0.18 * max(developed, max(near_edge, far_edge)));
}
