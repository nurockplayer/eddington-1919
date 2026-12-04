shader_type spatial;

uniform sampler2D negative : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 roughness_range = vec2(0.10, 0.19);
uniform float clearcoat = 0.24;
uniform float backlight = 0.0;
uniform bool show_rebate = true;
uniform vec3 lamp_position;

void fragment() {
	// Code 213 in the generated negative decodes to 0.6654 in linear light.
	float density = texture(negative, UV).r / 0.6654;
	vec2 distance_to_edge = (0.5 - abs(UV - 0.5)) / vec2(0.022, 0.035);
	float rebate = show_rebate ? 1.0 - smoothstep(0.90, 1.10,
		min(distance_to_edge.x, distance_to_edge.y)) : 0.0;
	float bounced = 0.85 + 0.36 * UV.x + 0.09 * UV.y;
	vec3 lamp = (VIEW_MATRIX * vec4(lamp_position, 1.0)).xyz;
	float mirror = dot(reflect(-VIEW, NORMAL), normalize(lamp - VERTEX));
	float reflection = show_rebate ? 0.23 * smoothstep(0.975, 0.998, mirror) : 0.0;
	ALBEDO = vec3(0.008 * density);
	SPECULAR = 0.0;
	ROUGHNESS = roughness_range.y;
	CLEARCOAT = clearcoat * 0.12;
	EMISSION = vec3(pow(density, 4.0) * (bounced + backlight) + rebate * 0.55 + reflection);
}
