shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;

uniform sampler2D bench_view : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float pull = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 aspect = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 center = vec2(0.5, 0.46);
	vec2 radial = (SCREEN_UV - center) * aspect;
	float radius = length(radial);
	// The lamp-lit brass lip and the glass stay in focus at the end of the pull.
	float rim = 0.445 * smoothstep(0.70, 1.0, pull);
	if (radius < rim) {
		discard;
	}
	// Sample beyond the lip near the boundary so the bright glass does not bleed into the bench.
	vec2 source_uv = SCREEN_UV + normalize(radial) * max(rim + 0.018 - radius, 0.0) / aspect;
	vec3 bench = textureLod(bench_view, source_uv, 3.6 * pull).rgb;
	ALBEDO = bench * mix(1.0, 0.050, pull);
}
