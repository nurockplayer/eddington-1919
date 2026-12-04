shader_type spatial;

uniform vec4 glass_tint : source_color = vec4(0.73, 0.69, 0.61, 1.0);
uniform vec4 scattered_light : source_color = vec4(0.75, 0.61, 0.47, 1.0);
uniform bool stage = false;
uniform bool lit = false;
uniform vec3 lamp_position;
uniform float interaction_glint = 0.0;
varying vec3 glass_position;

void vertex() {
	glass_position = VERTEX;
}

void fragment() {
	if (stage && lit) {
		float rim = max(abs(glass_position.x), abs(glass_position.z));
		float edge_light = smoothstep(0.079, 0.081, rim);
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		EMISSION = vec3(0.93, 0.98, 1.0) * mix(0.38, 3.36, edge_light);
	} else if (stage) {
		vec3 lamp = (VIEW_MATRIX * vec4(lamp_position, 1.0)).xyz - VERTEX;
		float diffuse = 0.44 * pow(0.223 / length(lamp), 1.5);
		float mirror = dot(reflect(-VIEW, NORMAL), normalize(lamp));
		float reflection = 0.12 * smoothstep(0.974, 0.998, mirror);
		ALBEDO = vec3(0.008, 0.005, 0.002);
		SPECULAR = 0.0;
		ROUGHNESS = 0.40;
		EMISSION = vec3(1.0, 0.70, 0.33) * (diffuse + reflection + 0.08 * interaction_glint);
	} else {
		ALBEDO = glass_tint.rgb;
		ROUGHNESS = 0.36;
		EMISSION = scattered_light.rgb * 0.38;
	}
}
