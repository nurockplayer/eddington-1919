shader_type spatial;
render_mode unshaded, depth_draw_never;

void fragment() {
	float facing = max(dot(NORMAL, VIEW), 0.0);
	float rim = pow(1.0 - facing, 2.4);
	ALBEDO = mix(vec3(0.10, 0.067, 0.036), vec3(0.47, 0.36, 0.22), rim);
	ALPHA = mix(0.09, 0.44, rim);
}
