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
uniform float line_px = 5.0;
uniform float paper_grain = 0.05;
uniform float ink_strength = 0.94;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec3 pv = view_pos(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 pw = (INV_VIEW_MATRIX * vec4(pv, 1.0)).xyz;
	vec3 n = normalize(texture(normal_tex, SCREEN_UV).xyz * 2.0 - 1.0);
	vec3 nw = mat3(INV_VIEW_MATRIX) * n;
	float z = max(-pv.z, 0.01);
	float scale = VIEWPORT_SIZE.y / 720.0;
	float k = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);

	// The wall and upright forms are ruled in level sections. Seen in perspective
	// these bend around curved surfaces; floor, ceiling and desk are ruled in plan.
	vec3 along = abs(nw.x) > abs(nw.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 a1 = vec3(0.0, 1.0, 0.0);
	vec3 a2 = a1 * 0.6 + along * 0.8;
	if (abs(nw.y) > 0.92) {
		a1 = pw.y > 0.1 && pw.y < 3.1 ? vec3(0.707107, 0.0, -0.707107) : vec3(0.940, 0.0, 0.342);
		a2 = vec3(-a1.z, 0.0, a1.x);
	}

	float value = dot(c, vec3(0.30, 0.59, 0.11));
	float shade = 1.0 - sqrt(clamp((value - 0.004) / 0.246, 0.0, 1.0));
	float glass = step(abs(pw.z + 2.8075), 0.018) * smoothstep(0.54, 0.77, (c.b - c.r) / max(c.b, 0.001));
	shade = mix(shade, 0.27, glass);

	mat3 view = mat3(VIEW_MATRIX);
	float g1 = grad_px(view * a1, n, pv / z, z, k);
	float g2 = grad_px(view * a2, n, pv / z, z, k);
	float primary = smoothstep(0.15, 0.94, shade) * 0.72;
	float crossed = smoothstep(0.76, 1.0, shade) * 0.49;
	float spacing = line_px * scale;
	float a = hatch(dot(pw, a1), g1, primary, spacing, 99.0);
	float b = hatch(dot(pw, a2), g2, crossed, spacing, 99.0);
	float grazing = smoothstep(0.15, 0.40, abs(dot(n, normalize(pv))));
	if (g1 > g2) a *= grazing;
	else b *= grazing;
	float marks = 1.0 - (1.0 - a) * (1.0 - b);
	float contour = smoothstep(0.09, 0.72, fwidth(value) / max(value, 0.035));
	float deep = smoothstep(0.87, 1.0, shade) * 0.39;

	float warmth = smoothstep(0.12, 0.62, (c.r - c.b) / max(c.r, 0.001)) * (1.0 - shade);
	float hearth = (1.0 - smoothstep(0.22, 0.55, length(pw - vec3(4.07, 0.30, 1.35)))) * warmth;
	float fibre = hash21(floor(FRAGCOORD.xy / scale));
	vec3 stock = mix(mix(paper, lamp_paper, warmth), shadow_paper, shade * shade * 0.83);
	stock = mix(stock, blue_paper, glass);
	vec3 ink = mix(ink_col, fire_ink, hearth);
	ALBEDO = mix(stock * (1.0 - paper_grain * fibre), ink,
			max(max(contour * 0.62, marks), deep) * ink_strength);
}
