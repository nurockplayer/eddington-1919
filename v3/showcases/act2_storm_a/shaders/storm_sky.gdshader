shader_type sky;

uniform float storm_time;
uniform float flash;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(92.41, 157.13))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), w.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), w.x), w.y);
}

void sky() {
	float elevation = EYEDIR.y;
	vec2 plane = EYEDIR.xz / (0.22 + abs(elevation) * 1.6);
	vec2 p = plane * vec2(5.0, 3.7) + vec2(storm_time * 0.085, 0.0);
	float cloud = noise(p) * 0.53 + noise(p * 2.07) * 0.25 +
		noise(p * 4.17) * 0.14 + noise(p * 8.25) * 0.08;
	float thickness = smoothstep(0.29, 0.78, cloud);
	float moon = max(0.0, dot(EYEDIR, normalize(vec3(-0.44, 0.22, -1.0))));
	float backlight = pow(moon, 15.0) * 0.035;
	float horizon = exp(-abs(elevation) * 12.0);
	vec3 color = mix(vec3(0.014, 0.033, 0.055), vec3(0.003, 0.009, 0.022), thickness);
	color += vec3(0.18, 0.45, 0.58) * (backlight + horizon * 0.017);
	float bearing = atan(EYEDIR.x, -EYEDIR.z);
	float center = -0.23 + 0.42 * elevation + 0.019 * sin(elevation * 92.0) + 0.008 * sin(elevation * 226.0);
	float bolt = exp(-abs(bearing - center) * 900.0) * smoothstep(-0.025, 0.011, elevation) *
		(1.0 - smoothstep(0.20, 0.32, elevation));
	float fork = exp(-abs(bearing - center + (elevation - 0.105) * 0.62) * 1020.0) *
		smoothstep(0.018, 0.035, elevation) * (1.0 - smoothstep(0.107, 0.12, elevation));
	float sheet = exp(-abs(bearing + 0.20) * 2.3) * (0.10 + 0.29 * (1.0 - thickness));
	color += flash * (vec3(0.29, 0.55, 0.85) * sheet + vec3(0.65, 0.80, 1.0) * (bolt + fork) * 2.5);
	COLOR = color;
}
