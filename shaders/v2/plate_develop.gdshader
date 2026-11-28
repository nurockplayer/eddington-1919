shader_type canvas_item;
// Darkroom developing tray shader: latent photographic glass plate slowly emerging
// beneath gently sloshing developer fluid illuminated by a crimson safelight.

uniform float develop_progress : hint_range(0.0, 1.0) = 0.0;
uniform float slosh_energy : hint_range(0.0, 1.0) = 0.0;
uniform float slosh_phase = 0.0;
uniform float safelight_tint : hint_range(0.0, 1.0) = 0.82;

void fragment() {
	vec2 uv = UV;
	// Gentle liquid refraction ripple when player agitates the tray.
	float wave_x = sin(uv.y * 18.0 + slosh_phase * 5.2) * cos(uv.x * 9.0 - slosh_phase * 3.1);
	float wave_y = cos(uv.x * 16.0 - slosh_phase * 4.4) * sin(uv.y * 10.0 + slosh_phase * 2.7);
	vec2 refracted_uv = clamp(uv + vec2(wave_x, wave_y) * 0.008 * slosh_energy, vec2(0.002), vec2(0.998));

	vec4 plate = texture(TEXTURE, refracted_uv);
	float lum = dot(plate.rgb, vec3(0.299, 0.587, 0.114));

	// Latent image emerges non-linearly: brightest stars & corona appear first, then faint stars & fog.
	float reveal = smoothstep(0.05, 0.96, develop_progress);
	float threshold = mix(0.88, 0.0, reveal);
	float emerged = clamp((lum - threshold * 0.65) * (0.25 + 0.95 * reveal), 0.0, 1.0);

	// Base glass emulsion tone in darkroom red safelight -> crisp silver-sepia print as it finishes.
	vec3 red_tone = mix(vec3(0.075, 0.022, 0.020), vec3(0.96, 0.54, 0.40), emerged);
	vec3 clean_tone = mix(vec3(0.035, 0.032, 0.028), plate.rgb, reveal);
	vec3 col = mix(clean_tone, red_tone, safelight_tint * (1.0 - 0.45 * smoothstep(0.85, 1.0, develop_progress)));

	// Specular liquid sheen moving across the tray surface while agitating.
	float spec_band = exp(-pow((uv.x * 1.4 - uv.y * 0.8 - sin(slosh_phase * 2.1) * 0.35), 2.0) * 18.0);
	col += vec3(0.85, 0.32, 0.24) * spec_band * (0.06 + 0.18 * slosh_energy);

	// Glass plate bevel border.
	float border = max(smoothstep(0.475, 0.5, abs(uv.x - 0.5)), smoothstep(0.475, 0.5, abs(uv.y - 0.5)));
	col = mix(col, vec3(0.42, 0.22, 0.18), border * 0.55);

	COLOR = vec4(clamp(col, 0.0, 1.0), plate.a);
}
