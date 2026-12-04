shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;

uniform sampler2D negative : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 field_center = vec2(0.5, 0.5);
uniform float field_radius = 0.35;
uniform vec2 sample_center_uv;
uniform float field_radius_uv;
uniform vec2 settle_uv;
uniform vec2 star_centers[12];
uniform int star_a;

void fragment() {
	vec2 center_px = floor(field_center * VIEWPORT_SIZE) + vec2(0.5);
	vec2 pixel = SCREEN_UV * VIEWPORT_SIZE - center_px;
	vec2 field = pixel / (field_radius * VIEWPORT_SIZE.y);
	float r = length(field);
	if (r > 1.0) {
		discard;
	}
	// Slight off-axis distortion brings the edge stars into the glass before the stop feathers them.
	vec2 plate_uv = sample_center_uv + field * (1.0 + 0.08 * smoothstep(0.65, 0.92, r)) * field_radius_uv + settle_uv;
	float density = texture(negative, plate_uv).r;
	float star_glass = 1.0;
	// The optic enlarges the negative's calibrated star images with a soft point-spread profile.
	for (int i = 0; i < 12; i++) {
		vec2 star = (plate_uv - star_centers[i]) / field_radius_uv;
		float core = 0.012 + 0.001 * float(i);
		if (i != star_a) {
			star /= 0.56;
			// Let a centroid passing behind the stop fade with its halo.
			float off_axis = length(star_centers[i] - sample_center_uv - settle_uv) / field_radius_uv;
			core = mix(0.145, 1.0, smoothstep(1.048, 1.065, off_axis));
		}
		float profile = smoothstep(0.00115, 0.00492, dot(star, star));
		star_glass = min(star_glass, mix(core, 1.0, profile));
	}
	float grain = fract(52.9829189 * fract(dot(floor(SCREEN_UV * VIEWPORT_SIZE),
		vec2(0.06711056, 0.00583715)))) - 0.5;
	float emulsion = 1.02 - 0.56 * r * r
		+ 0.031 * sin(dot(field, vec2(3.5, -2.1))) + 0.110 * grain;
	float dust = (1.0 - smoothstep(0.0025, 0.0095, length(field - vec2(0.46, -0.32))))
		+ (1.0 - smoothstep(0.002, 0.008, length(field - vec2(-0.56, -0.28))));
	float glass = (emulsion - 0.035 * (1.0 - density)) * star_glass - 0.42 * dust;
	float wire_offset = round(22.0 * VIEWPORT_SIZE.y / 1080.0);
	if (r < 0.97 && abs(abs(pixel.y) - wire_offset) < 0.5) {
		glass = min(glass, emulsion * 0.072 + 0.008);
	}
	ALBEDO = vec3(mix(glass, 0.004, smoothstep(0.957, 0.997, r)));
}
