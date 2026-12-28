shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(0.655, 0.592, 0.533, 1.0);
varying vec3 sole_position;

void vertex() {
	sole_position = VERTEX;
}

void fragment() {
	ALBEDO = tint.rgb * texture(wood, UV).rgb;
	NORMAL_MAP = texture(wood_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.38;
	ROUGHNESS = 0.30;

	// Baked diffuse return from the chart lamp in the starboard aisle.
	// The table and the door pocket occlude it. Keep the direct moon patch.
	vec3 to_lamp = sole_position - vec3(-1.594, 1.515, 0.43);
	float aisle = smoothstep(-0.05, 0.48, sole_position.x)
		* smoothstep(-0.83, -0.30, sole_position.z);
	float bounce = 0.28 * aisle / (1.0 + dot(to_lamp, to_lamp));
	EMISSION = ALBEDO * vec3(1.0, 0.82, 0.66) * bounce;
}
