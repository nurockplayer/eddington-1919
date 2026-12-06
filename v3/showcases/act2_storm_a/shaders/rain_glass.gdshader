shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform sampler2D scene_color : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float storm_time;
uniform float gust;
uniform float flash;
uniform float pane_seed;

float random(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Returns the water's signed horizontal meniscus and the trail/bead thickness.
vec2 rivulets(vec2 uv, float columns, float seed) {
	vec2 p = uv * vec2(columns, columns * 0.52);
	p.x += p.y * (0.047 + gust * 0.13);
	float column = floor(p.x);
	float variation = random(vec2(column, seed));
	p.y -= storm_time * mix(0.48, 1.77, variation) + variation * 13.0;
	float row = floor(p.y);
	float drop = random(vec2(column + seed, row));
	vec2 local = fract(p);
	float path = mix(0.20, 0.80, variation) + 0.10 * sin(local.y * 5.0 + row * 0.17);
	float dx = local.x - path;
	float dy = local.y - mix(0.60, 0.83, drop);
	float bead = 1.0 - smoothstep(0.36, 1.0, length(vec2(dx * 9.3, dy * 11.0)));
	float tail = (1.0 - smoothstep(0.014, 0.062, abs(dx))) *
		smoothstep(-0.63, -0.11, dy) * (1.0 - smoothstep(-0.08, 0.01, dy));
	float film = (tail * 0.43 + bead) * smoothstep(0.16, 0.72, drop);
	return vec2(film * clamp(dx * 13.0, -1.0, 1.0), film);
}

void fragment() {
	vec2 center = UV * 2.0 - 1.0;
	float radius = length(center);
	if (radius > 1.0) {
		discard;
	}
	vec2 water = rivulets(UV, 18.0, pane_seed) + 0.47 * rivulets(UV + vec2(0.12, 0.17), 42.0, pane_seed + 9.0);
	vec2 speckle = UV * 107.0;
	float cell = random(floor(speckle));
	float condensation = (1.0 - smoothstep(0.09, 0.33, length(fract(speckle) - vec2(cell, 1.0 - cell)))) *
		smoothstep(0.58, 0.97, cell);
	float rim = smoothstep(0.61, 0.99, radius);
	vec2 offset = vec2(water.x * 0.019, -water.y * 0.0035) + center * water.y * 0.0012;
	offset *= 1.0 - smoothstep(0.88, 0.99, radius);
	vec3 outside = textureLod(scene_color, SCREEN_UV + offset, 0.20 + rim * 1.55 + condensation * 0.56).rgb;
	float glint = max(0.0, -water.x) * (0.035 + flash * 0.16);
	vec3 droplets = vec3(0.24, 0.54, 0.65) * (glint + condensation * (0.010 + flash * 0.026));
	ALBEDO = outside * mix(vec3(0.88, 0.97, 1.02), vec3(0.63, 0.85, 0.86), rim) + droplets;
	ALPHA = 1.0;
}
