shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

uniform bool moonlit = false;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (!moonlit) {
		// Clip-space w cancels the perspective divide. UV2.x is the core
		// diameter in pixels, and the quad includes the halo at 2.5 times it.
		clip.xy += (UV * 2.0 - 1.0) * UV2.x * 2.5 * clip.w / VIEWPORT_SIZE;
	}
	POSITION = clip;
}

void fragment() {
	float radius = length(UV * 2.0 - 1.0);
	if (moonlit) {
		ALBEDO = COLOR.rgb;
		ALPHA = 1.0 - smoothstep(0.06, 1.0, radius);
	} else {
		float core = 1.0 - smoothstep(0.34, 0.46, radius);
		float halo = mix(0.014, 0.055, smoothstep(0.16, 1.55, UV2.y));
		ALBEDO = COLOR.rgb * mix(halo, UV2.y, core);
		ALPHA = 1.0 - smoothstep(0.76, 1.0, radius);
	}
}
