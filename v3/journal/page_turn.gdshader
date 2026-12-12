shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D front_ink : source_color, filter_linear;
uniform sampler2D back_ink : source_color, filter_linear;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform bool turning = false;

void vertex() {
	// The leaf keeps its arc length as the tangent rotates along the ruling.
	float u = UV.x;
	float angle = PI * progress;
	float bend = 1.28 * sin(angle);
	float root = angle - 0.5 * bend;
	float tangent = root + bend * u;
	vec2 section = vec2(cos(angle), sin(angle)) * u;
	if (bend > 0.0001) {
		section = vec2(sin(tangent) - sin(root), cos(root) - cos(tangent)) / bend;
	}
	// Keep the curl low over the gutter while the sheet is in motion.
	float lift = turning ? 0.36 : 1.0;
	VERTEX.x = 0.0025 * cos(angle) + 0.187 * section.x;
	VERTEX.y += 0.187 * section.y * lift + (turning ? 0.0015 : 0.0);
	NORMAL = normalize(vec3(-lift * sin(tangent), cos(tangent), 0.0));
}

void fragment() {
	vec3 ink;
	if (FRONT_FACING) {
		ink = texture(front_ink, UV).rgb;
	} else {
		ink = texture(back_ink, vec2(1.0 - UV.x, UV.y)).rgb;
	}
	float gutter = mix(0.66, 1.0, smoothstep(0.0, 0.11, UV.x));
	ALBEDO = ink * vec3(0.465, 0.60, 0.77) * gutter;
	ROUGHNESS = 0.92;
}
