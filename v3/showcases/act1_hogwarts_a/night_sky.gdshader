shader_type sky;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 w = fract(p);
	w = w * w * (3.0 - 2.0 * w);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), w.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + 1.0), w.x), w.y);
}

float stars(vec2 p, float frequency, float density, float radius) {
	vec2 cell = floor(p * frequency);
	vec2 center = vec2(hash(cell + 13.0), hash(cell - 67.0)) * 0.62 + 0.19;
	float d = length(fract(p * frequency) - center);
	float strength = hash(cell + 39.0);
	return step(1.0 - density, strength) * (1.0 - smoothstep(radius * 0.20, radius, d))
		* mix(0.24, 1.0, hash(cell + 59.0));
}

void sky() {
	vec3 direction = normalize(EYEDIR);
	vec3 moonward = normalize(vec3(0.09, 0.63, -0.77));
	float altitude = clamp(direction.y, 0.0, 1.0);
	float lunar_glow = pow(max(dot(direction, moonward), 0.0), 15.0);
	vec3 night = mix(vec3(0.020, 0.032, 0.066), vec3(0.004, 0.009, 0.028),
		pow(altitude, 0.46)) + vec3(0.053, 0.086, 0.16) * lunar_glow;

	if (!AT_CUBEMAP_PASS) {
		vec2 p = vec2(atan(direction.x, -direction.z), asin(direction.y));
		float star = stars(p, 115.0, 0.20, 0.062) * 0.43;
		star += stars(p + 2.7, 57.0, 0.105, 0.075) * 1.03;
		star += stars(p - 1.7, 23.0, 0.085, 0.044) * 2.6;
		vec2 w = vec2(p.x * 2.5, p.y * 17.0) + TIME * vec2(0.014, -0.007);
		float warp = noise(w * 0.39);
		float cirrus = noise(w + vec2(warp * 2.5, warp * 2.2)) * 0.63
			+ noise(w * 2.12) * 0.25 + noise(w * 5.1) * 0.12;
		float cloud = smoothstep(0.53, 0.79, cirrus) * smoothstep(-0.03, 0.19, direction.y);
		night += vec3(0.041, 0.063, 0.110) * cloud * (0.55 + lunar_glow);
		night += vec3(0.70, 0.83, 1.0) * star * (1.0 - cloud * 0.9)
			* smoothstep(-0.01, 0.12, direction.y);
	}
	COLOR = night;
}
