shader_type canvas_item;
// Subtle archival paper atmosphere & scene-mood lighting overlay.
// Deliberately zero scanlines, zero cross-hatch moire.

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.34;
uniform float grain_amount : hint_range(0.0, 0.12) = 0.025;
uniform vec4 tint_color : source_color = vec4(0.96, 0.90, 0.78, 0.0);
uniform float lamp_flicker : hint_range(0.0, 0.25) = 0.0;
uniform vec2 lamp_center = vec2(0.5, 0.45);
uniform float lamp_radius : hint_range(0.1, 1.5) = 0.58;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.78, 0.42);
uniform float lamp_intensity : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = (uv - 0.5) * vec2(1.18, 1.0);
	float dist = length(centered);
	float vig = smoothstep(0.42, 1.05, dist) * vignette_strength;

	// Soft organic cotton fiber variation (no scrolling noise shimmer).
	float fiber = (hash12(floor(FRAGCOORD.xy * 0.5)) - 0.5) * grain_amount;

	// Warm desk lamp or crimson darkroom safelight glow.
	float flicker = 1.0 + lamp_flicker * (0.6 * sin(TIME * 4.3) + 0.4 * sin(TIME * 9.7 + 1.2));
	float ldist = length((uv - lamp_center) * vec2(1.45, 1.0));
	float lglow = exp(-ldist * ldist / (lamp_radius * lamp_radius)) * lamp_intensity * flicker;

	vec3 col = tint_color.rgb;
	float alpha = clamp(tint_color.a + vig + fiber, 0.0, 0.88);
	// Blend warm light into darker veil so focal area stays luminous.
	col = mix(col, lamp_color, clamp(lglow * 0.85, 0.0, 0.85));
	alpha = clamp(alpha * (1.0 - lglow * 0.55) + lglow * 0.18, 0.0, 0.88);

	COLOR = vec4(col, alpha);
}
