shader_type spatial;
render_mode unshaded, cull_disabled;

// A wet negative under ruby light. Each tilt wets a different part of the
// emulsion. The source is the same texture used on the bench and in London.
uniform sampler2D negative : filter_linear, repeat_disable;
uniform float left_bath;
uniform float right_bath;
uniform float swell;
uniform float clock;
uniform bool still;

void fragment() {
	vec2 uv = UV;
	float t = still ? 0.0 : clock;
	float wave = sin(uv.x * 17.0 - t * 3.7 + sin(uv.y * 19.0 + t)) * 0.62
		+ sin(uv.y * 46.0 + uv.x * 12.0 + t * 4.1) * 0.26;
	float ripple = (1.0 - min(left_bath, right_bath)) * (still ? 0.0 : 1.0);
	vec2 sheet = (uv - 0.5) * vec2(1.31, 1.13) + 0.5;
	sheet += ripple * vec2(wave, cos(uv.x * 37.0 - t)) * 0.0016;
	float edge = min(min(sheet.x, sheet.y), min(1.0 - sheet.x, 1.0 - sheet.y));
	float bath = mix(left_bath, right_bath, smoothstep(0.27, 0.73, sheet.x));
	float silver = 1.0 - texture(negative, sheet).r;
	float latent = smoothstep(0.08, 0.95, bath + wave * ripple * 0.045 + silver * 0.15 * bath);
	float density = mix(0.14, silver, latent);
	vec3 glass = mix(vec3(0.63, 0.15, 0.073), vec3(0.024, 0.0015, 0.004), density);
	glass += vec3(0.22, 0.048, 0.023) * exp(-abs(edge - 0.006) * 500.0);
	vec3 bath_color = mix(vec3(0.085, 0.008, 0.004), glass, smoothstep(-0.001, 0.001, edge));
	float highlight = uv.y + uv.x * 0.24 + 0.05 * swell + wave * 0.023 * ripple;
	float rim = min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y));
	float gleam = exp(-abs(highlight - 0.285) * 56.0) * (0.2 + ripple)
		+ 0.9 * exp(-abs(rim - 0.014 + wave * ripple * 0.004) * 230.0);
	ALBEDO = bath_color * (1.0 - 0.8 * distance(uv, vec2(0.2, 0.18)))
		+ vec3(0.83, 0.27, 0.12) * gleam;
}
