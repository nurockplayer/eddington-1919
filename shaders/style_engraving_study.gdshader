shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://shaders/engraving_marks.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, repeat_disable, filter_nearest;
uniform vec3 paper : source_color;
uniform vec3 ink_col : source_color;
uniform vec3 blue_paper : source_color;
uniform vec3 shadow_paper : source_color;
uniform vec3 lamp_paper : source_color;
uniform vec3 fire_ink : source_color;
uniform vec3 lamp_pos;
uniform float lamp_reach;
uniform vec3 fire_pool;
uniform vec3 gas_bracket;
uniform float daylight = 0.0;
uniform float paper_grain = 0.05;
uniform float ink_strength = 0.94;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float pool(vec3 delta, float reach) {
	return 1.0 - smoothstep(0.13, reach * reach, dot(delta, delta));
}

// Surface-anchored octave ruling. Bring in halfway cuts before a projected
// interval reaches 7.2 px at 1080p, then carry them forward as the next octave.
float rule(float coordinate, float gradient, float scale, float width, float density) {
	float g = max(gradient, 0.0000001);
	float period = exp2(ceil(log2(g * 3.6 * scale)));
	float pitch = period / g;
	float phase = fract(coordinate / period);
	float even = line_cov(min(phase, 1.0 - phase) * pitch, 0.5 * width, 0.5);
	float odd = line_cov(abs(phase - 0.5) * pitch, 0.5 * width, 0.5);
	float between = smoothstep(mix(6.35, 5.9, density) * scale, 7.2 * scale, pitch);
	return max(even, odd * between);
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec3 pv = view_pos(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 pw = (INV_VIEW_MATRIX * vec4(pv, 1.0)).xyz;
	vec4 surface = texture(normal_tex, SCREEN_UV);
	vec3 n = normalize(surface.xyz * 2.0 - 1.0);
	vec3 nw = mat3(INV_VIEW_MATRIX) * n;
	float z = max(-pv.z, 0.01);
	float scale = VIEWPORT_SIZE.y / 720.0;
	float k = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);

	// F9a's level wall cuts and plan ruling. Oblique cuts follow the cloth
	// surfaces, with the baked folds darkening the cuts locally.
	float figure = step(0.21, surface.a) * step(surface.a, 0.49);
	float skin = step(0.425, surface.a) * step(surface.a, 0.455);
	float fold = smoothstep(0.225, 0.40, surface.a) * (1.0 - step(0.415, surface.a));
	vec3 along = abs(nw.x) > abs(nw.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 a1 = vec3(0.0, 1.0, 0.0);
	vec3 a2 = a1 * 0.6 + along * 0.8;
	if (figure > 0.5) {
		a1 = vec3(0.46, 0.89, 0.0);
		a2 = vec3(-0.89, 0.46, 0.0);
	} else if (abs(nw.y) > 0.92) {
		a1 = pw.y > 0.1 && pw.y < 3.1 ? vec3(0.707107, 0.0, -0.707107) : vec3(0.940, 0.0, 0.342);
		a2 = vec3(-a1.z, 0.0, a1.x);
	}

	float value = dot(c, vec3(0.30, 0.59, 0.11));
	float relief = sqrt(clamp((value - 0.004) / 0.246, 0.0, 1.0));
	float day = daylight * (1.0 - step(2.98, pw.z));
	float lamp = pool(pw - lamp_pos, lamp_reach) * (1.0 - day);
	float hearth = pool(pw - fire_pool, 1.65) * (1.0 - day);
	float gas = pool((pw - gas_bracket) * vec3(1.0, 0.68, 1.0), 1.65) * step(2.98, pw.z);
	float warmth = max(lamp, max(0.56 * hearth, 0.65 * gas));
	// Use the shadowed scene value to keep the cast silhouette on the wall,
	// while the warm paper reserve falls away at the edge of the desk pool.
	float raking_light = smoothstep(0.012, 0.095, value) * mix(0.5, 1.0, step(-0.90, nw.y));
	float lit = mix(0.047 + 0.29 * raking_light, relief, warmth);
	lit = mix(lit, relief, day);
	lit = mix(lit, min(0.74, 0.025 + 0.84 * lit), figure * (1.0 - 0.60 * day));
	float shade = 1.0 - lit;
	float glass = step(abs(pw.z + 2.8075), 0.009) * smoothstep(0.12, 0.40, (c.b - c.r) / max(c.b, 0.001));
	shade = mix(shade, 0.23, glass);

	mat3 view = mat3(VIEW_MATRIX);
	float marks = 0.0;
	if (skin < 0.5) {
		float print_scale = VIEWPORT_SIZE.y / 1080.0;
		float density = smoothstep(0.75, 0.96, shade);
		float g1 = grad_px(view * a1, n, pv / z, z, k);
		float width = (1.22 + 0.93 * density + 0.23 * fold) * print_scale;
		marks = rule(dot(pw, a1), g1, print_scale, width, density);
		float crossed = smoothstep(0.83, 0.98, shade);
		if (crossed > 0.0) {
			float g2 = grad_px(view * a2, n, pv / z, z, k);
			float cross_ink = crossed * rule(dot(pw, a2), g2, print_scale, 1.1 * print_scale, 0.0);
			marks = 1.0 - (1.0 - marks) * (1.0 - cross_ink);
		}
	}
	marks *= 1.0 - glass;
	float contour = smoothstep(0.09, 0.72, fwidth(value) / max(value, 0.035));
	float fibre = hash21(floor(FRAGCOORD.xy / scale));
	vec3 stock = mix(mix(paper, lamp_paper, warmth), shadow_paper, 0.72 * shade * shade);
	stock *= mix(1.0, 0.88 + 0.12 * lit - 0.09 * fold, figure * (1.0 - 0.45 * day));
	stock = mix(stock, blue_paper * mix(0.79, 1.07, value), glass);
	vec3 ink = mix(ink_col, fire_ink, 0.25 * hearth);
	ALBEDO = mix(stock * (1.0 - paper_grain * fibre), ink,
			max(contour * mix(0.62, 0.42, skin), marks) * ink_strength);
}
