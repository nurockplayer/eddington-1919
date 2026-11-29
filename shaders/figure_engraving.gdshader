shader_type spatial;
render_mode unshaded, fog_disabled;

uniform float figure_tag = 19.0;

varying flat float cloth_pitch;

void vertex() {
	// Estimate the projected shoulder-to-shoe length at the figure's centre.
	float depth = -(MODELVIEW_MATRIX * vec4(0.0, 0.85, 0.0, 1.0)).z;
	float height_px = 0.5 * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]) * 1.55 / max(depth, 0.1);
	cloth_pitch = min(height_px / 120.0, 4.0);
}

float cloth_period(float gradient, float target) {
	return exp2(floor(log2(gradient * max(target, 1.0)) + 0.25));
}

float cloth_rule(float phase, float pitch, float target, float coverage) {
	float width = min(1.5, pitch * coverage);
	float distance = abs(fract(phase + 0.5) - 0.5) * pitch;
	float cut = smoothstep(-0.38, 0.22, 0.5 * width - distance);
	// Resolve the mark into its mean tone before it falls below a pixel.
	return mix(coverage, cut, smoothstep(1.0, 1.65, min(pitch, target)));
}

void fragment() {
	ROUGHNESS = figure_tag / 127.0;
	bool wool = figure_tag == 20.0;
	vec2 dx = dFdx(UV2);
	vec2 dy = dFdy(UV2);
	float gradient = max(length(vec2(dx.x, dy.x)), 0.0000001);
	float period = cloth_period(gradient, cloth_pitch);
	float pitch = period / gradient;
	float sun = cloth_rule(UV2.x / period, pitch, cloth_pitch, wool ? 0.38 : 0.12);
	float shade = cloth_rule(UV2.x / period, pitch, cloth_pitch, wool ? 0.38 : 0.35);
	if (wool) {
		float cross_gradient = max(length(vec2(dx.y, dy.y)), 0.0000001);
		float cross_target = min(0.83 * cloth_pitch, 0.79 * pitch);
		float cross_period = cloth_period(cross_gradient, cross_target);
		float cross_cut = cloth_rule(UV2.y / cross_period, cross_period / cross_gradient, cross_target, 0.40);
		shade = mix(shade, 1.0, cross_cut);
	}
	// The post pass chooses between the two impressions using the canvas shadow.
	ALBEDO = vec3(sun, shade, 0.0);
}
