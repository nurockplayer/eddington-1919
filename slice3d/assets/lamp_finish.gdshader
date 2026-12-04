shader_type spatial;

uniform vec4 finish : source_color;
uniform float metalness;
uniform vec2 roughness_range = vec2(0.30, 0.55);
uniform bool braid = false;
uniform bool liner = false;
varying vec3 part_position;

void vertex() {
	part_position = VERTEX;
}

void fragment() {
	if (liner) {
		float from_bulb = distance(part_position, vec3(0.0, -0.078, 0.0));
		ALBEDO = finish.rgb * 0.045;
		SPECULAR = 0.0;
		EMISSION = finish.rgb * mix(0.12, 1.25, 1.0 - smoothstep(0.018, 0.065, from_bulb));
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
	}
}
