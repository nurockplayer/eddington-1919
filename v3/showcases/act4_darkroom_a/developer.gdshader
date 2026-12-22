shader_type spatial;
render_mode cull_disabled, depth_draw_never;

uniform float agitation : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.43, 1.0);
	vec2 corner = max(abs(UV - 0.5) - vec2(0.414, 0.382), vec2(0.0));
	float on_water = 1.0 - smoothstep(0.101, 0.109, length(corner * vec2(1.27, 0.93)));
	float radius = length(p + vec2(0.24, -0.13));
	float wake = cos(108.0 * radius - TIME * 12.0) * exp(-1.7 * radius) * agitation;
	float wave_x = cos(41.0 * p.x + 17.0 * p.y + TIME * 1.7) * 0.075;
	float wave_y = sin(17.0 * p.x - 51.0 * p.y + TIME * 2.3) * 0.067;
	vec2 slope = vec2(wave_x, wave_y) + normalize(p + vec2(0.2401, -0.1302)) * wake * 0.27;
	NORMAL_MAP = vec3(0.5 + slope, 1.0);
	float grazing = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 4.0);
	float glint = pow(max(cos(24.0 * p.x + 29.0 * p.y + TIME * 1.2 + wake), 0.0), 16.0);
	float meniscus = smoothstep(0.078, 0.10, length(corner * vec2(1.27, 0.93)));
	ALBEDO = mix(vec3(0.046, 0.020, 0.020), vec3(0.14, 0.042, 0.038), grazing);
	ROUGHNESS = 0.105 + 0.055 * abs(wave_y + wake);
	SPECULAR = 0.72;
	EMISSION = vec3(0.27, 0.040, 0.047) * (glint * 0.18 + meniscus * 0.22);
	ALPHA = on_water * (0.21 + grazing * 0.38 + meniscus * 0.12);
}
