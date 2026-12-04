shader_type spatial;

uniform vec4 glass_tint : source_color = vec4(0.73, 0.69, 0.61, 1.0);
uniform vec4 scattered_light : source_color = vec4(0.75, 0.61, 0.47, 1.0);

void fragment() {
	ALBEDO = glass_tint.rgb;
	ROUGHNESS = 0.36;
	EMISSION = scattered_light.rgb * 0.38;
}
