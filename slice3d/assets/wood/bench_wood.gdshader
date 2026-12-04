shader_type spatial;

uniform sampler2D wood_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wood_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wood_roughness : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 oak_tint = vec3(0.37, 0.27, 0.20);
uniform vec3 oak_bounce = vec3(0.0);
varying vec3 slab_position;

void vertex() {
	slab_position = VERTEX;
}

void fragment() {
	vec2 stain_delta = (slab_position.xz - vec2(-0.024, 0.273)) * vec2(1.0, 0.56);
	float ring_distance = length(stain_delta) + 0.0008 * sin(230.0 * stain_delta.x + 80.0 * stain_delta.y);
	float ring = (1.0 - smoothstep(0.0009, 0.0032, abs(ring_distance - 0.032)))
		* (0.86 + 0.14 * sin(86.0 * stain_delta.x - 34.0 * stain_delta.y));
	float edge = smoothstep(0.411, 0.428, slab_position.z)
		* smoothstep(-0.018, -0.002, slab_position.y);
	vec3 scan = texture(wood_color, UV).rgb;
	vec3 stain = mix(vec3(1.0), vec3(0.96, 1.38, 1.31), smoothstep(-0.10, 0.12, slab_position.x));
	float polish = 1.0 + 0.29 * exp(-pow((slab_position.x + 0.060) / 0.062, 2.0));
	float falloff = 1.0 - smoothstep(0.12, 0.40, slab_position.x);
	ALBEDO = scan * oak_tint * stain * polish * (0.23 + 0.77 * falloff) * (1.0 + 0.32 * edge)
		* (1.0 - 0.23 * ring);
	// A trace of warm bounce onto the slab under the practical.
	EMISSION = oak_bounce * falloff * mix(0.96, 1.04, scan.r);
	NORMAL_MAP = texture(wood_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.38;
	SPECULAR = 0.22;
	ROUGHNESS = mix(0.35, 0.70, clamp(texture(wood_roughness, UV).r + 0.17 * ring - 0.20 * edge, 0.0, 1.0));
}
