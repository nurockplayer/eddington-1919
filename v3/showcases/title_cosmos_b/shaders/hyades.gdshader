shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.76, 0.52, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float core = 4.5 * exp(-430.0 * r * r);
	float halo = 0.70 * exp(-10.0 * r);
	float spikes = 0.7 * exp(-75.0 * abs(p.x) - 5.1 * abs(p.y))
		+ 1.2 * exp(-63.0 * abs(p.y) - 5.8 * abs(p.x));
	ALBEDO = tint.rgb * (core + halo + spikes);
	ALPHA = 1.0 - smoothstep(0.63, 1.0, r);
}
