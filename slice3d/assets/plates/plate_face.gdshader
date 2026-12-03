shader_type spatial;

uniform sampler2D negative : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 roughness_range = vec2(0.10, 0.19);
uniform float clearcoat = 0.24;
uniform float backlight = 0.0;
uniform float negative_contrast = 1.0;
uniform vec4 backlight_tint : source_color = vec4(1.0);

void fragment() {
	vec3 field = texture(negative, UV).rgb;
	float polish = 0.5 + 0.5 * sin(UV.x * 54.0 + 1.8 * sin(UV.y * 31.0));
	ALBEDO = field * 0.51;
	ROUGHNESS = mix(roughness_range.x, roughness_range.y, polish);
	CLEARCOAT = clearcoat;
	EMISSION = pow(field, vec3(negative_contrast)) * backlight * backlight_tint.rgb;
}
