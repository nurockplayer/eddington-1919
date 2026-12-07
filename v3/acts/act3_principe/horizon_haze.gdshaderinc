#include "res://v3/acts/act3_principe/horizon_openings.gdshaderinc"

uniform sampler2D horizon_strip : source_color, filter_linear, repeat_disable;
uniform sampler2D horizon_pale_masks : filter_linear, repeat_disable;
uniform float horizon_closure;
uniform float horizon_strip_opacity;
uniform float horizon_egress_grade;
uniform float horizon_egress_edge;
uniform bool horizon_returning;
uniform vec3 horizon_bank_tint;
uniform vec3 horizon_opening_tint;
uniform float horizon_exposure;
uniform vec2 horizon_shadow;
uniform vec3 horizon_twilight;

vec3 totality_bank(vec3 sight, vec3 sky_fill) {
	float weight = 1.0 - smoothstep(0.018, 0.080, abs(sight.y));
	return mix(sky_fill, vec3(0.0051, 0.0057, 0.00775), weight);
}

vec3 horizon_srgb(vec3 rgb) {
	return mix(12.92 * rgb, 1.055 * pow(rgb, vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), rgb));
}

vec3 horizon_linear(vec3 srgb) {
	return mix(srgb / 12.92, pow((srgb + 0.055) / 1.055, vec3(2.4)),
		step(vec3(0.04045), srgb));
}

vec3 paint_horizon(vec3 air, vec3 sight, float edge_width, float bank_weight, vec3 night_bank, bool returning) {
	// The totality and sunlight layers share one silhouette.
	float totality_opacity = smoothstep(0.0, 1.0, horizon_strip_opacity);
	float sunlight_opacity = horizon_closure - totality_opacity;
	float grade = max(totality_opacity, horizon_egress_grade);
	vec3 bank = mix(air, horizon_bank_tint / horizon_exposure, bank_weight * horizon_closure * (1.0 - grade));
	if (returning) {
		vec3 returning_bank = mix(horizon_bank_tint / horizon_exposure, night_bank, horizon_shadow.x);
		bank = mix(air, returning_bank, bank_weight);
	}
	// The apparent sea horizon is depressed below horizontal from the bluff.
	float height = asin(sight.y) + 0.010;
	if (height < 0.0 || height > radians(3.8)) {
		return bank;
	}
	float u = horizon_strip_u(horizon_azimuth(sight));
	vec2 uv = vec2(u, 1.0 - height / radians(3.8));
	vec4 paint = texture(horizon_strip, uv);
	float edge = smoothstep(0.0, edge_width, height);
	float coverage = paint.a * edge;
	vec3 light = mix(bank, paint.rgb / horizon_exposure, coverage * totality_opacity);
	if (sunlight_opacity > 0.0) {
		// Reveal the opening by C2−75 while the bank is still closing.
		float pale_opacity = (smoothstep(0.0, 75.0 / 130.0, horizon_closure) - totality_opacity)
			* (1.0 - horizon_egress_grade);
		vec4 masks = texture(horizon_pale_masks, uv);
		// The art grade mixes in display RGB and leaves unmasked bank pixels alone.
		vec3 behind = horizon_srgb(bank * horizon_exposure);
		vec3 pale = mix(behind * masks.g, horizon_opening_tint, masks.r);
		vec3 graded = behind + (pale - behind) * (masks.a * edge * pale_opacity);
		vec3 unpainted = light;
		light += (horizon_linear(graded) - horizon_linear(behind)) / horizon_exposure;
		// Carry the amber layer's contrast over the returning bank.
		vec3 amber_bank = returning ? night_bank : bank;
		light += (paint.rgb / horizon_exposure - amber_bank) * (coverage * sunlight_opacity * horizon_egress_grade);
		// Keep the pale edge faded while the pale layer gives way to amber at C2.
		// edge_width spans 1.5 pixels, so the taper covers the bottom 15 pixels.
		if (height < 10.0 * edge_width) {
			float taper = clamp((height / edge_width - 0.75) / 9.25, 0.0, 1.0);
			// At C3, restore the taper from the already visible totality edge.
			float fade = mix(taper, 1.0, horizon_egress_edge);
			vec3 from = horizon_srgb(unpainted * horizon_exposure);
			vec3 to = horizon_srgb(light * horizon_exposure);
			light = horizon_linear(mix(from, to, fade)) / horizon_exposure;
		}
	}
	return light;
}

vec3 paint_horizon(vec3 air, vec3 sight, float edge_width, float bank_weight) {
	return paint_horizon(air, sight, edge_width, bank_weight, air, false);
}
