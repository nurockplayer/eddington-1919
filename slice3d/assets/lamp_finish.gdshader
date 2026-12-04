shader_type spatial;

uniform vec4 finish : source_color;
uniform float metalness;
uniform vec2 roughness_range = vec2(0.30, 0.55);
uniform bool braid = false;
uniform bool liner = false;
uniform bool bulb = false;
varying vec3 part_position;

void vertex() {
	part_position = VERTEX;
}

void fragment() {
	if (bulb) {
		float core = pow(max(dot(NORMAL, VIEW), 0.0), 2.2);
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		EMISSION = vec3(1.0, 0.80, 0.52) * mix(2.8, 16.0, core);
	} else if (liner) {
		float radius = length(part_position.xz);
		float wash = 1.0 - smoothstep(0.010, 0.102, radius);
		float halo = exp(-pow(radius / 0.034, 2.0));
		ALBEDO = finish.rgb * 0.020;
		SPECULAR = 0.0;
		EMISSION = finish.rgb * (0.22 + 0.55 * wash * wash + 2.55 * halo);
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
