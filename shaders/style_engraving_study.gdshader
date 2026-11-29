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
uniform vec3 lamp_pos;
uniform float lamp_reach;
uniform vec3 gas_bracket;
uniform vec3 kit_pos;
uniform vec3 window_pos;
uniform float daylight = 0.0;
uniform float paper_grain = 0.05;
uniform float ink_strength = 0.94;

varying flat vec2 lamp_pixel;
varying flat vec2 gas_pixel;
varying flat vec2 ceiling_axis;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	mat4 clip = PROJECTION_MATRIX * VIEW_MATRIX;
	vec4 lamp_clip = clip * vec4(lamp_pos, 1.0);
	vec4 gas_clip = clip * vec4(gas_bracket, 1.0);
	lamp_pixel = 0.5 * VIEWPORT_SIZE * lamp_clip.xy / max(lamp_clip.w, 0.5);
	gas_pixel = 0.5 * VIEWPORT_SIZE * gas_clip.xy / max(gas_clip.w, 0.5);
	vec4 ceiling = clip * vec4(0.0, 3.44, 0.0, 1.0);
	vec2 beam = clip[2].xy * ceiling.w - ceiling.xy * clip[2].w;
	ceiling_axis = normalize(vec2(-beam.y, beam.x));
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

// Integrate the spacing across the cuts, from 0.8 of nominal pitch at the
// light to 1.2 in the distance. A continuous phase leaves each cut intact.
float plane_rule(vec2 pixel, vec2 axis, vec2 light_pixel, float scale, float width, float night) {
	float t = dot(pixel - light_pixel * night, axis) / (160.0 * scale);
	float ease = inversesqrt(1.0 + t * t);
	float rate = mix(1.0, 5.0 / 6.0 + 5.0 / 12.0 * ease * ease * ease, night);
	float pitch = 5.2 * scale / rate;
	float phase = fract(t * (160.0 / 5.2) * mix(1.0, 5.0 / 6.0 + 5.0 / 12.0 * ease, night) + 0.5);
	return line_cov(abs(phase - 0.5) * pitch, 0.5 * width / rate, 0.5);
}

