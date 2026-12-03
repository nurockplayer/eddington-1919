shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D negative : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 field_center = vec2(0.54, 0.36);
uniform float field_radius = 0.29;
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
	vec3 glass = texture(negative, sample_center_uv + field * field_radius_uv + settle_uv).rgb;
	ALBEDO = mix(glass, vec3(0.004, 0.004, 0.003), smoothstep(0.87, 0.97, r));
	if (r < 0.89 && min(abs(pixel.x), abs(pixel.y)) < 0.5) {
		ALBEDO = vec3(0.024, 0.022, 0.019);
	}
}
