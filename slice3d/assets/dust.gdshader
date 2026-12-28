shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

varying float opacity;

float seed(float index) {
	return fract(sin(index * 123.456) * 43758.5453);
}

void vertex() {
	// The MultiMesh is in the key's space, pointing down local -Z.
	float id = float(INSTANCE_ID) + 1.0;
	float phase = seed(id + 3.0) * TAU;
	float depth = mix(0.025, 0.34, seed(id + 7.0)) + 0.009 * sin(TIME * 0.44 + phase);
	float azimuth = phase + 0.12 * sin(TIME * 0.48 + phase);
	float radius = (0.16 + 0.45 * sqrt(seed(id + 14.0))) * depth;
	vec3 mote = vec3(radius * cos(azimuth), radius * sin(azimuth), -depth);

	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(mote, 1.0);
	clip.xy += VERTEX.xy * (3.0 / VIEWPORT_SIZE) * clip.w;
	POSITION = clip;
	opacity = 0.10 + 0.13 * seed(id + 29.0);
}

void fragment() {
	ALBEDO = vec3(0.72, 0.48, 0.25);
	ALPHA = opacity * (1.0 - smoothstep(0.16, 0.50, length(UV - 0.5)));
}
