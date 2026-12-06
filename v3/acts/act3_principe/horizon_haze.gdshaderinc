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

	float base = 0.011 + 0.0028 * (horizon_noise(vec2(p.x * 18.0, 3.7)) - 0.5);
	float depth = max(0.0, base - p.y);
	// Shearing a height field tapers each tatter into the slit with its root
	// in the bank. No separate opacity spots can form below the base.
	float drift = p.x + depth * (0.80 + 25.0 * depth);
	float rag = 0.72 * horizon_noise(vec2(drift * 85.0 + 11.2, 6.7))
		+ 0.28 * horizon_noise(vec2(drift * 193.0 - 1.4, 0.8));
	float tatter = 0.025 * pow(smoothstep(0.39, 0.86, rag), 1.7);
	float cloud = smoothstep(-0.0015, 0.0011, p.y - base + tatter);

	float height = clamp((p.y + 0.0028) / (base + 0.0028), 0.0, 1.0);
	float grade = mix(1.08, 0.13, pow(height, 0.72)) * smoothstep(-0.010, -0.0028, p.y);
	vec3 amber = horizon_fill * mix(vec3(1.0), vec3(1.0, 0.65, 0.77), height);
	float slit = air * (1.0 - cloud) * grade;

	float streaks = horizon_noise(vec2((p.x + 1.4 * p.y) * 190.0, p.y * 24.0 + 4.2));
	float curtain = smoothstep(0.035, 0.18, air) * (1.0 - smoothstep(0.26, 0.62, air));
	curtain *= (0.38 + 0.62 * streaks) * (1.0 - smoothstep(base - 0.002, base + 0.006, p.y));
	bank += vec3(0.010, 0.012, 0.014) * curtain;
	slit *= 1.0 - 0.24 * curtain;

	float light = horizon_light(p.x);
	float warm_zone = smoothstep(0.34, 0.76, light) * air;
	float above = p.y - base;
	float underside = warm_zone * cloud * (0.63 + 0.72 * form)
		* smoothstep(-0.004, 0.002, above) * (1.0 - smoothstep(0.010, 0.027, above));
	float breaks = 0.25 * horizon_bank_transmission(p, form) * smoothstep(0.003, 0.006, above);
	bank += vec3(0.028, 0.006, 0.001) * underside;
	return mix(sky_fill, bank + light * (amber * slit + horizon_fill * breaks), weight);
}
