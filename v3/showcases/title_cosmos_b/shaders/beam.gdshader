shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.34, 1.0);
uniform float clock;
uniform bool dashed = false;
uniform bool ring = false;
uniform float energy = 1.0;

void fragment() {
	float source = exp(-13.0 * UV.x);
	float envelope = smoothstep(0.0, 0.035, UV.x) * (1.0 - smoothstep(0.86, 1.0, UV.x));
	float pulse = pow(0.5 + 0.5 * cos(TAU * (UV.x * 2.3 - clock * 0.52)), 14.0);
	float dashes = smoothstep(0.2, 0.55, sin(UV.x * TAU * 43.0));
	ALBEDO = tint.rgb * energy * (dashed ? 0.8 : (1.45 + 3.1 * pulse + source));
	ALPHA = tint.a * (ring ? 1.0 : envelope) * (dashed ? dashes : 1.0);
}
