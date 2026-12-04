shader_type spatial;
render_mode unshaded, fog_disabled;

varying vec2 wall_position;

void vertex() {
	wall_position = VERTEX.xy;
}

void fragment() {
	vec2 offset = wall_position - vec2(-0.30, -0.08);
	float wash = exp(-pow(offset.x / 0.43, 2.0) - pow(offset.y / 0.17, 2.0));
	wash *= 1.0 - smoothstep(0.02, 0.11, wall_position.y);
	float seam = 1.0 - smoothstep(0.0005, 0.0018, abs(wall_position.y + 0.07));
	ALBEDO = vec3(1.0, 0.86, 0.72) * (0.00045 + wash * (0.0064 - 0.0025 * seam));
}
