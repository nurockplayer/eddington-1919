shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_tint : source_color;
uniform vec4 recess_tint : source_color;
uniform vec4 worn_tint : source_color;
uniform float metallic_level;
uniform vec2 roughness_range;
uniform float chipped_edges;
uniform float bump_strength;
uniform float detent_glint = 0.0;
uniform float interaction_glint = 0.0;
uniform sampler2D wear_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D peel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D engraving : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	float wear = texture(wear_map, UV2).r;
	float touched = COLOR.g;
	float chips = chipped_edges * COLOR.r * smoothstep(0.55, 0.73, wear);
	float polish = clamp(touched * 0.72 + wear * 0.28, 0.0, 1.0);
	vec3 metal = mix(recess_tint.rgb, base_tint.rgb, smoothstep(0.15, 0.67, wear + touched * 0.32));
	metal = mix(metal, worn_tint.rgb, max(chips, touched * smoothstep(0.43, 0.80, wear)));

	float fill = 1.0 - texture(engraving, UV).r;
	ALBEDO = mix(metal, vec3(0.009, 0.007, 0.005), fill);
	METALLIC = metallic_level * (1.0 - fill);
	ROUGHNESS = mix(mix(roughness_range.y, roughness_range.x, polish), 0.72, fill);
	NORMAL_MAP = texture(peel_normal, UV2 * 9.0).rgb;
	NORMAL_MAP_DEPTH = bump_strength;
	float bevel = 0.36 + 0.64 * (1.0 - abs(dot(NORMAL, VIEW)));
	ROUGHNESS *= 1.0 - 0.22 * interaction_glint;
	EMISSION = detent_glint * polish * vec3(0.16, 0.08, 0.025)
		+ interaction_glint * bevel * polish * vec3(0.37, 0.18, 0.055);
}
