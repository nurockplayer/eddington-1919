float horizon_break(vec3 sight) {
	float azimuth = atan(sight.x, sight.z);
	float opening = 0.029 + 0.004 * sin(azimuth * 12.0) + 0.002 * sin(azimuth * 29.0);
	return (0.81 + 0.12 * sin(azimuth * 7.0 + 0.5))
		* (1.0 - smoothstep(0.003, opening, abs(sight.y)));
}