// The Príncipe figure engraving's tapered, subpixel-resolved cut, using the
// study's surface coordinates and Cambridge's baked fold mask.
float figure_cut(float coordinate, float gradient, float target, float coverage) {
	float g = max(gradient, 0.0000001);
	float period = exp2(floor(log2(g * max(target, 1.0)) + 0.25));
	float pitch = period / g;
	float phase = abs(fract(coordinate / period + 0.5) - 0.5);
	float width = min(1.5, pitch * coverage);
	float cut = smoothstep(-0.38, 0.22, 0.5 * width - phase * pitch);
	return mix(coverage, cut, smoothstep(1.0, 1.65, min(pitch, target)));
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
	vec2 kit_delta = pw.xz - kit_pos.xz;
	bool kit = figure > 0.5 && dot(kit_delta, kit_delta) < 0.64;
	vec3 along = abs(nw.x) > abs(nw.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 a1 = vec3(0.0, 1.0, 0.0);
	vec3 a2 = a1 * 0.6 + along * 0.8;
	if (figure > 0.5) {
		a1 = vec3(0.46, 0.89, 0.0);
		a2 = vec3(-0.89, 0.46, 0.0);
	} else if (abs(nw.y) > 0.92) {
		a1 = vec3(0.940, 0.0, 0.342);
		a2 = vec3(-a1.z, 0.0, a1.x);
	}
	if (kit && day < 1.0) {
		float window_facing = smoothstep(-0.04, 0.72, dot(nw, normalize(window_pos - pw)));
		float grazing = 1.0 - smoothstep(0.16, 0.67, dot(n, normalize(-pv)));
		lit += (1.0 - lit) * (1.0 - day) * window_facing * (0.22 + 0.48 * grazing);
	}

	float value = dot(c, vec3(0.30, 0.59, 0.11));
	float relief = sqrt(clamp((value - 0.004) / 0.246, 0.0, 1.0));
	float hall = step(2.98, pw.z);
	float day = daylight * (1.0 - hall);
	vec3 lamp_delta = pw - lamp_pos;
	float lamp_distance_sq = dot(lamp_delta, lamp_delta);
	float lamp = (1.0 - smoothstep(lamp_reach * lamp_reach, 9.0, lamp_distance_sq))
			* (1.0 - hall) * (1.0 - day);
	// The open bracket spills vertically onto the floor and ceiling. The
	// tail keeps tapering past the key so the cuts never meet a pool boundary.
	vec3 gas_delta = (pw - gas_bracket) * vec3(1.0, 0.53, 1.0);
	float gas = exp2(-3.7 * dot(gas_delta, gas_delta)) * hall;
	float door = (1.0 - smoothstep(0.18, 0.48, abs(pw.z - 2.91)))
			* (1.0 - smoothstep(0.77, 0.85, abs(pw.x))) * step(0.45, nw.z);
	// The shadow map supplies the cast edge. Distance sets the reserve and
	// the scene light cuts into it where the key is occluded.
	float warmth = max(lamp, max(0.56 * gas, 0.46 * door));
	float raking_light = smoothstep(0.012, 0.13, value);
	float room_light = max(mix(0.025, 0.12, raking_light), lamp * mix(0.35, 0.98, raking_light));
	float lit = max(mix(room_light, 0.026 + 0.66 * gas, hall), 0.48 * door);
	// Raking light picks out the shadow edge on distant plaster. Keep the
	// dense wall cuts on both sides and let the exposed paper carry the edge.
	float wall_light = smoothstep(0.017, 0.041, value)
			* (1.0 - smoothstep(10.0, 21.0, lamp_distance_sq))
			* (1.0 - max(max(lamp, day), hall)) * (1.0 - figure) * step(abs(nw.y), 0.08);
	lit = mix(lit, relief, day);
	lit = mix(lit, 0.91 * lit, figure * (1.0 - 0.60 * day));
	if (figure > 0.5) {
		float facing = max(dot(nw, -lamp_delta) * inversesqrt(max(lamp_distance_sq, 0.01)), 0.0);
		lit += (1.0 - lit) * 0.34 * mix(relief, facing, 0.65)
				* smoothstep(2.25, 6.25, lamp_distance_sq) * (1.0 - max(day, hall));
	}
	float shade = 1.0 - lit;
	float glass = step(abs(pw.z + 2.8075), 0.009) * smoothstep(0.12, 0.40, (c.b - c.r) / max(c.b, 0.001));
	shade = mix(shade, 0.23, glass);

	mat3 view = mat3(VIEW_MATRIX);
	float deep = smoothstep(0.64, 0.94, shade) * (1.0 - day);
	float marks = 0.0;
	if (skin < 0.5 || shade > 0.38) {
		float print_scale = VIEWPORT_SIZE.y / 1080.0;
		float density = smoothstep(0.35, 0.87, shade);
		float width = (mix(0.68, 3.32, density) + 0.35 * fold) * print_scale;
		float crossed = 0.77 * smoothstep(0.56, 0.86, shade);
		float cross_width = (mix(0.65, 1.05, density) - 0.25 * wall_light) * print_scale;
		float cross_ink = 0.0;
		bool wall = abs(nw.y) < 0.08;
		bool ceiling = nw.y < -0.92;
		bool floor_plane = nw.y > 0.92 && (hall > 0.5 || (day < 1.0 && abs(pw.y) < 0.01));
		if (figure < 0.5 && (wall || ceiling || floor_plane)) {
			vec3 horizontal = view * along;
			vec2 level = normalize(vec2(-horizontal.y, horizontal.x)
					+ vec2(0.0, sign(horizontal.x) * 0.001 + 0.00001));
			// Opposite wall slopes converge into the hall. The floor and
			// ceiling carry their own cuts at the same printable pitch.
			if (hall > 0.5 && abs(nw.x) > 0.92) {
				level = vec2(-0.38 * sign(nw.x), 0.925);
			} else if (ceiling && hall < 0.5) {
				level = ceiling_axis;
			} else if (!wall) {
				level = nw.y > 0.0 ? vec2(0.92, -0.392) : vec2(0.14, 0.99);
			}
			vec2 across = vec2(level.y, -level.x) * 0.8 + level * 0.6;
			vec2 pixel = FRAGCOORD.xy - 0.5 * VIEWPORT_SIZE;
			vec2 light_pixel = mix(lamp_pixel, gas_pixel, hall);
			marks = plane_rule(pixel, level, light_pixel, print_scale, width, 1.0 - day);
			if (!ceiling && crossed > 0.0) {
				cross_ink = plane_rule(pixel, across, light_pixel, print_scale, cross_width, 1.0 - day);
			}
		} else {
			float g1 = grad_px(view * a1, n, pv / z, z, k);
			if (kit && day < 1.0) {
				float turn = smoothstep(0.35, 0.92, shade);
				float pitch = mix(4.1, 3.0, turn) * print_scale;
				vec3 local = pw - kit_pos;
				marks = figure_cut(dot(local, a1), g1, pitch, mix(0.06, 0.43, turn) + 0.17 * fold);
				float g2 = grad_px(view * a2, n, pv / z, z, k);
				cross_ink = figure_cut(dot(local, a2), g2, 0.79 * pitch, 0.37 * turn);
			} else {
				marks = rule(dot(pw, a1), g1, print_scale, width, density);
			}
			if ((!kit || day >= 1.0) && crossed > 0.0) {
				float g2 = grad_px(view * a2, n, pv / z, z, k);
				cross_ink = rule(dot(pw, a2), g2, print_scale, cross_width, density);
			}
		}
		marks = mix(marks, 1.0, crossed * cross_ink);
		marks *= mix(1.0, smoothstep(0.38, 0.86, shade), skin);
	}
	marks *= 1.0 - glass;
	float contour = smoothstep(0.09, 0.72, fwidth(value) / max(value, 0.035));
	float fibre = hash21(floor(FRAGCOORD.xy / scale));
	float plane_paper = 0.035 * step(0.92, nw.y) - 0.018 * step(0.92, -nw.y);
	vec3 stock = mix(mix(paper, lamp_paper, warmth), shadow_paper,
			0.96 * shade * shade * (1.0 - 0.32 * wall_light) * (1.0 - deep * (0.20 + plane_paper)));
	stock *= mix(1.0, 0.88 + 0.12 * lit - 0.09 * fold, figure * (1.0 - 0.45 * day));
	stock = mix(stock, blue_paper * mix(0.79, 1.07, value), glass);
	ALBEDO = mix(stock * (1.0 - paper_grain * fibre), ink_col,
			max(contour * mix(0.62, 0.42, skin), marks) * ink_strength);
}
