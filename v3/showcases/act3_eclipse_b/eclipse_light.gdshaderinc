float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), u.x),
		mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), u.x), u.y);
}

float storm_field(vec2 p) {
	mat2 turn = mat2(vec2(1.60, 1.20), vec2(-1.20, 1.60));
	float detail = 0.0;
	float amplitude = 0.50;
	for (int i = 0; i < 5; i++) {
		detail += amplitude * noise2(p);
		p = turn * p + vec2(13.1, 28.7);
		amplitude *= 0.52;
	}
	return detail;
}

vec3 horizon_light(vec3 ray, vec3 sun, float totality) {
	float h = abs(ray.y);
	float streak = pow(max(0.0, dot(normalize(ray.xz + vec2(0.00001)), normalize(sun.xz))), 6.0);
	vec3 crimson = vec3(0.86, 0.095, 0.045) * exp(-h * 13.0);
	vec3 ember = vec3(1.14, 0.41, 0.105) * exp(-h * 29.0);
	vec3 gold = vec3(1.15, 0.80, 0.35) * exp(-h * 52.0) * (0.24 + 0.76 * streak);
	return (crimson + ember + gold) * mix(0.46, 1.0, totality);
}

vec2 eclipse_plane(vec3 ray, vec3 sun) {
	vec3 right = normalize(cross(sun, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, sun);
	return vec2(dot(ray, right), dot(ray, up));
}
