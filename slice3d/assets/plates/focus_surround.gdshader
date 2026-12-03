shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;

uniform sampler2D bench_view : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D bench_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float pull = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	// Keep the nearest geometry sharp as the camera reaches the glass and brass lip.
	float depth = texture(bench_depth, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float eye_relief = (1.0 - smoothstep(0.024, 0.043, -view.z / view.w))
		* smoothstep(0.78, 1.0, pull);
	float amount = pull * (1.0 - eye_relief);
	if (amount < 0.001) {
		discard;
	}
	vec3 bench = textureLod(bench_view, SCREEN_UV, 4.0 * amount).rgb;
	ALBEDO = bench * mix(1.0, 0.038, amount);
}
