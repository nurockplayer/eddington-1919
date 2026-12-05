shader_type fog;

uniform vec3 lens;
uniform vec3 screen;

void fog() {
	vec3 axis = normalize(screen - lens);
	vec3 horizontal = normalize(cross(vec3(0.0, 1.0, 0.0), axis));
	vec3 vertical = cross(axis, horizontal);
	vec3 ray = WORLD_POSITION - lens;
	float distance_along = dot(ray, axis);
	float t = distance_along / length(screen - lens);
	vec3 center = lens + axis * distance_along;
	vec3 offset = WORLD_POSITION - center;
	vec2 section = vec2(dot(offset, horizontal), dot(offset, vertical));
	vec2 radius = mix(vec2(0.17), vec2(1.96, 1.30), clamp(t, 0.0, 1.0));
	float ellipse = length(section / radius);
	float edge = 1.0 - smoothstep(0.77, 1.0, ellipse);
	float axial = smoothstep(0.0, 0.035, t) * (1.0 - smoothstep(0.96, 1.0, t));
	float streaks = 0.90 + 0.1 * sin(24.0 * section.y / radius.y + 3.0 * section.x / radius.x);
	DENSITY = 0.105 * edge * axial * streaks;
	ALBEDO = vec3(1.0, 0.70, 0.32);
	EMISSION = vec3(0.91, 0.47, 0.16) * (0.9 + 1.5 * (1.0 - t));
}
