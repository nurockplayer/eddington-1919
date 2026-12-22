shader_type sky;

uniform float reveal : hint_range(0.0, 1.0) = 0.0;

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float field(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1,0)).x, w.x),
		mix(hash2(i + vec2(0,1)).x, hash2(i + vec2(1,1)).x, w.x), w.y);
}

vec3 stars(vec2 p, float cells, float probability) {
	vec2 pos = p * cells;
	vec2 cell = floor(pos);
	vec2 rand = hash2(cell);
	vec2 uv = fract(pos) - 0.19 - 0.62 * hash2(cell + 80.3);
	float bright = pow(rand.y, 5.0) + 0.16;
	float core = exp(-dot(uv, uv) / (bright * 0.011));
	float arms = exp(-abs(uv.x) * 45.0 - abs(uv.y) * 10.0)
		+ exp(-abs(uv.y) * 45.0 - abs(uv.x) * 10.0);
	return mix(vec3(0.57, 0.74, 1.0), vec3(1.0, 0.69, 0.39), rand.x)
		* (core * 2.1 + arms * 0.22) * bright * step(probability, rand.x);
}

void sky() {
	vec3 axis = normalize(vec3(0.03, 0.69, -0.72));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), axis));
	vec3 up = cross(axis, right);
	float facing = dot(EYEDIR, axis);
	vec2 p = vec2(dot(EYEDIR, right), dot(EYEDIR, up)) / max(facing, 0.10);
	float r = length(p);
	vec2 ray = p / max(r, 0.0001);
	float theta = atan(p.y, p.x);
	float gravity = 0.125;
	vec2 source = p - ray * (gravity * gravity) / max(r, 0.016);
	float clouds = field(source * 5.0 + vec2(24,10)) * 0.48
		+ field(source * 11.0 - vec2(10,8)) * 0.30
		+ field(source * 28.0) * 0.15 + field(source * 63.0) * 0.07;
	float dust_lane = exp(-abs(source.y * 4.3 + source.x * 1.7
		+ (field(source * 2.5) - 0.5) * 1.9));
	vec3 nebula = mix(vec3(0.035, 0.055, 0.16), vec3(0.12, 0.043, 0.07), field(source * 4.5));
	vec3 cosmos = vec3(0.002, 0.005, 0.013) + nebula * pow(clouds * dust_lane, 2.1) * 2.0;
	cosmos += stars(source + 5.37, 156.0, 0.45) * 0.57;
	cosmos += stars(source - 7.13, 86.0, 0.88) * 0.52;
	cosmos += stars(source, 42.0, 0.966) * 1.1;

	float warped_ring = gravity + 0.0029 * sin(theta * 2.0 + 1.1);
	float dr = r - warped_ring;
	float jets = 0.17 + 0.83 * pow(0.5 + 0.5 * sin(theta * 2.0 + 0.4), 3.0);
	float knots = 0.64 + field(vec2(cos(theta), sin(theta)) * 17.0) * 0.60;
	float optically_thin = exp(-abs(dr) * 54.0) * 0.30;
	float rings = exp(-abs(dr) * 300.0) * 1.7 + exp(-abs(dr - 0.012) * 580.0) * 0.30;
	vec3 amber = vec3(1.0, 0.48, 0.13);
	vec3 ice = vec3(0.29, 0.59, 1.0);
	cosmos *= smoothstep(0.046, 0.074, r);
	cosmos += mix(amber, ice, smoothstep(-0.3, 0.76, sin(theta + 1.0)))
		* (rings + optically_thin) * jets * knots;
	COLOR = mix(vec3(0.012, 0.017, 0.027), cosmos, reveal * smoothstep(0.12, 0.68, facing));
}
