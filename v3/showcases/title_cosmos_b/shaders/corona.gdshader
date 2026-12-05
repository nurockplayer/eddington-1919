shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform float clock;

float filament(float a, float r) {
	float folded = a + 0.13 * sin(4.0 * a) * log(r) + 0.021 * clock;
	float streamers = 0.48 + 0.23 * sin(3.0 * a + 0.9)
		+ 0.16 * sin(7.0 * a - 0.3) + 0.12 * cos(13.0 * a + 1.7);
	float threads = 0.45 + 0.25 * sin(63.0 * folded + 4.5 * r)
		+ 0.18 * sin(117.0 * folded - 7.1 * r) + 0.1 * cos(181.0 * folded);
	return streamers * threads;
}

float prominence(float a, float r, float center, float width, float height) {
	float x = mod(a - center + PI, TAU) - PI;
	float arc = clamp(1.0 - pow(x / width, 2.0), 0.0, 1.0);
	float loop_radius = 1.0 + height * arc;
	float arch = exp(-175.0 * abs(r - loop_radius)) + 0.30 * exp(-54.0 * abs(r - loop_radius));
	return arch * smoothstep(0.0, 0.24, arc);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = max(length(p) / 0.311, 0.01);
	float a = atan(p.y, p.x);
	float h = max(r - 1.0, 0.0);
	float edge = smoothstep(0.985, 1.014, r);
	float line = exp(-45.0 * abs(r - 1.014));
	float low_glow = exp(-8.5 * h);
	float streamers = filament(a, r) * exp(-h * (2.75 + 0.95 * sin(7.0 * a)));
	float magnetic = prominence(a, r, -0.72 + 0.012 * sin(clock), 0.14, 0.104)
		+ prominence(a, r, 1.78, 0.125, 0.069) + prominence(a, r, -2.84, 0.09, 0.053);
	vec3 incandescent = vec3(4.0, 2.8, 1.7) * line;
	vec3 gold = vec3(1.56, 0.62, 0.24) * low_glow;
	vec3 veil = vec3(2.1, 1.40, 1.04) * streamers;
	vec3 outer = vec3(0.26, 0.23, 0.45) * exp(-1.9 * h);
	vec3 embers = vec3(4.2, 0.18, 0.085) * magnetic;
	ALBEDO = incandescent + gold + veil + outer + embers;
	ALPHA = edge * (1.0 - smoothstep(2.65, 3.18, r));
}
