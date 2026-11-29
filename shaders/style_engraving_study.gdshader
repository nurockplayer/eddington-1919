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

// A fixed family of cuts on the surface. Unresolved cuts merge into a wash
// before reaching the pixel grid's limit, without changing phase or direction.
float rule(float coordinate, float gradient, float pitch, float density) {
	float distance_to_line = abs(fract(coordinate / pitch + 0.5) - 0.5);
	float footprint = max(0.5 * gradient / pitch, 0.001);
	return mix(line_cov(distance_to_line, 0.5 * density, footprint), density,
		smoothstep(0.11, 0.23, footprint));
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

	// An upright cut stays on the wall's own plane. Diagonal sections bend
	// with the volume of clothed limbs instead of banding them at a fixed height.
	float figure = step(0.21, surface.a) * step(surface.a, 0.49);
	float skin = step(0.425, surface.a) * step(surface.a, 0.455);
	float fold = smoothstep(0.225, 0.40, surface.a) * (1.0 - step(0.415, surface.a));
	vec3 along = abs(nw.x) > abs(nw.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 a1 = along;
	vec3 a2 = along * 0.55 + vec3(0.0, 0.835, 0.0);
	float pitch = 0.057;
	bool horizontal = abs(nw.y) > 0.92;
	bool floor_plane = horizontal && pw.y < 0.08;
	if (figure > 0.5) {
		a1 = vec3(0.62, 0.72, 0.31);
		a2 = vec3(-0.72, 0.62, 0.31);
		pitch = 0.032;
	} else if (horizontal) {
		a1 = floor_plane ? vec3(0.940, 0.0, 0.342) : vec3(0.707107, 0.0, -0.707107);
		a2 = vec3(-a1.z, 0.0, a1.x);
		pitch = 0.076;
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
	float g1 = grad_px(view * a1, n, pv / z, z, k);
	float primary = smoothstep(0.18, 0.94, shade) * 0.64;
	if (floor_plane) primary = max(primary, 0.31);
	float marks = rule(dot(pw, a1), g1, pitch, primary) * (1.0 - skin);
	float crossed = smoothstep(0.87, 0.98, shade) * (1.0 - skin);
	if (crossed > 0.0) {
		float g2 = grad_px(view * a2, n, pv / z, z, k);
		marks = max(marks, 0.38 * crossed * rule(dot(pw, a2), g2, pitch, 0.29));
	}
	marks += 0.46 * fold * (1.0 - marks);
	float contour = smoothstep(0.09, 0.72, fwidth(value) / max(value, 0.035));
	float deep = smoothstep(0.73, 1.0, shade) * 0.45;
	float fibre = hash21(floor(FRAGCOORD.xy / scale));
	vec3 stock = mix(mix(paper, lamp_paper, warmth), shadow_paper, shade * shade);
	stock *= mix(1.0, 0.72 + 0.24 * lit, figure * (1.0 - 0.45 * day));
	stock = mix(stock, blue_paper * mix(0.79, 1.07, value), glass);
	vec3 ink = mix(ink_col, fire_ink, 0.25 * hearth);
	ALBEDO = mix(stock * (1.0 - paper_grain * fibre), ink,
			max(max(contour * mix(0.62, 0.42, skin), marks), deep) * ink_strength);
}
