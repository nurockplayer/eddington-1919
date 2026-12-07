shader_type spatial;
render_mode unshaded, fog_disabled;

varying vec3 pane_ray;
uniform float rain_time = 0.0;

void vertex() {
	pane_ray = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), f.x), f.y);
}

float crown(vec2 p, vec2 centre, vec2 radius) {
	float foliage = 0.32 * noise(p * 34.0) + 0.18 * noise(p * 101.0)
		+ 0.10 * noise(p * 233.0);
	return 1.0 - smoothstep(0.95, 1.06, length((p - centre) / radius) + foliage);
}

float rivulets(vec2 uv, float columns, float slope) {
	vec2 p = vec2((uv.x + slope * uv.y) * columns, uv.y * 3.2);
	float column = floor(p.x);
	float seed = hash(vec2(column, columns));
	float travel = p.y - rain_time * mix(0.35, 1.0, seed) + 9.0 * seed;
	float tail = 1.0 - fract(travel);
	float run = smoothstep(0.0, 0.02, tail) * (1.0 - smoothstep(0.03, 0.27, tail));
	float drip = abs(fract(p.x) - mix(0.28, 0.70, seed));
	float line = 1.0 - smoothstep(0.020, 0.092, drip);
	return run * line * seed;
}

void fragment() {
	float rain = rivulets(UV, 91.0, -0.016) + 0.52 * rivulets(UV, 167.0, -0.009);
	vec2 p = UV - 0.11 * pane_ray.xy / max(pane_ray.z, 0.5);
	p.x += 0.013 * rain;
	float overcast = 0.56 + 0.32 * noise(p * vec2(3.4, 6.0)) + 0.08 * noise(p * 17.0);
	vec3 sky = vec3(0.098, 0.133, 0.185) * overcast;
	float trees = max(crown(p, vec2(-0.04, 0.80), vec2(0.30, 0.45)),
		crown(p, vec2(0.20, 0.95), vec2(0.34, 0.37)));
	trees = max(trees, crown(p, vec2(0.97, 0.70), vec2(0.38, 0.50)));
	trees = max(trees, crown(p, vec2(0.70, 0.94), vec2(0.36, 0.28)));
	float trunk = 1.0 - smoothstep(0.006, 0.014, abs(p.x - 0.88 + 0.11 * (p.y - 0.83)));
	trees = max(trees, trunk * smoothstep(0.49, 0.55, p.y));
	float leaf_light = 0.45 + 0.55 * noise(p * 91.0);
	vec3 canopy = vec3(0.008, 0.016, 0.019) * leaf_light;
	float bead = hash(floor(UV * vec2(139, 123)));
	vec2 cell = fract(UV * vec2(139, 123)) - 0.5;
	float droplets = smoothstep(0.76, 0.96, bead)
		* (1.0 - smoothstep(0.08, 0.23, length(cell * vec2(1.22, 0.78))));
	ALBEDO = mix(sky, canopy, trees) + vec3(0.09, 0.12, 0.17) * (rain * 0.68 + droplets * 0.34);
}
