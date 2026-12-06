shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

varying vec3 from_probe;

void vertex() {
	from_probe = VERTEX;
}

void fragment() {
	// Dim walls with a broad overhead return and softer reflected light off the side wall.
	vec3 direction = normalize(from_probe);
	float ceiling = smoothstep(0.67, 0.93, dot(direction, normalize(vec3(-0.45, 0.86, 0.24))));
	float wall = smoothstep(0.74, 0.96, dot(direction, normalize(vec3(0.90, 0.20, 0.38))));
	ALBEDO = vec3(0.039 + 0.67 * ceiling + 0.085 * wall);
}
