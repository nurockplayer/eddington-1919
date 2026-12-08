shader_type spatial;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metallic;
uniform float roughness_scale;
uniform vec3 lamp_position;
uniform vec3 lamp_axis;
uniform vec4 lamp_tint : source_color;
uniform float lamp_edge;
uniform float lamp_level = 1.0;

void fragment() {
	ALBEDO = texture(albedo_map, UV).rgb * 0.80;
	METALLIC = metallic;
	ROUGHNESS = texture(roughness_map, UV).g * roughness_scale;

	vec3 point = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_lamp = lamp_position - point;
	vec3 direction = normalize(to_lamp);
	vec3 halfway = normalize(VIEW + mat3(VIEW_MATRIX) * direction);
	float alignment = max(dot(NORMAL, halfway), 0.0);
	float incident = dot(-direction, lamp_axis);
	// The bright edge of the opal liner makes a soft band within the broader return.
	float spill = smoothstep(lamp_edge - 0.08, lamp_edge - 0.035, incident);
	float rim_offset = (incident - (lamp_edge - 0.041)) / 0.011;
	float rim = exp2(-rim_offset * rim_offset);
	float sheen = pow(alignment, 10.0) * (0.03 + 0.12 * spill) + pow(alignment, 4.0) * 0.53 * rim;
	vec3 lacquer = mix(ALBEDO, vec3(0.36), 0.25) * mix(vec3(1.0), lamp_tint.rgb, 0.4);
	EMISSION = lacquer * sheen * lamp_level / dot(to_lamp, to_lamp);
}
