shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;

uniform sampler2D bench_view : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D bench_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float pull = 0.0;
uniform vec2 cup_bevel;
uniform float cup_radius;
uniform vec2 lever_head;
uniform vec2 lever_base;
uniform float lever_radius;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 blurred_bench(vec2 uv, vec2 stride, float lod) {
	vec3 bench = vec3(0.0);
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			vec2 offset = vec2(float(x), float(y)) - 1.5;
			vec2 weight = vec2(1.0) + 2.0 * step(abs(offset), vec2(0.5));
			bench += textureLod(bench_view, uv + offset * stride, lod).rgb
				* weight.x * weight.y;
		}
	}
	return bench / 64.0;
}

vec3 light_lever(vec3 surround, vec2 radial, float pixel) {
	vec2 axis = lever_base - lever_head;
	// Continue the arm behind the collar, which is composited over it below.
	float along = clamp(dot(radial - lever_head, axis) / dot(axis, axis), 0.0, 1.0 + 32.0 * pixel / length(axis));
	vec2 crosswise = radial - (lever_head + axis * along);
	float width = lever_radius * mix(0.44, 0.32, min(along, 1.0));
	float feather = 6.0 * pixel;
	float arm_feather = 5.0 * pixel;
	float arm = 1.0 - smoothstep(width - arm_feather, width + arm_feather, length(crosswise));
	vec2 up = normalize(vec2(axis.y, -axis.x));
	float face = smoothstep(-0.45, 0.55, dot(crosswise, up) / width);
	vec3 brass = vec3(0.48, 0.19, 0.038);
	vec3 arm_color = mix(vec3(0.081, 0.035, 0.011), brass, face);
	surround = mix(surround, arm_color, arm);

	float ball_radius = lever_radius - 1.75 * pixel;
	vec2 ball = (radial - lever_head) / ball_radius;
	float z = sqrt(max(0.0, 1.0 - dot(ball, ball)));
	float light = max(0.0, dot(vec3(ball, z), normalize(vec3(-0.47, -0.39, 0.79))));
	vec3 head_color = mix(vec3(0.098, 0.043, 0.014), brass, smoothstep(0.36, 0.96, light));
	vec2 glint = ball - vec2(-0.36, -0.45);
	head_color += vec3(1.75, 1.57, 1.28) * exp(-dot(glint, glint) / 0.021);
	float silhouette = 1.0 - smoothstep(ball_radius - feather, ball_radius + feather, length(radial - lever_head));
	return mix(surround, head_color, silhouette);
}

void fragment() {
	vec2 aspect = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 center = (floor(VIEWPORT_SIZE * 0.5) + vec2(0.5)) / VIEWPORT_SIZE;
	vec2 radial = (SCREEN_UV - center) * aspect;
	float radius = length(radial);
	float final_mix = smoothstep(0.60, 1.0, pull);
	if (final_mix == 1.0 && radius < 0.350) {
		discard;
	}
	vec3 dolly = vec3(0.0);
	if (final_mix < 1.0) {
		// Keep the nearest geometry sharp during the pull into the cup.
		float depth = texture(bench_depth, SCREEN_UV).x;
		vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
		float distance = -view.z / view.w;
		float eye_relief = (1.0 - smoothstep(0.024, 0.043, distance))
			* smoothstep(0.78, 1.0, pull);
		float amount = pull * (1.0 - eye_relief);
		if (amount < 0.001 && final_mix == 0.0) {
			discard;
		}
		float rim = 0.465 * smoothstep(0.70, 1.0, pull);
		vec2 source_uv = SCREEN_UV + normalize(radial) * max(rim - radius, 0.0) / aspect * amount;
		dolly = blurred_bench(source_uv, vec2(4.5 * amount) / VIEWPORT_SIZE, 1.5 * amount)
			* mix(1.0, 0.036, amount);
	}
	ALBEDO = dolly;
	if (final_mix > 0.0 && radius < 0.350) {
		// Bring the view through the aperture back into focus as the cup settles.
		ALBEDO = mix(dolly, textureLod(bench_view, SCREEN_UV, 0.0).rgb, final_mix);
	} else if (final_mix > 0.0) {
		float lamp = smoothstep(0.81, 0.98, dot(normalize(radial), normalize(vec2(-0.92, -0.39))));
		float wall = smoothstep(cup_bevel.x, cup_bevel.y, radius);
		float bevel_distance = (radius - (cup_radius - 0.004)) / 0.006;
		float lip = exp(-bevel_distance * bevel_distance);
		vec3 cup = mix(vec3(0.004), vec3(0.024, 0.022, 0.019), wall)
			+ vec3(0.075, 0.069, 0.059) * lip * lamp;
		float flange = smoothstep(cup_radius - 0.001, cup_radius + 0.005, radius);
		vec3 collar = mix(vec3(0.228, 0.106, 0.028), vec3(0.54, 0.22, 0.048), lamp);
		float edge = 1.0 - smoothstep(cup_radius + 0.023, cup_radius + 0.039, radius);
		// Keep the lamp and in-focus geometry out of the dark, defocused bench image.
		vec2 source_uv = SCREEN_UV + normalize(radial) * max(0.485 - radius, 0.0) / aspect;
		vec3 bench = blurred_bench(source_uv, vec2(24.0) / VIEWPORT_SIZE, 5.0);
		float brightest = max(bench.r, max(bench.g, bench.b));
		vec3 surround = vec3(0.006) + bench * (0.023 / (0.14 + brightest));
		// On the first approach, the rig provides the lever projection at arrival.
		if (lever_radius > 0.0) {
			surround = light_lever(surround, radial, 1.0 / VIEWPORT_SIZE.y);
		}
		ALBEDO = mix(dolly, mix(surround, mix(cup, collar, flange), edge), final_mix);
	}
}
