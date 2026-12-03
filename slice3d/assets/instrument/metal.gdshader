shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_tint : source_color;
uniform vec4 recess_tint : source_color;
uniform vec4 worn_tint : source_color;
uniform float metallic_level;
uniform vec2 roughness_range;
uniform float chipped_edges;
uniform float bench_reflection;
uniform bool optical_glass;
uniform bool knurled;
uniform bool slotted;
uniform bool turning_marks;
uniform float black_fill;
uniform float detent_glint = 0.0;
uniform float interaction_glint = 0.0;
uniform sampler2D wear_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D peel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D engraving : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D knurl_map : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 part_position;
varying vec3 part_normal;

void vertex() {
	part_position = VERTEX;
	part_normal = NORMAL;
}

void fragment() {
	vec2 grain_uv = UV2 * 8.0;
	float grain = texture(wear_map, grain_uv).r;
	float polish = clamp(COLOR.g * 0.74 + grain * 0.26, 0.0, 1.0);
	float chips = chipped_edges * COLOR.r * smoothstep(0.71, 0.86, texture(wear_map, UV2 * 2.5).r);
	vec3 metal = mix(base_tint.rgb * mix(0.94, 1.06, grain), worn_tint.rgb, chips);
	float fill = max(black_fill, 1.0 - texture(engraving, UV).r);
	vec3 micro = texture(peel_normal, grain_uv).rgb;
	float relief = 0.13;
	if (knurled) {
		// Each repeat is 2.2 mm across and contains two 1.1 mm diamond rows.
		vec4 knurl = texture(knurl_map, UV2 * (0.12 / 0.0022));
		micro = knurl.rgb;
		relief = 0.67;
		metal *= mix(0.57, 1.19, knurl.a);
		polish = mix(polish, 1.0, knurl.a * 0.50);
	}
	if (slotted && part_normal.x > 0.95 && part_position.x > 0.0011) {
		float edge = max(fwidth(part_position.z), 0.00002);
		fill = max(fill, 1.0 - smoothstep(0.00031 - edge, 0.00031 + edge, abs(part_position.z)));
	}
	if (turning_marks) {
		float axis = abs(part_normal.x) > 0.65 ? length(part_position.yz) : part_position.x;
		float grooves = axis * 4600.0;
		float visible = 1.0 - smoothstep(0.15, 0.5, fwidth(grooves));
		polish = clamp(polish + 0.18 * visible * sin(grooves * TAU), 0.0, 1.0);
	}
	if (optical_glass) {
		float glass_wear = texture(wear_map, UV2).r;
		metal = mix(recess_tint.rgb, base_tint.rgb, smoothstep(0.15, 0.67, glass_wear + COLOR.g * 0.32));
		metal = mix(metal, worn_tint.rgb, COLOR.g * smoothstep(0.43, 0.80, glass_wear));
		relief = 0.0;
	}

	ALBEDO = mix(metal, vec3(0.0097, 0.0091, 0.0080), fill);
	METALLIC = metallic_level * (1.0 - fill);
	ROUGHNESS = mix(mix(roughness_range.y, roughness_range.x, polish), 0.72, fill);
	NORMAL_MAP = micro;
	NORMAL_MAP_DEPTH = relief;

	// Low-order reflection of the warm bench and lamp, baked into the metal
	// rather than adding a light or a probe to the bench.
	vec3 world_normal = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 world_reflection = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float facing = max(dot(world_normal, vec3(-0.31, 0.67, 0.67)), 0.0);
	float sheen = pow(max(dot(world_reflection, vec3(-0.56, 0.73, 0.39)), 0.0), 11.0);
	vec3 reflection_tint = mix(metal * vec3(1.0, 0.83, 0.64), base_tint.rgb, 0.90 * chipped_edges);
	float broad = 0.14 + 0.57 * facing + (0.28 + 0.25 * polish) * sheen;
	vec3 reflected = reflection_tint * bench_reflection * broad * (1.0 - fill);
	float bevel = 0.36 + 0.64 * (1.0 - abs(dot(NORMAL, VIEW)));
	ROUGHNESS *= 1.0 - 0.22 * interaction_glint;
	EMISSION = reflected + detent_glint * polish * vec3(0.12, 0.06, 0.019)
		+ interaction_glint * bevel * polish * vec3(0.28, 0.13, 0.040);
}
