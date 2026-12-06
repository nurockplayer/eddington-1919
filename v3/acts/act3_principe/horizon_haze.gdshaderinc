#include "res://v3/acts/act3_principe/horizon_openings.gdshaderinc"

vec3 totality_horizon(vec3 sight, vec3 sky_fill, vec3 horizon_fill) {
	if (abs(sight.y) >= 0.080) {
		return sky_fill;
	}
	vec2 p = vec2(horizon_azimuth(sight), sight.y);
	float form = horizon_cloud_form(p);
	vec3 bank = horizon_bank(p, form);
	float weight = 1.0 - smoothstep(0.018, 0.080, abs(p.y));
	float diffuse_form = mix(form, 0.5 + 0.24 * (form - 0.5), smoothstep(0.012, 0.023, p.y));
	vec3 rain = mix(vec3(0.0043, 0.0048, 0.0063), vec3(0.0059, 0.0066, 0.0092), diffuse_form);
	vec3 cloud = mix(sky_fill, rain, weight);
	float slit = bank.x * smoothstep(-0.013, -0.003, p.y);
	float underside = bank.y * bank.z * (0.05 + 0.13 * form) * exp(-max(0.0, p.y - 0.005) * 111.0);
	return cloud + horizon_fill * horizon_light(p.x) * weight * (slit + underside);
}
