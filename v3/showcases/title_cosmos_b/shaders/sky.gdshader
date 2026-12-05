shader_type sky;

vec2 random2(vec2 p) {
	vec3 n = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	n += dot(n, n.yzx + 33.33);
	return fract((n.xx + n.yz) * n.zy);
}

vec3 stars(vec2 p, float scale, float seed) {
	vec2 tile = floor(p * scale);
	vec2 f = fract(p * scale) - 0.5;
	vec2 dice = random2(tile + seed);
	float distance_to_star = length(f - (dice - 0.5) * 0.65);
	float core = exp(-distance_to_star * distance_to_star * 1600.0);
	float bloom = exp(-distance_to_star * 27.0);
	float intensity = smoothstep(0.82, 1.0, dice.x);
	vec3 tint = mix(vec3(0.43, 0.60, 1.0), vec3(1.0, 0.77, 0.51), dice.y);
	return tint * intensity * (core * 0.64 + bloom * 0.13);
}

void sky() {
	vec3 d = EYEDIR;
	vec2 p = SKY_COORDS;
	float lane = dot(d, normalize(vec3(-0.53, 0.82, 0.30)));
	float strata = exp(-abs(lane) * 5.0);
	float fold = sin(d.x * 15.0 + d.z * 8.0) * sin(d.y * 19.0 - d.x * 9.0);
	float cloud = strata * (0.67 + 0.25 * fold + 0.08 * sin(d.z * 61.0 + d.y * 49.0));
	float warmth = pow(max(dot(d, normalize(vec3(-0.26, 0.06, -1.0))), 0.0), 14.0);
	vec3 back = vec3(0.003, 0.007, 0.018);
	back += vec3(0.011, 0.020, 0.037) * cloud + vec3(0.020, 0.010, 0.007) * warmth;
	if (AT_CUBEMAP_PASS) {
		float solar_fill = pow(max(dot(d, normalize(vec3(-0.32, 0.84, 0.48))), 0.0), 7.0);
		float blue_fill = pow(max(dot(d, normalize(vec3(0.74, 0.62, -0.40))), 0.0), 4.0);
		back += vec3(1.50, 0.83, 0.42) * solar_fill + vec3(0.22, 0.41, 0.84) * blue_fill;
	}
	COLOR = back + stars(p, 215.0, 0.0) + stars(p, 128.0, 12.3) * 0.59;
}
