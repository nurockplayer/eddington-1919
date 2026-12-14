shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform float rain : hint_range(0.0, 1.0) = 1.0;
uniform float armistice : hint_range(0.0, 1.0) = 0.0;
uniform float motion : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float time = TIME * motion;
	vec2 drift = uv * vec2(3.5, 7.0) + vec2(0.068 * time, 0.0);
	float clouds = 0.58 * noise(drift) + 0.28 * noise(drift * 2.1)
		+ 0.14 * noise(drift * 4.2);
	vec3 sky = mix(vec3(0.22, 0.29, 0.36), vec3(0.54, 0.61, 0.64), clouds);
	float break_in_cloud = 1.0 - smoothstep(0.15, 0.67, length((uv - vec2(0.70, 0.37))
		* vec2(1.3, 1.0)) + clouds * 0.29);
	sky += vec3(0.33, 0.245, 0.11) * break_in_cloud * armistice;

	float span = uv.x * 9.0;
	float roof = 0.94 - (0.14 + hash(vec2(floor(span), 14.0)) * 0.09)
		* (1.0 - abs(fract(span) * 2.0 - 1.0));
	float chimney = step(0.57, fract(span)) * (1.0 - step(0.65, fract(span)));
	roof -= chimney * 0.04;
	sky = mix(sky, vec3(0.16, 0.18, 0.20), smoothstep(-0.008, 0.012, uv.y - roof));

	vec2 pane = vec2((uv.x + 0.042 * uv.y) * 123.0, uv.y * 11.0 - time * 2.2);
	float seed = hash(floor(pane));
	vec2 drop = fract(pane);
	float streak = (1.0 - smoothstep(0.015, 0.105, abs(drop.x - (0.22 + seed * 0.54))))
		* smoothstep(0.12, 0.62, drop.y) * (1.0 - smoothstep(0.63, 0.96, drop.y));
	streak *= smoothstep(1.0 - rain * 0.78, 1.0, seed);
	ALBEDO = sky + vec3(0.13, 0.16, 0.18) * streak;
}
