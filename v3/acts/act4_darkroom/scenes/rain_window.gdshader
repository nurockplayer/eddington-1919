shader_type spatial;
render_mode unshaded, fog_disabled;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

vec2 rivulets(vec2 uv, float columns, float speed) {
	float column = floor(uv.x * columns);
	float seed = hash(vec2(column, columns));
	float fall = uv.y - TIME * speed * mix(0.45, 1.25, seed) + seed * 7.0;
	float row = floor(fall * 2.15);
	float id = hash(vec2(column, row + columns));
	float y = fract(fall * 2.15);
	float x = fract(uv.x * columns) - mix(0.18, 0.82, id);
	x += sin(uv.y * 51.0 + id * 14.0) * 0.019;
	float width = mix(0.025, 0.066, id);
	float head = 1.0 - smoothstep(0.52, 1.0, length(vec2(x / width, (y - 0.70) / 0.029)));
	float trail = (1.0 - smoothstep(width * 0.20, width * 0.57, abs(x)))
		* smoothstep(0.10, 0.57, y) * (1.0 - smoothstep(0.68, 0.72, y));
	float wet = (head + trail * 0.44) * smoothstep(0.24, 0.47, id);
	return vec2(wet, wet * sign(x));
}

void fragment() {
	vec2 near_rain = rivulets(UV, 27.0, 0.18);
	vec2 fine_rain = rivulets(UV + vec2(0.017, 0.4), 57.0, 0.31);
	vec2 glass = UV + vec2(near_rain.y * 0.019 + fine_rain.y * 0.005, 0.0);
	vec2 drift = vec2(TIME * 0.018, TIME * 0.006);
	vec2 sky_uv = glass * vec2(2.4, 3.9) + drift;
	float sky = cloud(sky_uv) * 0.63 + cloud(sky_uv * 2.1) * 0.26
		+ cloud(sky_uv * 4.2) * 0.11;
	vec3 overcast = mix(vec3(0.035, 0.064, 0.104), vec3(0.14, 0.23, 0.34), sky);
	float edges = smoothstep(0.0, 0.11, UV.x) * smoothstep(0.0, 0.11, 1.0 - UV.x);
	ALBEDO = overcast * mix(0.72, 1.0, edges) * mix(1.08, 0.76, UV.y)
		+ (near_rain.x * 0.11 + fine_rain.x * 0.043) * vec3(0.49, 0.74, 1.0);
}
