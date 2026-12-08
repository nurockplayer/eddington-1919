shader_type spatial;

uniform sampler2D wool : source_color, filter_linear_mipmap;
uniform sampler2D wool_normal : hint_normal, filter_linear_mipmap;
varying vec3 suit_tint;

void vertex() {
	suit_tint = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	float coat = step(0.49, UV2.x) * step(UV2.x, 0.51);
	vec3 weave = 0.74 + texture(wool, UV * 2.0).rgb * 0.65;
	ALBEDO = mix(COLOR.rgb, suit_tint * weave, coat);
	NORMAL_MAP = texture(wool_normal, UV * 2.0).rgb;
	NORMAL_MAP_DEPTH = coat * 0.26;
	ROUGHNESS = mix(0.68, 0.96, coat);
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	// The projection cloth wraps the grazing light. A diffuse return from the
	// hall's rear plaster reaches surfaces turned away from the screen.
	float cloth_edge = 0.22 * (1.0 - abs(facing));
	float plaster_return = 0.56 * max(-facing, 0.0);
	DIFFUSE_LIGHT += (max(facing, 0.0) + cloth_edge + plaster_return) * ATTENUATION * LIGHT_COLOR / PI;
}
