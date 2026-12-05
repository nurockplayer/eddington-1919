float horizon_azimuth(vec3 sight) {
	return mod(atan(sight.x, sight.z) + 2.32 + 3.14159265, 6.28318531) - 3.14159265;
}

float horizon_openings(float azimuth) {
	// Rain curtains cut across the full height of the light. Their spacing and
	// opacity determine how much of the continuous backlight reaches the sea.
	float long_slit = smoothstep(-0.53, -0.48, azimuth) * (1.0 - smoothstep(-0.095, -0.05, azimuth));
	float short_slit = smoothstep(0.025, 0.055, azimuth) * (1.0 - smoothstep(0.168, 0.202, azimuth));
	float narrow_slit = smoothstep(0.448, 0.472, azimuth) * (1.0 - smoothstep(0.545, 0.573, azimuth));
	return 0.75 * long_slit + 0.38 * short_slit + 0.098 * narrow_slit;
}
