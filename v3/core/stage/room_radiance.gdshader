shader_type sky;

void sky() {
	// Dim walls with a broad overhead return and softer reflected light off the side wall.
	float ceiling = smoothstep(0.67, 0.93, dot(EYEDIR, normalize(vec3(-0.45, 0.86, 0.24))));
	float wall = smoothstep(0.74, 0.96, dot(EYEDIR, normalize(vec3(0.90, 0.20, 0.38))));
	COLOR = vec3(0.039 + 0.67 * ceiling + 0.085 * wall);
}
