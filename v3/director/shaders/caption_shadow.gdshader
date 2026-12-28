shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D lettering : hint_screen_texture, repeat_disable, filter_linear;
uniform float opacity;
uniform float radius_px;

void fragment() {
	vec4 ink = textureLod(lettering, SCREEN_UV, 0.0);
	float shadow = 0.0;
	// Spread the glyph alpha with a soft radial falloff, then put it behind the ink.
	for (int y = -3; y <= 3; y++) {
		for (int x = -3; x <= 3; x++) {
			vec2 offset = vec2(float(x), float(y)) * 0.25;
			float distance_from_ink = length(offset);
			float falloff = (1.0 - 0.25 * smoothstep(0.0, 0.25, distance_from_ink))
				* (1.0 - smoothstep(0.25, 1.0, distance_from_ink));
			float alpha = textureLod(lettering, SCREEN_UV + offset * radius_px * SCREEN_PIXEL_SIZE, 0.0).a;
			shadow = max(shadow, alpha * falloff);
		}
	}
	COLOR = vec4(ink.rgb, ink.a + (1.0 - ink.a) * shadow * opacity);
}
