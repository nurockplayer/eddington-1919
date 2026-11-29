shader_type spatial;
render_mode unshaded, fog_disabled;

#include "res://shaders/engraving_marks.gdshaderinc"

uniform float figure_tag = 19.0;

void fragment() {
	ROUGHNESS = figure_tag / 127.0;
	float wool = step(20.0, figure_tag);
	float scale = VIEWPORT_SIZE.y / 1080.0;
	float phase = UV2.x;
	float gradient = max(length(vec2(dFdx(phase), dFdy(phase))), 0.0000001);
	// Start with fine cuts on the cloth and let the projected pitch contract on
	// turning edges. Change octave when the cuts would spread or alias.
	float spacing = clamp(0.015625 / (5.8 * gradient), 0.73 * scale, 0.99 * scale);
	float pitch = exp2(ceil(log2(gradient * 3.6 * spacing))) / gradient;
	float sun_width = mix(0.135, 0.38, wool);
	float shade_width = mix(0.37, 0.68, wool);
	float between = smoothstep(5.9 * spacing, 7.2 * spacing, pitch);
	float whole_pitch = pitch / (1.0 + between);
	// The post pass chooses between the two impressions using the canvas shadow.
	ALBEDO = vec3(
		engraving_rule(phase, gradient, spacing, sun_width * whole_pitch + 0.35, 1.0),
		engraving_rule(phase, gradient, spacing, shade_width * whole_pitch + 0.35, 1.0),
		0.0);
}
