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
	vec2 stain_delta = slab_position.xz - vec2(-0.47, 0.24);
	float ring_distance = length(stain_delta) + 0.0015 * sin(280.0 * stain_delta.x);
	float ring = (1.0 - smoothstep(0.0005, 0.004, abs(ring_distance - 0.043)))
		* (0.69 + 0.31 * sin(39.0 * stain_delta.x + 1.4));
	float edge = smoothstep(0.411, 0.428, slab_position.z)
		* smoothstep(-0.018, -0.002, slab_position.y);
	vec3 scan = texture(wood_color, UV).rgb;
	vec3 stain = mix(vec3(1.0), vec3(0.91, 1.55, 1.38), smoothstep(-0.10, 0.12, slab_position.x));
	ALBEDO = scan * oak_tint * stain * (1.0 + 0.32 * edge)
		* (1.0 - 0.37 * ring);
	// A trace of warm bounce onto the slab under the practical.
	EMISSION = oak_bounce * mix(0.96, 1.04, scan.r);
	NORMAL_MAP = texture(wood_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.38;
	SPECULAR = 0.22;
	ROUGHNESS = mix(0.35, 0.70, clamp(texture(wood_roughness, UV).r + 0.17 * ring - 0.20 * edge, 0.0, 1.0));
}
