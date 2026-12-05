uniform float darkness;
uniform float weather_time;

float horizon_opening(vec3 ray) {
	// A continuous twilight source behind irregular gaps in the low cloud bank.
	float coast = sin(ray.x * 13.0 + ray.z * 18.0) * 0.5
		+ sin(ray.z * 29.0 - ray.x * 7.0 + 0.9) * 0.27
		+ sin(ray.x * 47.0 + ray.z * 23.0) * 0.13;
	return mix(0.13, 1.0, smoothstep(-0.26, 0.42, coast));
}

vec3 clear_sky(vec3 ray) {
	float altitude = max(ray.y, 0.0);
	vec3 daylight = mix(vec3(0.32, 0.42, 0.48), vec3(0.085, 0.155, 0.245),
		pow(altitude, 0.42));
	vec3 eclipse = mix(vec3(0.045, 0.047, 0.080), vec3(0.006, 0.010, 0.033),
		pow(altitude, 0.34));
	float haze = exp(-altitude * 23.0);
	float aperture = horizon_opening(ray);
	vec3 amber = vec3(1.20, 0.35, 0.083) * aperture * haze
		+ vec3(0.17, 0.035, 0.022) * exp(-altitude * 8.0) * aperture;
	return mix(daylight, eclipse + amber, darkness);
}
