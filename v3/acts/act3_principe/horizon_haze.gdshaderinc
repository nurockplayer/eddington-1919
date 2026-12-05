#include "res://v3/acts/act3_principe/horizon_openings.gdshaderinc"

vec3 totality_horizon(vec3 sight, vec3 sky_fill, vec3 horizon_fill) {
	float azimuth = horizon_azimuth(sight);
	float openings = horizon_openings(azimuth);
	// Tatters hang from the nearly level base independently of the curtains.
	float tatter = pow(0.5 + 0.5 * sin(azimuth * 61.0 + sin(azimuth * 23.0)), 3.0);
	float base = 0.0085 - 0.0032 * tatter - 0.0008 * sin(azimuth * 113.0);
	float cloud_edge = smoothstep(base - 0.0018, base + 0.0018, sight.y);
	float slit = (1.0 - cloud_edge) * smoothstep(-0.012, -0.005, sight.y);
	float underside = cloud_edge * exp(-max(0.0, sight.y - base) * 52.0);
	float bank = 1.0 - smoothstep(0.018, 0.080, abs(sight.y));
	float curtain = 0.85 + 0.15 * sin(azimuth * 39.0 + sin(azimuth * 17.0));
	vec3 cloud = mix(sky_fill, vec3(0.0045, 0.0046, 0.0056) * curtain, bank);
	return cloud + horizon_fill * openings * (slit + 0.040 * underside);
}
