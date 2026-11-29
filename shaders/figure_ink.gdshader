shader_type spatial;

uniform sampler2D strokes : filter_linear_mipmap, repeat_disable;
uniform vec3 stock : source_color;
uniform float roughness;
uniform float paper_reserve;
uniform bool skin;

void fragment() {
	vec2 mark = texture(strokes, UV).rg;
	bool printed = !skin || mark.g > 0.5;
	// The faired head keeps its original skin tone and roughness.
	ALBEDO = printed ? stock * 0.16 : stock;
	ROUGHNESS = printed ? 29.0 / 127.0 : roughness;
	EMISSION = printed ? vec3(mix(paper_reserve, 0.008, mark.r)) : vec3(0.0);
}
