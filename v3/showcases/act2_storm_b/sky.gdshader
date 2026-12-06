shader_type sky;

uniform float storm_time = 0.0;
uniform float lightning = 0.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + 1.0), f.x), f.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float weight = 0.53;
	for (int i = 0; i < 5; i++) {
		value += weight * noise(p);
		p = mat2(vec2(1.66, 1.28), vec2(-1.28, 1.66)) * p + 1.2;
		weight *= 0.51;
	}
	return value;
}

float star(vec2 p, vec2 center, float radius) {
	float d = length(p - center);
	return exp(-d * d / (radius * radius)) + 0.15 * exp(-d / (radius * 2.7));
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		float horizon = exp(-abs(EYEDIR.y) * 4.8);
		float west = pow(max(0.0, dot(EYEDIR, normalize(vec3(-0.19, 0.12, -0.95)))), 11.0);
		COLOR = vec3(0.012, 0.032, 0.061) + horizon * vec3(0.061, 0.132, 0.189)
			+ west * vec3(0.38, 0.148, 0.041)
			+ lightning * vec3(0.074, 0.172, 0.35);
	} else {
		vec3 dir = normalize(EYEDIR);
		float elevation = max(dir.y, 0.0);
		vec3 aperture = normalize(vec3(0.84, 0.45, 0.32));
		vec3 right = normalize(vec3(-aperture.z, 0.0, aperture.x));
		vec3 up = cross(right, aperture);
		vec2 arc = vec2(dot(dir, right), dot(dir, up));
		vec2 weather = vec2(atan(dir.z, dir.x) * 2.1, elevation * 4.8);
		vec2 drift = vec2(storm_time * 0.009, -storm_time * 0.003);
		float structure = fbm(weather * 2.8 + drift);
		float rift_extent = length((arc + vec2(structure - 0.49, 0.0) * 0.10) * vec2(3.5, 5.7));
		float rift = (1.0 - smoothstep(0.56, 1.06, rift_extent))
			* smoothstep(0.74, 0.98, dot(aperture, dir));
		float haze = exp(-elevation * 8.4);
		vec3 zenith = mix(vec3(0.005, 0.014, 0.039), vec3(0.049, 0.123, 0.172), haze);
		float wisps = fbm(weather * vec2(2.3, 4.4) + vec2(structure * 1.7, structure) - drift);
		float cloud = smoothstep(0.24, 0.67, structure * 0.75 + wisps * 0.44 - rift * 0.66);
		float cloud_rim = max(0.0, cloud - smoothstep(0.37, 0.68, structure + wisps * 0.14)) * 0.9;
		vec3 bolt_direction = normalize(vec3(151.0, 43.0, 106.0));
		float bolt_light = pow(max(0.0, dot(bolt_direction, dir)), 12.0);
		vec3 cloud_color = mix(vec3(0.010, 0.016, 0.029), vec3(0.092, 0.150, 0.211),
			clamp(haze * 0.74 + wisps * 0.37 + cloud_rim * 0.44, 0.0, 1.0));
		cloud_color += (cloud_rim * 0.21 + rift * cloud * 0.12) * vec3(0.30, 0.52, 0.77);
		cloud_color += lightning * (0.045 + bolt_light * (0.15 + cloud_rim * 0.32))
			* vec3(0.37, 0.62, 1.0);
		vec3 color = mix(zenith, cloud_color, cloud);

		// Crux: Acrux, Gacrux, Mimosa, Delta, and the fainter Epsilon.
		float crux = star(arc, vec2(0.026, -0.071), 0.0037) * 1.43
			+ star(arc, vec2(-0.015, 0.072), 0.0036) * 1.10
			+ star(arc, vec2(0.070, 0.025), 0.0035) * 1.22
			+ star(arc, vec2(-0.060, 0.006), 0.0032) * 0.86
			+ star(arc, vec2(0.017, -0.027), 0.0025) * 0.52;
		vec2 star_grid = arc * vec2(227.0, 209.0);
		vec2 cell = floor(star_grid);
		float abundance = hash(cell + 199.0);
		vec2 center = vec2(hash(cell), hash(cell + 32.9)) * 0.58 + 0.21;
		float field = star(fract(star_grid), center, 0.047 + abundance * 0.055)
			* smoothstep(0.64, 0.99, abundance);
		color += rift * (1.0 - cloud) * (field * 0.60 + crux * 2.01) * vec3(0.65, 0.83, 1.0);
		color = mix(color, vec3(0.031, 0.077, 0.110), smoothstep(0.01, 0.14, -dir.y));
		COLOR = color;
	}
}
