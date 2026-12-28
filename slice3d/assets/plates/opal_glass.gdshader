shader_type spatial;

uniform vec4 glass_tint : source_color = vec4(0.73, 0.69, 0.61, 1.0);
uniform vec4 scattered_light : source_color = vec4(0.75, 0.61, 0.47, 1.0);
uniform bool stage = false;
uniform bool lit = false;
uniform vec3 lamp_position;
uniform float interaction_glint = 0.0;
uniform bool suppress_reflection = false;
varying vec3 glass_position;
varying vec3 glass_normal;

void vertex() {
	glass_position = VERTEX;
	glass_normal = NORMAL;
}

void fragment() {
	if (stage && lit && glass_normal.y < 0.95) {
		ALBEDO = vec3(0.016, 0.015, 0.013);
		METALLIC = 0.35;
		SPECULAR = 0.14;
		ROUGHNESS = 0.77;
		EMISSION = vec3(0.018, 0.018, 0.017);
	} else if (stage && lit) {
		float rim = max(abs(glass_position.x), abs(glass_position.z));
		float edge_light = smoothstep(0.079, 0.081, rim);
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		EMISSION = vec3(0.93, 0.98, 1.0) * mix(0.38, 3.36, edge_light);
	} else if (stage) {
		vec3 lamp = (VIEW_MATRIX * vec4(lamp_position, 1.0)).xyz - VERTEX;
		float diffuse = 0.402 * pow(0.223 / length(lamp), 1.5);
		vec2 shade_image = (glass_position.xz - vec2(-0.012, -0.043)) / vec2(0.074, 0.077);
		float reflection = suppress_reflection ? 0.0
			: 0.135 * (1.0 - smoothstep(0.30, 1.0, length(shade_image)));
		float edge = 1.0 - smoothstep(0.00055, 0.00125, glass_position.y);
		float glint = 1.0 - smoothstep(0.001, 0.011, abs(glass_position.x + 0.047));
		ALBEDO = vec3(0.008, 0.005, 0.002);
		SPECULAR = 0.0;
		ROUGHNESS = 0.40;
		EMISSION = mix(vec3(1.0, 0.70, 0.33) * (diffuse + reflection + 0.08 * interaction_glint),
			vec3(0.030, 0.044, 0.026) * (1.0 + 0.65 * glint), edge);
	} else {
		ALBEDO = glass_tint.rgb;
		ROUGHNESS = 0.36;
		EMISSION = scattered_light.rgb * 0.38;
	}
}
