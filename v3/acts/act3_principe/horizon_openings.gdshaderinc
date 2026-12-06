float horizon_azimuth(vec3 sight) {
	return mod(atan(sight.x, sight.z) + 2.32 + 3.14159265, 6.28318531) - 3.14159265;
}

float horizon_hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float horizon_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(horizon_hash(cell), horizon_hash(cell + vec2(1.0, 0.0)), f.x),
		mix(horizon_hash(cell + vec2(0.0, 1.0)), horizon_hash(cell + vec2(1.0)), f.x), f.y);
}

// Look through the same far bank from the sky and from the reflected sky ray.
// The components are clear air beneath the bank, cloud opacity, and rain transmission.
vec3 horizon_bank(vec2 p, float form) {
	float rag = horizon_noise(vec2(p.x * 81.0 + p.y * 94.0, p.y * 188.0) + vec2(11.2, 6.7));
	float base = p.y - 0.009 + 0.039 * (form - 0.44);
	float cloud = smoothstep(-0.0025, 0.0045, base);
	float scud = smoothstep(0.58, 0.85, rag) * smoothstep(-0.009, 0.010, p.y);
	cloud += (1.0 - cloud) * scud;
	cloud = mix(cloud, 1.0, smoothstep(0.016, 0.023, p.y));

	// Clearances in the rain field are broad. The curtains lean and billow
	// through the slit as they descend, so the light has no fixed vertical edge.
	float a = p.x + 1.25 * p.y + 0.047 * (form - 0.5);
	float clearance = max(min(a + 0.055, 0.325 - a), min(a - 0.503, 0.593 - a));
	float distant_curtain = smoothstep(-0.150, 0.139, min(a + 0.527, -0.457 - a));
	float air = max(smoothstep(-0.119, 0.106, clearance), distant_curtain);
	return vec3((1.0 - cloud) * air, cloud, air);
}

float horizon_cloud_form(vec2 p) {
	return 0.61 * horizon_noise(vec2(p.x * 25.0 - p.y * 31.0, p.y * 144.0) + vec2(6.5, 2.7))
		+ 0.28 * horizon_noise(vec2(p.x * 54.0 + p.y * 107.0, p.y * 274.0) + vec2(4.3, 7.8))
		+ 0.11 * horizon_noise(vec2(p.x * 129.0 - p.y * 138.0, p.y * 473.0) + vec2(2.1, 5.5));
}

float horizon_light(float a) {
	float main_light = (a - 0.142) / 0.092;
	float scattered = (a - 0.565) / 0.135;
	return 0.20 + 0.58 * exp(-main_light * main_light) + 0.11 * exp(-scattered * scattered);
}

// SunshineClouds samples the weak light scattered from the slit into the nearer deck.
float horizon_openings(float azimuth) {
	vec2 foot = vec2(azimuth, 0.001);
	return 0.10 * horizon_light(azimuth) * horizon_bank(foot, horizon_cloud_form(foot)).x;
}
