float horizon_azimuth(vec3 sight) {
	return mod(atan(sight.x, sight.z) + 2.32 + 3.14159265, 6.28318531) - 3.14159265;
}

float horizon_strip_u(float azimuth) {
	// The painted peak (u = 0.565) sits at the former band's 0.142 rad peak.
	return 0.565 + (0.142 - azimuth) / radians(46.5);
}

// Mean alpha-weighted warm light from the bottom eight texel rows, in 48
// equal-width bins, normalized to the brightest bin. Shared with the cloud compute pass.
const float HORIZON_LIGHT_PROFILE[48] = float[48](
	0.0000, 0.0000, 0.0000, 0.0020, 0.0170, 0.0180, 0.0533, 0.1287,
	0.1385, 0.0366, 0.0008, 0.0000, 0.0004, 0.0031, 0.0868, 0.1342,
	0.0213, 0.0000, 0.0072, 0.1432, 0.1770, 0.0201, 0.0347, 0.0510,
	0.0728, 0.1950, 0.4025, 0.4536, 0.4478, 0.5569, 1.0000, 0.9717,
	0.5812, 0.6011, 0.6632, 0.6389, 0.4654, 0.2219, 0.3177, 0.1349,
	0.1253, 0.0436, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.0000
);

float horizon_openings(float azimuth) {
	float bin = clamp(horizon_strip_u(azimuth) * 48.0 - 0.5, 0.0, 47.0);
	int left = int(bin);
	return 0.08 * mix(HORIZON_LIGHT_PROFILE[left], HORIZON_LIGHT_PROFILE[min(left + 1, 47)], fract(bin));
}
