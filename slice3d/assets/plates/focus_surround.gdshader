shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;

uniform sampler2D bench_view : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D bench_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float pull = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 aspect = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 center = vec2(0.5);
	vec2 radial = (SCREEN_UV - center) * aspect;
	float radius = length(radial);
	// Keep the nearest geometry sharp as the camera reaches the glass and brass lip.
	float depth = texture(bench_depth, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float distance = -view.z / view.w;
	float eye_relief = (1.0 - smoothstep(0.024, 0.043, distance))
		* smoothstep(0.78, 1.0, pull);
	float amount = pull * (1.0 - eye_relief);
	// Keep the apparent lip coaxial with the optical field once the pull has settled.
	if (pull >= 0.999 && radius > 0.350 && radius < 0.438) {
		float lamp = smoothstep(0.23, 1.0, dot(normalize(radial), normalize(vec2(-1.0, 0.10))));
		float bevel = 0.80 + 0.20 * (1.0 - smoothstep(0.005, 0.029, abs(radius - 0.413)));
		float cup = smoothstep(0.358, 0.384, radius);
		ALBEDO = mix(vec3(0.008, 0.006, 0.004),
			mix(vec3(0.051, 0.030, 0.015), vec3(0.54, 0.22, 0.048), lamp * bevel), cup);
	} else if (amount < 0.001) {
		discard;
	} else {
		// Preserve the thumb rest at the edge of the darkened bench view.
		float thumb = 1.0 - smoothstep(0.018, 0.062, length(radial - vec2(-0.642, 0.363)));
		amount *= 1.0 - 0.24 * thumb * smoothstep(0.78, 1.0, pull);
		// Sample beyond the lip near the boundary so the bright glass does not bleed into the bench.
		float rim = 0.465 * smoothstep(0.70, 1.0, pull);
		vec2 source_uv = SCREEN_UV + normalize(radial) * max(rim - radius, 0.0) / aspect;
		vec3 bench = textureLod(bench_view, mix(SCREEN_UV, source_uv, amount), 4.0 * amount).rgb;
		ALBEDO = bench * mix(1.0, 0.036, amount);
	}
}
