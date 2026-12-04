shader_type spatial;

uniform sampler2D negative : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 roughness_range = vec2(0.10, 0.19);
uniform float backlight = 0.0;
uniform bool show_rebate = true;
uniform vec3 lamp_position;

void fragment() {
	// The L8 negative samples as raw codes, including on Metal. Decode to linear
	// transmission here; the clear field code 213 corresponds to 0.6654.
	float code = texture(negative, UV).r;
	float linear_light = code <= 0.04045 ? code / 12.92 : pow((code + 0.055) / 1.055, 2.4);
	float density = linear_light / 0.6654;
	vec2 distance_to_edge = (0.5 - abs(UV - 0.5)) / vec2(0.018, 0.029);
	float rebate = show_rebate ? 1.0 - smoothstep(0.90, 1.10,
		min(distance_to_edge.x, distance_to_edge.y)) : 0.0;
	float bounced = 0.85 + 0.36 * UV.x + 0.09 * UV.y;
	vec3 lamp = (VIEW_MATRIX * vec4(lamp_position, 1.0)).xyz;
	float mirror = dot(reflect(-VIEW, NORMAL), normalize(lamp - VERTEX));
	float reflection = show_rebate ? 0.23 * smoothstep(0.987, 0.999, mirror) : 0.0;
	ALBEDO = vec3(0.0015 * density);
	SPECULAR = 0.0;
	ROUGHNESS = roughness_range.y;
	float transmission = pow(density, density > 1.0 ? 2.4 : 4.15);
	EMISSION = vec3(transmission * (bounced + backlight) + rebate * 0.55 + reflection);
}
