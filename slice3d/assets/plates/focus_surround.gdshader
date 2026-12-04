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
	vec2 center = (floor(VIEWPORT_SIZE * 0.5) + vec2(0.5)) / VIEWPORT_SIZE;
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
	if (pull >= 0.999 && radius >= 0.350 && radius < 0.438) {
		float lamp = smoothstep(0.23, 1.0, dot(normalize(radial), normalize(vec2(-1.0, 0.10))));
		float bevel = 0.80 + 0.20 * (1.0 - smoothstep(0.005, 0.029, abs(radius - 0.413)));
		float cup = smoothstep(0.358, 0.384, radius);
		ALBEDO = mix(vec3(0.008, 0.006, 0.004),
			mix(vec3(0.051, 0.030, 0.015), vec3(0.54, 0.22, 0.048), lamp * bevel), cup);
	} else if (amount < 0.001) {
		discard;
	} else {
		// Keep the thumb rest and diagonal arm readable at the edge of the bench.
		vec2 lever = radial - vec2(-0.55, 0.32);
		lever.y += 0.48 * lever.x;
		float thumb = 1.0 - smoothstep(0.45, 1.0, length(lever / vec2(0.22, 0.10)));
		thumb *= smoothstep(0.78, 1.0, pull);
		// Sample beyond the lip near the boundary so the bright glass does not bleed into the bench.
		float rim = 0.465 * smoothstep(0.70, 1.0, pull);
		vec2 source_uv = SCREEN_UV + normalize(radial) * max(rim - radius, 0.0) / aspect;
		source_uv = mix(SCREEN_UV, source_uv, amount);
		float blur = amount * mix(1.0, 0.25, thumb);
		vec2 stride = vec2(4.5 * blur) / VIEWPORT_SIZE;
		vec3 bench = vec3(0.0);
		// Blur nearby samples at low LOD to keep the silhouette smooth at native resolution.
		for (int y = 0; y < 4; y++) {
			for (int x = 0; x < 4; x++) {
				vec2 offset = vec2(float(x), float(y)) - 1.5;
				vec2 weight = vec2(1.0) + 2.0 * step(abs(offset), vec2(0.5));
				bench += textureLod(bench_view, source_uv + offset * stride, 1.5 * blur).rgb
					* weight.x * weight.y;
			}
		}
		ALBEDO = (bench / 64.0) * mix(1.0, 0.036, amount * (1.0 - 0.24 * thumb));
	}
}
