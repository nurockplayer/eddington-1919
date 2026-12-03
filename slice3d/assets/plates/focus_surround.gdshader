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
	vec2 center = vec2(0.5, 0.46);
	vec2 radial = (SCREEN_UV - center) * aspect;
	float radius = length(radial);
	// Keep the nearest geometry sharp as the camera reaches the glass and brass lip.
	float depth = texture(bench_depth, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float eye_relief = (1.0 - smoothstep(0.024, 0.043, -view.z / view.w))
		* smoothstep(0.78, 1.0, pull);
	float amount = pull * (1.0 - eye_relief);
	if (amount < 0.001) {
		discard;
	}
	// Sample beyond the lip near the boundary so the bright glass does not bleed into the bench.
	float rim = 0.465 * smoothstep(0.70, 1.0, pull);
	vec2 source_uv = SCREEN_UV + normalize(radial) * max(rim - radius, 0.0) / aspect;
	vec3 bench = textureLod(bench_view, mix(SCREEN_UV, source_uv, amount), 4.0 * amount).rgb;
	ALBEDO = bench * mix(1.0, 0.038, amount);
}
