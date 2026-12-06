#include "res://v3/acts/act3_principe/horizon_openings.gdshaderinc"

vec3 totality_horizon(vec3 sight, vec3 sky_fill, vec3 horizon_fill) {
	if (abs(sight.y) >= 0.080) {
		return sky_fill;
	}
	vec2 p = vec2(horizon_azimuth(sight), sight.y);
	float form = horizon_cloud_form(p);
	float air = horizon_rain_transmission(p, form);
	float weight = 1.0 - smoothstep(0.018, 0.080, abs(p.y));
	float diffuse_form = mix(form, 0.5 + 0.24 * (form - 0.5), smoothstep(0.012, 0.023, p.y));
	vec3 bank = mix(vec3(0.0043, 0.0048, 0.0063), vec3(0.0059, 0.0066, 0.0092), diffuse_form);
	float light = horizon_light(p.x);

	float base = 0.011 + 0.0028 * (horizon_noise(vec2(p.x * 18.0, 3.7)) - 0.5);
	float depth = max(0.0, base - p.y);
	// Shearing a height field tapers each tatter into the slit with its root
	// in the bank. No separate opacity spots can form below the base.
	float lean = mix(-0.70, 0.75, horizon_noise(vec2(p.x * 17.0 + 4.6, 2.7)));
	float drift = p.x + depth * (lean + 11.0 * depth);
	float rag = 0.72 * horizon_noise(vec2(drift * 85.0 + 11.2, 6.7))
		+ 0.28 * horizon_noise(vec2(drift * 193.0 - 1.4, 0.8));
	float reach = mix(0.009, 0.024, smoothstep(0.27, 0.66, light));
	float tatter = reach * pow(smoothstep(0.39, 0.86, rag), 1.7);
	float penumbra = 0.0015 + 0.07 * depth;
	float cloud = smoothstep(-penumbra, 0.8 * penumbra, p.y - base + tatter);

	float height = clamp((p.y + 0.0028) / (base + 0.0028), 0.0, 1.0);
	float grade = mix(1.08, 0.13, pow(height, 0.72)) * smoothstep(-0.010, -0.0028, p.y);
	vec3 amber = horizon_fill * mix(vec3(1.0), vec3(1.0, 0.48, 0.71), height);
	float faint_boost = mix(1.21, 1.11, smoothstep(0.39, 0.48, p.x));
	float faint_light = mix(faint_boost, 1.0, smoothstep(0.26, 0.64, light));
	float slit = air * (1.0 - cloud) * grade * faint_light;

	float streaks = horizon_noise(vec2((p.x + 0.35 * p.y) * 245.0, p.y * 24.0 + 4.2));
	float curtain = smoothstep(0.035, 0.18, air) * (1.0 - smoothstep(0.26, 0.62, air));
	curtain *= smoothstep(-0.23, -0.15, p.x) * (1.0 - smoothstep(0.41, 0.48, p.x));
	curtain *= (0.38 + 0.62 * streaks) * (1.0 - smoothstep(base - 0.002, base + 0.006, p.y));
	bank += vec3(0.008, 0.0085, 0.0095) * curtain;

	float warm_zone = smoothstep(0.34, 0.76, light) * air;
	float above = p.y - base;
	float underside = warm_zone * cloud * (0.63 + 0.72 * form)
		* smoothstep(-0.004, 0.002, above) * (1.0 - smoothstep(0.015, 0.029, above));
	float breaks = 0.25 * horizon_bank_transmission(p, form) * smoothstep(0.003, 0.006, above);
	// Farther into the deck the tint shifts hue at nearly constant display luma.
	vec3 tint = sqrt(bank) + vec3(0.075, -0.021, -0.012) * underside;
	bank = mix(bank + vec3(0.034, 0.001, 0.0) * underside, tint * tint,
		smoothstep(0.015, 0.021, p.y));
	return mix(sky_fill, bank + light * (amber * slit + horizon_fill * breaks), weight);
}
