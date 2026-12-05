shader_type spatial;

uniform vec4 finish : source_color;
uniform float metalness;
uniform vec2 roughness_range = vec2(0.30, 0.55);
uniform bool braid = false;
uniform bool liner = false;
uniform bool bulb = false;
uniform bool chipped_rim = false;
uniform vec3 bulb_position;
uniform float emission_scale = 1.0;

varying vec3 part_position;

void vertex() {
	part_position = VERTEX;
}

void fragment() {
	if (bulb) {
		float core = pow(max(dot(NORMAL, VIEW), 0.0), 2.2);
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		EMISSION = vec3(1.0, 0.80, 0.52) * mix(2.8, 16.0, core) * emission_scale;
	} else if (liner) {
		// Foreshorten the pool with the visible bulb so its soft light stays in the shade.
		mat4 shade_view = VIEW_MATRIX * MODEL_MATRIX;
		vec3 source = (shade_view * vec4(bulb_position, 1.0)).xyz;
		vec3 bulb_axis = (shade_view * vec4(0.012, 0.0, 0.0, 0.0)).xyz;
		vec3 left = source - bulb_axis;
		vec3 right = source + bulb_axis;
		float bulb_width = length(left.xy / left.z - right.xy / right.z);
		float distance_d = length(VERTEX.xy / VERTEX.z - source.xy / source.z) / bulb_width;
		float halo = 1.0 - smoothstep(0.45, 1.12, distance_d);
		float wash = 1.0 - smoothstep(0.55, 2.2, distance_d);
		ALBEDO = finish.rgb * 0.020;
		SPECULAR = 0.0;
		EMISSION = finish.rgb * (0.31 + 0.16 * wash + 3.05 * halo) * emission_scale;
		ROUGHNESS = 0.74;
	} else {
		float wear = 0.5;
		if (braid) {
			float warp = sin(TAU * (4.0 * UV.x + 66.0 * UV.y));
			float weft = sin(TAU * (4.0 * UV.x - 66.0 * UV.y));
			wear = 0.5 + 0.45 * warp * weft;
		}
		ALBEDO = finish.rgb * mix(0.68, 1.18, wear);
		METALLIC = metalness;
		ROUGHNESS = mix(roughness_range.x, roughness_range.y, wear);
		if (chipped_rim) {
			float angle = atan(part_position.z, part_position.x);
			float depth = (part_position.y + 0.105) / 0.008;
			vec3 along = (vec3(angle) - vec3(-2.58, -1.73, -0.84))
				/ vec3(0.040, 0.032, 0.036);
			vec3 side = abs(along + depth * vec3(0.52, -0.76, 0.22));
			// Each broken edge has its own staggered peaks and tapers into the enamel.
			vec3 teeth = abs(fract(along * vec3(1.12, 1.41, 0.91)
				+ vec3(0.18, 0.51, 0.84)) - 0.5);
			vec3 reach = vec3(0.59, 0.48, 0.53) - teeth * vec3(0.39, 0.34, 0.42)
				- side * side * vec3(0.23, 0.16, 0.28);
			vec3 cuts = (1.0 - smoothstep(vec3(0.85), vec3(1.03), side))
				* (1.0 - smoothstep(reach - 0.04, reach + 0.04, vec3(depth)));
			float chip = max(cuts.x, max(cuts.y, cuts.z));
			ALBEDO = mix(ALBEDO, vec3(0.024, 0.023, 0.021), chip);
			ROUGHNESS = mix(ROUGHNESS, 0.83, chip);
			SPECULAR = mix(0.5, 0.07, chip);
		}
	}
}
