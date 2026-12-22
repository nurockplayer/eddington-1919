shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled;

uniform sampler2D screen_image : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float animation_seconds = 0.0;
uniform float frozen_seconds = 0.0;
uniform bool reduced_motion = false;
uniform float refraction_pixels : hint_range(0.0, 6.0, 0.1) = 2.8;
uniform float condensation : hint_range(0.0, 1.0, 0.01) = 0.55;

float dew_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1137, 0.1379));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

// xy is the optical surface slope, z is the dim meniscus rim.
vec3 bead(vec2 p, vec2 axes) {
	vec2 q = p / axes;
	float r = length(q);
	float aa = max(fwidth(r), 0.04);
	float body = 1.0 - smoothstep(0.48, 1.0 + aa, r);
	float rim = max(1.0 - abs(r - 0.83) / (0.19 + aa), 0.0);
	return vec3(q * body, rim * max(0.0, -q.y) / (1.0 + 5.0 * aa));
}

void fragment() {
	float clock = reduced_motion ? frozen_seconds : animation_seconds;
	vec2 pane_edge = min(UV, 1.0 - UV);
	float edge = min(pane_edge.x, pane_edge.y);
	float frost = condensation * (1.0 - smoothstep(0.015, 0.18, edge));

	vec2 dew_grid = UV * vec2(58.0, 41.0);
	vec2 dew_cell = floor(dew_grid);
	float dew_seed = dew_hash(dew_cell);
	vec2 dew_point = fract(dew_grid) - mix(vec2(0.24), vec2(0.76),
		vec2(dew_seed, dew_hash(dew_cell + 37.0)));
	vec3 optics = bead(dew_point, vec2(0.075, 0.091) * mix(0.65, 1.5, dew_seed)) *
		step(0.79 - frost * 0.39, dew_seed) * 0.62;

	// Water accelerates down each run and leaves a narrow, tapering tail above the bead.
	vec2 runs = UV * vec2(24.0, 7.0);
	float lane = floor(runs.x);
	float rate = dew_hash(vec2(lane, 13.1));
	float phase = clock * mix(0.15, 0.42, rate) + rate;
	runs.y -= floor(phase) + pow(fract(phase), 1.22);
	vec2 cell = floor(runs);
	float seed = dew_hash(cell + 41.0);
	vec2 drop = fract(runs) - vec2(mix(0.22, 0.78, seed), 0.68);
	drop.x += 0.014 * sin(drop.y * 16.0 + seed * 47.0);
	float present = step(0.56, seed);
	optics += bead(drop, vec2(0.105, 0.050) * mix(0.64, 1.4, seed)) * present;
	float tail = smoothstep(-0.62, -0.04, drop.y) * (1.0 - smoothstep(-0.055, 0.0, drop.y));
	float width = mix(0.019, 0.055, tail);
	float thread = (1.0 - smoothstep(0.0, width + fwidth(drop.x), abs(drop.x))) * tail * present;
	optics.x += drop.x / width * thread * 0.36;
	optics.z += thread * 0.06;

	vec2 pixel = 1.0 / VIEWPORT_SIZE;
	vec2 sample_uv = clamp(SCREEN_UV + optics.xy * pixel * refraction_pixels, pixel, 1.0 - pixel);
	vec3 transmitted = textureLod(screen_image, sample_uv, frost * 2.6).rgb;
	ALBEDO = transmitted * (1.0 - 0.31 * frost) +
		vec3(0.12, 0.15, 0.17) * (0.18 * frost + 0.23 * optics.z);
	ALPHA = 1.0;
}
