vec3 totality_horizon(vec3 sight, vec3 sky_fill, vec3 horizon_fill) {
	// Three breaks in the distant bank, in world azimuth.
	float azimuth = mod(atan(sight.x, sight.z) + 2.32 + PI, TAU) - PI;
	float west = 1.0 - smoothstep(0.065, 0.19, abs(azimuth + 0.51));
	float centre = 1.0 - smoothstep(0.08, 0.225, abs(azimuth + 0.035));
	float east = 1.0 - smoothstep(0.038, 0.13, abs(azimuth - 0.43));
	float gap = max(max(west, centre), east);
	float light = 0.75 * west + 0.38 * centre + 0.098 * east;
	// The ragged cloud base descends through the gap where rain reaches the sea.
	float ragged = 0.58 * sin(azimuth * 53.0)
		+ 0.29 * sin(azimuth * 101.0 + 1.6) + 0.13 * sin(azimuth * 239.0);
	float base = mix(-0.010, 0.017 + 0.008 * ragged, gap);
	float transmittance = (1.0 - smoothstep(base - 0.005, base + 0.003, sight.y))
		* smoothstep(-0.019, -0.005, sight.y);
	float bank = 1.0 - smoothstep(0.018, 0.080, abs(sight.y));
	float underside = gap * (1.0 - smoothstep(0.0, 0.042, abs(sight.y - base)));
	vec3 cloud = mix(sky_fill, vec3(0.0040, 0.0038, 0.0044), bank);
	return cloud + horizon_fill * (0.022 * underside + light * transmittance);
}
