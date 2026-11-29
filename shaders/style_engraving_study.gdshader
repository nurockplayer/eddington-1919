shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://shaders/engraving_marks.gdshaderinc"

// The room has no distance bands. Its plate reads only the opaque colour at
// the current pixel, so it needs neither a mip chain nor a normal buffer.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec3 paper : source_color;
uniform vec3 ink_col : source_color;
uniform vec3 blue_paper : source_color;
uniform vec3 shadow_paper : source_color;
uniform float line_px = 5.0;
uniform float paper_grain = 0.05;
uniform float ink_strength = 0.94;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float ruling(float u, float width, float aa) {
	return line_cov(abs(fract(u) - 0.5), width * 0.5, aa);
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float lamp = dot(c, vec3(0.30, 0.59, 0.11));
	float shade = 1.0 - smoothstep(0.004, 0.13, lamp);
	float glass = smoothstep(0.54, 0.77, (c.b - c.r) / max(c.b, 0.001));
	shade = mix(shade, 0.43, glass);
	float scale = VIEWPORT_SIZE.y / 720.0;
	vec2 page = FRAGCOORD.xy / scale;
	float fibre = hash21(floor(page));
	float a = ruling((page.y + 0.55 * page.x + 0.22 * fibre) / line_px,
			smoothstep(0.08, 0.90, shade) * 0.65, 0.69 / (line_px * scale));
	float b = ruling((page.y - 0.89 * page.x) / (line_px * 1.24),
			smoothstep(0.51, 1.0, shade) * 0.59, 0.65 / (line_px * scale));
	float contour = smoothstep(0.05, 0.58, fwidth(lamp) / max(lamp, 0.018));
	vec3 stock = mix(paper, shadow_paper, shade * shade * 0.59);
	stock = mix(stock, blue_paper, glass);
	ALBEDO = mix(stock * (1.0 - paper_grain * fibre), ink_col,
			max(contour * 0.72, max(a, b)) * ink_strength);
}
