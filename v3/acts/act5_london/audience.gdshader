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
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	// Leave a dim diffuse return in the shadows. Direct light falls on the screen side.
	DIFFUSE_LIGHT += mix(0.48, 1.0, facing) * ATTENUATION * LIGHT_COLOR / PI;
}
