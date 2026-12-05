uniform float darkness;
uniform float weather_time;

vec3 clear_sky(vec3 ray) {
	float altitude = max(ray.y, 0.0);
	vec3 daylight = mix(vec3(0.32, 0.42, 0.48), vec3(0.085, 0.155, 0.245),
		pow(altitude, 0.42));
	vec3 eclipse = mix(vec3(0.045, 0.047, 0.080), vec3(0.006, 0.010, 0.033),
		pow(altitude, 0.34));
	float elevation_squared = ray.y * ray.y;
	float haze = exp(-576.0 * elevation_squared);
	vec3 amber = vec3(0.55, 0.136, 0.029) * haze
		+ vec3(0.12, 0.027, 0.015) * exp(-81.0 * elevation_squared);
	return mix(daylight, eclipse + amber, darkness);
}
