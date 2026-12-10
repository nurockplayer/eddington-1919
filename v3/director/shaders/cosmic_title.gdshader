shader_type sky;

// Dyson, Eddington and Davidson (1920), Table I, doi:10.1098/rsta.1920.0009.
// Offsets on the Sun-centred tangent plane in units of 50 arcminutes, and photographic magnitude.
const vec3 HYADES[13] = {
	vec3(0.026, -0.200, 7.0), vec3(1.079, -0.328, 5.8), vec3(0.348, 0.360, 5.5),
	vec3(0.334, 0.472, 4.5), vec3(-0.160, -1.107, 6.0), vec3(-0.587, 1.099, 4.5),
	vec3(-0.707, -0.864, 7.0), vec3(-0.727, -1.040, 7.0), vec3(-0.483, -1.303, 7.0),
	vec3(0.860, 1.321, 5.5), vec3(-1.261, -0.160, 5.5), vec3(-1.311, -0.918, 5.5),
	vec3(0.089, 1.007, 8.0)
};
// Reframe the original chart from the 2.65° sky camera into the 42° armillary camera.
const float CHART_UNIT = 0.2413807;
const vec2 ECLIPSE_DIRECTION = vec2(0.0, -0.24 / 8.95);
const float SOLAR_RADIUS = 0.31553;
const float MOON_RADIUS = SOLAR_RADIUS * 1.066;
// 1.75 arcseconds at the limb. A 24x display gain makes the shift visible in the title.
const float LENS = (1.75 / 3000.0) * SOLAR_RADIUS * 24.0;

void sky() {
	COLOR = vec3(0.0025, 0.0045, 0.011);
	if (!AT_CUBEMAP_PASS && EYEDIR.z < 0.0) {
		vec2 field = (EYEDIR.xy / -EYEDIR.z - ECLIPSE_DIRECTION) / CHART_UNIT;
		float r = length(field);
		float pixel = max(fwidth(r), 0.0001);
		float limb = r - MOON_RADIUS;
		float disc = smoothstep(-pixel, pixel, limb);
		float a = atan(field.y, field.x);
		float d = max(limb, 0.0);

		// A brighter inner rim, uneven equatorial wings, and shorter polar plumes.
		float wings = pow(abs(cos(a - 0.31)), 6.0) * (0.73 + 0.27 * cos(a));
		float plumes = 0.70 + 0.16 * cos(29.0 * a + 3.0 * sin(7.0 * a))
			+ 0.14 * cos(49.0 * a + 28.0 * d);
		float corona = 0.34 * exp(-d * 35.0)
			+ 0.25 * plumes * exp(-d / (0.032 + 0.14 * wings));
		float prominence_angle = (a - 1.95) * 26.0;
		float prominence = exp(-prominence_angle * prominence_angle - d * 98.0);

		// Trace each apparent direction back to the unbent star field.
		vec2 source = field - field * (LENS / max(dot(field, field), MOON_RADIUS * MOON_RADIUS));
		float starlight = 0.0;
		float core = max(0.0024, 0.65 * pixel);
		for (int i = 0; i < HYADES.length(); i++) {
			vec2 offset = source - HYADES[i].xy;
			float distance_sq = dot(offset, offset) / (core * core);
			float intensity = pow(2.512, 4.5 - HYADES[i].z);
			starlight += intensity * (0.94 * exp(-distance_sq) + 0.06 * exp(-distance_sq * 0.12));
		}
		vec3 sky_color = COLOR + vec3(0.59, 0.73, 0.95) * corona
			+ vec3(0.21, 0.055, 0.02) * prominence + vec3(0.82, 0.9, 1.0) * starlight;
		COLOR = mix(vec3(0.00045, 0.00055, 0.00085), sky_color, disc);
	}
}
