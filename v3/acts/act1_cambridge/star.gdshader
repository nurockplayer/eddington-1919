shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

void fragment() {
	float radius = length(UV * 2.0 - 1.0);
	ALBEDO = COLOR.rgb;
	ALPHA = 1.0 - smoothstep(0.06, 1.0, radius);
}
