shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform int metal_preset : hint_enum("black_japanned_iron", "lacquered_brass", "silvered_scale") = 0;
// Linear authored UV masks: R exposed edges / handled crests, G tarnish,
// B filled engravings, A local roughness. Use a scanned material in production.
uniform sampler2D finish_map : hint_default_black, filter_linear_mipmap, repeat_disable;

float enamel_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 edge = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 n = fract(sin(vec4(dot(cell, vec2(27.21, 89.13))) +
		vec4(0.0, 27.21, 89.13, 116.34)) * 43758.55);
	return mix(mix(n.x, n.y, edge.x), mix(n.z, n.w, edge.x), edge.y);
}

void fragment() {
	vec4 wear = texture(finish_map, UV);
	float rough = (wear.a - 0.5) * 0.1;
	if (metal_preset == 0) {
		vec2 pos = UV * vec2(192.0, 112.0);
		float grain = enamel_noise(pos);
		vec2 slope = vec2(enamel_noise(pos + vec2(0.21, 0.0)),
			enamel_noise(pos + vec2(0.0, 0.21))) - vec2(grain);
		float detail = (1.0 - smoothstep(0.30, 1.1, length(fwidth(pos)))) * (1.0 - wear.r);
		NORMAL_MAP = vec3(vec2(0.5) + slope * 0.12 * detail, 1.0);
		ALBEDO = mix(vec3(0.019, 0.019, 0.021), vec3(0.27, 0.275, 0.265), wear.r);
		METALLIC = wear.r;
		ROUGHNESS = clamp(0.375 + rough + (grain - 0.5) * detail * 0.052, 0.30, 0.45);
	} else if (metal_preset == 1) {
		// Linear values for the bench's sRGB (190, 150, 85) brass.
		vec3 brass = vec3(0.514918, 0.304987, 0.090842);
		ALBEDO = brass * (1.0 + 0.16 * wear.r - 0.47 * wear.g);
		METALLIC = 1.0;
		ROUGHNESS = clamp(0.42 + rough - wear.r * 0.09 + wear.g * 0.08, 0.30, 0.55);
	} else {
		ALBEDO = mix(vec3(0.63, 0.625, 0.593), vec3(0.010, 0.011, 0.011), wear.b);
		METALLIC = 1.0 - wear.b;
		ROUGHNESS = 0.60 + rough + 0.14 * wear.b;
	}
}
