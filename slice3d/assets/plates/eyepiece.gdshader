shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D negative : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 field_center = vec2(0.5, 0.46);
uniform float field_radius = 0.35;
uniform vec2 sample_center_uv;
uniform float field_radius_uv;
uniform vec2 settle_uv;

void fragment() {
	vec2 center_px = floor(field_center * VIEWPORT_SIZE) + vec2(0.5);
	vec2 pixel = SCREEN_UV * VIEWPORT_SIZE - center_px;
	vec2 field = pixel / (field_radius * VIEWPORT_SIZE.y);
	float r = length(field);
	if (r > 1.0) {
		discard;
	}
	float density = texture(negative, sample_center_uv + field * field_radius_uv + settle_uv).r;
	float grain = fract(52.9829189 * fract(dot(floor(SCREEN_UV * VIEWPORT_SIZE),
		vec2(0.06711056, 0.00583715)))) - 0.5;
	float emulsion = 1.02 - 0.42 * r * r
		+ 0.031 * sin(dot(field, vec2(3.5, -2.1))) + 0.068 * grain;
	float dust = (1.0 - smoothstep(0.0025, 0.0095, length(field - vec2(0.46, -0.32))))
		+ (1.0 - smoothstep(0.002, 0.008, length(field - vec2(-0.56, -0.28))));
	float glass = emulsion * mix(0.012, 1.0, smoothstep(0.52, 0.847, density)) - 0.42 * dust;
	if (r < 0.97 && abs(pixel.y) < 0.5) {
		glass = glass * 0.19 + 0.008;
	}
	ALBEDO = vec3(mix(glass, 0.004, smoothstep(0.957, 0.997, r)));
}
