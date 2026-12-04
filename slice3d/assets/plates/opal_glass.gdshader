shader_type spatial;

uniform vec4 glass_tint : source_color = vec4(0.73, 0.69, 0.61, 1.0);
uniform vec4 scattered_light : source_color = vec4(0.75, 0.61, 0.47, 1.0);
uniform bool inset_light_box = false;
varying vec3 glass_position;

void vertex() {
	glass_position = VERTEX;
}

void fragment() {
	if (inset_light_box) {
		float rim = max(abs(glass_position.x), abs(glass_position.z));
		float edge_light = smoothstep(0.079, 0.0805, rim);
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		EMISSION = vec3(0.93, 0.98, 1.0) * mix(0.38, 3.36, edge_light);
	} else {
		ALBEDO = glass_tint.rgb;
		ROUGHNESS = 0.36;
		EMISSION = scattered_light.rgb * 0.38;
	}
}
