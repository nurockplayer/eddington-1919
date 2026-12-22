shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Linear stroke data: R = coverage, G = normalized writing time times coverage.
uniform sampler2D stroke_map : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float animation_seconds = 0.0;
uniform float frozen_seconds = 13.0;
uniform float writing_seconds : hint_range(0.1, 10.0, 0.1) = 3.2;
uniform float dry_seconds : hint_range(0.1, 3.0, 0.1) = 1.0;
uniform bool reduced_motion = false;

void fragment() {
	vec2 stroke = texture(stroke_map, UV).rg;
	float stroke_time = stroke.g / max(stroke.r, 0.0001) * writing_seconds;
	float age = (reduced_motion ? frozen_seconds : animation_seconds) - stroke_time;
	float ink = stroke.r * smoothstep(0.0, 0.025, age);
	float wet = 1.0 - smoothstep(0.0, dry_seconds, age);

	float laid_axis = UV.y * 163.0 + sin(UV.x * 39.0 + UV.y * 12.0) * 0.13;
	float laid = cos(laid_axis * TAU) * (1.0 - smoothstep(0.22, 0.70, fwidth(laid_axis)));
	float chain_axis = UV.x * 11.0;
	float chain = pow(0.5 + 0.5 * cos(chain_axis * TAU), 12.0);
	float rule_y = abs(fract(UV.y * 7.0 - 0.35) - 0.5);
	float ruling = 1.0 - smoothstep(0.003, 0.005 + fwidth(UV.y) * 7.0, rule_y);
	vec3 paper = vec3(0.68, 0.578, 0.414) *
		(1.0 + laid * 0.036 - chain * 0.02 - ruling * 0.10);
	vec3 dye = mix(vec3(0.019, 0.026, 0.041), vec3(0.009, 0.015, 0.033), wet);
	ALBEDO = mix(paper, dye, ink);
	ROUGHNESS = mix(0.79 + laid * 0.022, mix(0.69, 0.19, wet), ink);
	SPECULAR = mix(0.26, mix(0.24, 0.53, wet), ink);
}
