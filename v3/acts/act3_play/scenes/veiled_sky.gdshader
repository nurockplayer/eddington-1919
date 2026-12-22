shader_type sky;

uniform float cloud_time = 0.0;
uniform float transmission = 0.07;
uniform float contact = 0.0;

const vec3 SUN = vec3(-0.5463, 0.7009, 0.4584);

float hash(vec2 cell) {
	return fract(43758.54 * sin(dot(cell, vec2(127.1, 311.7))));
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), f.x), f.y);
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = vec3(0.16, 0.19, 0.24);
	} else {
		vec3 ray = EYEDIR;
		vec2 cloud_uv = ray.xz / (max(ray.y, 0.05) + 0.34);
		cloud_uv += vec2(0.0012, -0.00043) * cloud_time;
		float grain = noise(cloud_uv * 3.2) * 0.56 + noise(cloud_uv * 8.1) * 0.25
			+ noise(cloud_uv * 18.0) * 0.13 + noise(cloud_uv * 42.0) * 0.06;
		float veil = mix(0.92, 0.38, transmission) + (grain - 0.5) * 0.16;
		float horizon = exp(-max(ray.y, 0.0) * 16.0);
		vec3 sky_colour = mix(vec3(0.018, 0.026, 0.044), vec3(0.063, 0.076, 0.087), grain);
		sky_colour += vec3(0.14, 0.070, 0.033) * horizon * (0.55 + grain * 0.45);

		vec3 horizontal = normalize(cross(vec3(0, 1, 0), SUN));
		float dx = dot(ray - SUN, horizontal);
		float dy = dot(ray - SUN, cross(SUN, horizontal));
		float distance_to_sun = length(ray - SUN);
		float disc = 1.0 - smoothstep(0.0185, 0.0192, distance_to_sun);
		float wings = exp(-length(vec2(dx * 0.54, dy * 2.3)) * 27.0);
		float aureole = exp(-distance_to_sun * 11.0) * (0.06 + 0.10 * transmission);
		float corona = (wings + 1.9 * exp(-abs(distance_to_sun - 0.020) * 128.0))
			* (1.0 - disc) * (1.0 - veil);
		sky_colour += vec3(0.49, 0.57, 0.73) * (aureole + corona);
		sky_colour = mix(sky_colour, sky_colour * 0.59, disc * (1.0 - veil));
		if (contact > 0.0) {
			float uncovered = smoothstep(0.0184, 0.0194, length(vec2(dx + 0.009 * contact, dy)));
			float bead = exp(-length(vec2(dx - 0.0187, dy)) * 127.0) * exp(-contact * 4.2);
			sky_colour += vec3(1.0, 0.9, 0.71) * (2.3 * disc * uncovered + bead * 4.0);
			sky_colour += vec3(0.16, 0.17, 0.19) * contact * (0.5 + grain);
		}
		COLOR = sky_colour;
	}
}
