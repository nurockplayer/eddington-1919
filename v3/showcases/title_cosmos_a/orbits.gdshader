shader_type particles;
render_mode disable_force, disable_velocity;

float random(float x) {
	return fract(sin(x * 78.233) * 43758.5453);
}

void start() {
	float id = float(INDEX + 1u);
	CUSTOM = vec4(random(id), random(id + 102.0), random(id + 79.0), random(id + 222.0));
}

void process() {
	float semimajor = mix(1.14, 5.8, pow(CUSTOM.x, 1.7));
	float eccentricity = mix(0.16, 0.63, CUSTOM.y);
	float t = TIME * 0.14 / pow(semimajor, 1.5);
	float mean_anomaly = CUSTOM.z * TAU + t;
	float eccentric_anomaly = mean_anomaly;
	for (int i = 0; i < 3; i++) {
		eccentric_anomaly -= (eccentric_anomaly - eccentricity * sin(eccentric_anomaly) - mean_anomaly)
			/ (1.0 - eccentricity * cos(eccentric_anomaly));
	}
	vec2 p = semimajor * vec2(cos(eccentric_anomaly) - eccentricity,
		sqrt(1.0 - eccentricity * eccentricity) * sin(eccentric_anomaly));
	// Exaggerated apsidal drift makes perihelion precession visible on the menu.
	float apsis = CUSTOM.y * TAU + t * 0.038;
	p = mat2(vec2(cos(apsis), sin(apsis)), vec2(-sin(apsis), cos(apsis))) * p;
	float tilt = (CUSTOM.w - 0.5) * 1.9;
	float depth = sin(tilt) * p.y;
	float size = mix(0.28, 1.4, pow(CUSTOM.w, 3.0));
	TRANSFORM = mat4(vec4(size, 0, 0, 0), vec4(0, size, 0, 0), vec4(0, 0, size, 0),
		vec4(p.x, cos(tilt) * p.y, depth, 1));
	float intensity = 0.29 + 0.33 * pow(0.5 + 0.5 * sin(mean_anomaly * 5.0 + CUSTOM.w * TAU), 3.0);
	COLOR = vec4(1.0, mix(0.45, 0.82, CUSTOM.x), mix(0.19, 0.55, CUSTOM.x), intensity);
}
