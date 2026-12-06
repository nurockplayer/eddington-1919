#include "res://v3/acts/act3_principe/horizon_openings.gdshaderinc"

uniform sampler2D horizon_strip : source_color, filter_linear, repeat_disable;
uniform float horizon_closure;
uniform float horizon_strip_opacity;
uniform float horizon_egress_grade;
uniform vec3 horizon_bank_tint;
uniform vec3 horizon_opening_tint;
uniform float horizon_exposure;
uniform vec2 horizon_shadow;
uniform vec3 horizon_twilight;

vec3 totality_bank(vec3 sight, vec3 sky_fill) {
	float weight = 1.0 - smoothstep(0.018, 0.080, abs(sight.y));
	return mix(sky_fill, vec3(0.0051, 0.0057, 0.00775), weight);
}

vec3 paint_horizon(vec3 air, vec3 sight, float edge_width, float bank_weight) {
	// The totality and sunlight layers share one silhouette. Crossfade their
	// coverage so the bank stays closed even when the totality layer is gone.
	float totality_opacity = smoothstep(0.0, 1.0, horizon_strip_opacity);
	float sunlight_opacity = horizon_closure - totality_opacity;
	float grade = max(totality_opacity, horizon_egress_grade);
	vec3 bank = mix(air, horizon_bank_tint / horizon_exposure, bank_weight * horizon_closure * (1.0 - grade));
	// The apparent sea horizon is depressed below horizontal from the bluff.
	float height = asin(sight.y) + 0.010;
	if (height < 0.0 || height > radians(3.8)) {
		return bank;
	}
	float u = horizon_strip_u(horizon_azimuth(sight));
	vec4 paint = texture(horizon_strip, vec2(u, 1.0 - height / radians(3.8)));
	float coverage = paint.a * smoothstep(0.0, edge_width, height);
	vec3 light = mix(bank, paint.rgb / horizon_exposure, coverage * totality_opacity);
	if (sunlight_opacity > 0.0) {
		// v45 grades the same shapes by their original sRGB red and shade.
		vec3 srgb = mix(12.92 * paint.rgb, 1.055 * pow(paint.rgb, vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), paint.rgb));
		float opening = pow(clamp((srgb.r * 255.0 - 50.0) / 165.0, 0.0, 1.0), 0.8);
		float shade = clamp(dot(srgb, vec3(255.0 / 150.0)), 0.72, 1.12);
		vec3 pale = mix(horizon_bank_tint * pow(shade, 2.2), horizon_opening_tint, opening);
		vec3 sunlight = mix(pale, paint.rgb, horizon_egress_grade) / horizon_exposure;
		// Add the sunlight layer's share of the same texel alpha.
		light += (sunlight - bank) * (coverage * sunlight_opacity);
	}
	return light;
}
