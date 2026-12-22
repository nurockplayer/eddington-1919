shader_type sky;

uniform vec3 moon_direction = vec3(-0.49, 0.78, -0.39);

float star_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	vec3 ray = EYEDIR;
	float elevation = max(ray.y, 0.0);
	vec3 horizon = vec3(0.049, 0.082, 0.142);
	vec3 zenith = vec3(0.005, 0.012, 0.032);
	vec3 night = mix(horizon, zenith, smoothstep(0.0, 0.92, elevation));

	float m = length(ray - normalize(moon_direction));
	float halo = exp(-m * 8.0);
	night += vec3(0.125, 0.223, 0.38) * halo;
	float disc = 1.0 - smoothstep(0.024, 0.026, m);
	float mares = 0.86 + 0.14 * sin(ray.x * 414.0 + ray.z * 301.0) * cos(ray.z * 216.0);
	night += vec3(2.7, 3.1, 3.8) * disc * mares;

	vec2 dome = SKY_COORDS * vec2(420.0, 240.0);
	vec2 cell = floor(dome);
	float seed = star_hash(cell);
	vec2 offset = vec2(star_hash(cell + 14.9), star_hash(cell - 21.4)) * 0.66 + 0.17;
	float point = 1.0 - smoothstep(0.024, 0.078 + 0.04 * seed, length(fract(dome) - offset));
	night += vec3(0.49, 0.67, 0.93) * point * step(0.922, seed)
			* smoothstep(0.01, 0.18, elevation) * (1.0 - halo);
	float wisps = sin(ray.z * 24.0 + ray.x * 17.0 + sin(ray.x * 11.0) * 2.0);
	night += vec3(0.022, 0.038, 0.066) * pow(max(wisps, 0.0), 4.0)
			* exp(-abs(elevation - 0.17) * 9.0);
	COLOR = night;
}
