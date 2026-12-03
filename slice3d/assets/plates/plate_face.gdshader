shader_type spatial;

uniform sampler2D negative : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 roughness_range = vec2(0.10, 0.19);
uniform float clearcoat = 0.24;
uniform float backlight = 0.0;
uniform float negative_contrast = 0.0;
uniform vec4 backlight_tint : source_color = vec4(1.0);

void fragment() {
	vec3 field = texture(negative, UV).rgb;
	float polish = 0.5 + 0.5 * sin(UV.x * 54.0 + 1.8 * sin(UV.y * 31.0));
	bool against_opal = negative_contrast > 0.0 && backlight > 0.0;
	ALBEDO = field * (against_opal ? 0.075 : 0.51);
	ROUGHNESS = mix(roughness_range.x, roughness_range.y, polish);
	CLEARCOAT = against_opal ? 0.09 : clearcoat;
	float emulsion = sin(dot(UV, vec2(217.0, 113.0))) * sin(dot(UV, vec2(-137.0, 281.0)));
	// The clear field in the generated negative has density code 213.
	vec3 transmission = against_opal ? pow(field / (213.0 / 255.0), vec3(negative_contrast)) : field;
	transmission *= 1.0 + 0.022 * emulsion;
	EMISSION = transmission * backlight * backlight_tint.rgb;
}
