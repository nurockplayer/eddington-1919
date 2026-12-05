shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, blend_add, depth_draw_never;

varying vec4 star;

void vertex() {
	vec4 center = VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float size = length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * (center + vec4(VERTEX.xy * size, 0.0, 0.0));
	star = COLOR;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0) {
		discard;
	}
	float peak = exp(-r2 * 18.0);
	float halo = 0.28 * exp(-r2 * 4.3);
	float spike = exp(-abs(p.x * p.y) * 93.0) * exp(-r2 * 4.0);
	ALBEDO = star.rgb * star.a * (peak * 1.8 + halo + 0.22 * spike);
	ALPHA = 1.0;
}
