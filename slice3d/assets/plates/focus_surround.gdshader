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

vec3 light_lever(vec3 surround, vec2 radial, float pixel) {
	vec2 axis = lever_base - lever_head;
	float along = clamp(dot(radial - lever_head, axis) / dot(axis, axis), 0.0, 1.0);
	vec2 crosswise = radial - (lever_head + axis * along);
	float width = lever_radius * mix(0.49, 0.34, along);
	float arm = 1.0 - smoothstep(width - pixel, width + pixel, length(crosswise));
	float bevel = 1.0 - smoothstep(0.45, 1.0, length(crosswise) / width);
	surround = mix(surround, mix(vec3(0.081, 0.047, 0.031),
		vec3(0.150, 0.096, 0.052), bevel), arm);

	vec2 ball = (radial - lever_head) / lever_radius;
	float z = sqrt(max(0.0, 1.0 - dot(ball, ball)));
	float light = max(0.0, dot(vec3(ball, z), normalize(vec3(-0.47, -0.39, 0.79))));
	vec3 brass = mix(vec3(0.091, 0.046, 0.023), vec3(0.42, 0.30, 0.18), light * light);
	float silhouette = 1.0 - smoothstep(1.0 - pixel / lever_radius, 1.0 + pixel / lever_radius, length(ball));
	return mix(surround, brass, silhouette);
}

void fragment() {
	vec2 aspect = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 center = (floor(VIEWPORT_SIZE * 0.5) + vec2(0.5)) / VIEWPORT_SIZE;
	vec2 radial = (SCREEN_UV - center) * aspect;
	float radius = length(radial);
	// Keep the nearest geometry sharp during the pull into the cup.
	float depth = texture(bench_depth, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float distance = -view.z / view.w;
	float eye_relief = (1.0 - smoothstep(0.024, 0.043, distance))
		* smoothstep(0.78, 1.0, pull);
	float amount = pull * (1.0 - eye_relief);
	bool at_eye = pull >= 0.999;
	if ((at_eye && radius < 0.350) || (!at_eye && amount < 0.001)) {
		discard;
	}
	float rim = 0.465 * smoothstep(0.70, 1.0, pull);
	vec2 source_uv = SCREEN_UV + normalize(radial) * max(rim - radius, 0.0) / aspect;
	source_uv = mix(SCREEN_UV, source_uv, at_eye ? 1.0 : amount);
	float blur = at_eye ? 1.8 : amount;
	vec2 stride = vec2(4.5 * blur) / VIEWPORT_SIZE;
	vec3 bench = vec3(0.0);
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			vec2 offset = vec2(float(x), float(y)) - 1.5;
			vec2 weight = vec2(1.0) + 2.0 * step(abs(offset), vec2(0.5));
			bench += textureLod(bench_view, source_uv + offset * stride, 1.5 * blur).rgb
				* weight.x * weight.y;
		}
	}
	bench /= 64.0;
	if (at_eye) {
		float peak = max(bench.r, max(bench.g, bench.b));
		bench *= 0.019 / (0.30 + peak);
		bench = light_lever(bench, radial, 1.0 / VIEWPORT_SIZE.y);
		float lamp = smoothstep(0.81, 0.98, dot(normalize(radial), normalize(vec2(-0.92, -0.39))));
		float wall = smoothstep(cup_bevel.x, cup_bevel.y, radius);
		float bevel_distance = (radius - (cup_radius - 0.004)) / 0.006;
		float lip = exp(-bevel_distance * bevel_distance);
		vec3 cup = mix(vec3(0.004), vec3(0.024, 0.022, 0.019), wall)
			+ vec3(0.075, 0.069, 0.059) * lip * lamp;
		float flange = smoothstep(cup_radius - 0.001, cup_radius + 0.005, radius);
		vec3 collar = mix(vec3(0.228, 0.106, 0.028), vec3(0.54, 0.22, 0.048), lamp);
		float edge = 1.0 - smoothstep(cup_radius + 0.023, cup_radius + 0.039, radius);
		ALBEDO = mix(bench, mix(cup, collar, flange), edge);
	} else {
		ALBEDO = bench * mix(1.0, 0.036, amount);
	}
}
