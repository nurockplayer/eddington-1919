shader_type sky;
render_mode use_quarter_res_pass;

#include "twilight.gdshaderinc"

uniform vec3 sun_direction;
uniform float cloud_gap;
uniform float totality;
uniform float contact;
uniform float moon_offset;
uniform bool lensing;
uniform vec4 hyades[14];

const float SOLAR_RADIUS = 0.026;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x),
			mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x),
			mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float billows(vec3 p) {
	return 0.53 * noise3(p) + 0.27 * noise3(p * 2.04 + 7.3)
		+ 0.14 * noise3(p * 4.18 - 3.1) + 0.06 * noise3(p * 8.27 + 2.8);
}

vec4 clouds(vec3 ray) {
	float visibility = smoothstep(0.025, 0.19, ray.y);
	if (visibility == 0.0) {
		return vec4(0.0);
	}
	// Intersect a spherical cloud base. The curved layer keeps the grazing path finite.
	const float PLANET_RADIUS = 40.0;
	const float CLOUD_HEIGHT = 0.29;
	float rise = PLANET_RADIUS * ray.y;
	float t = sqrt(rise * rise + CLOUD_HEIGHT * (2.0 * PLANET_RADIUS + CLOUD_HEIGHT)) - rise;
	visibility /= 1.0 + 0.13 * t * t;
	float step_length = 0.085 / sqrt(ray.y * ray.y + 0.0576);
	float cosine = max(dot(ray, sun_direction), 0.0);
	float spread = pow(cosine, 29.0) * cloud_gap;
	vec3 color = vec3(0.0);
	float transmission = 1.0;
	for (int i = 0; i < 12; i++) {
		vec3 p = ray * t * vec3(3.8, 2.8, 3.8);
		p += vec3(-weather_time * 0.046, 1.2, weather_time * 0.017);
		float n = billows(p);
		float profile = sin(PI * (float(i) + 0.6) / 12.6);
		float density = smoothstep(0.40, 0.76, n + 0.12 * profile - 0.42 * spread);
		float optical_depth = min(density * step_length * 3.45, 0.86);
		float bite = max(n - billows(p + sun_direction * 0.26) + 0.048, 0.0);
		vec3 slate = mix(vec3(0.062, 0.095, 0.146), vec3(0.011, 0.017, 0.030), darkness);
		vec3 rim = mix(vec3(0.69, 0.79, 0.88), vec3(0.44, 0.46, 0.67), darkness);
		rim += vec3(1.95, 0.86, 0.39) * contact;
		vec3 bounce = vec3(0.10, 0.038, 0.020) * exp(-ray.y * 6.5) * darkness;
		color += transmission * optical_depth * (slate + bite * rim * (0.75 + 3.5 * pow(cosine, 15.0)) + bounce);
		transmission *= 1.0 - optical_depth;
		t += step_length;
	}
	return vec4(color, 1.0 - transmission) * visibility;
}

vec3 corona(float r, float angle) {
	float h = max(r - 1.05, 0.0);
	float tilt = angle + 0.16;
	float flow = tilt + 0.24 * log(1.0 + h) * sin(2.0 * tilt + 0.52);
	float equator = pow(abs(cos(flow)), 3.0);
	float east = pow(max(cos(flow - 0.23), 0.0), 12.0);
	float west = pow(max(-cos(flow + 0.28), 0.0), 10.0);
	float feathers = 0.88 + 0.12 * cos(11.0 * flow + 1.8 * sin(4.0 * flow) + 1.2 * h);
	float plumes = (1.0 - equator) * (0.76 + 0.24 * cos(8.0 * flow + sin(3.0 * flow)));
	float inner = 1.45 * exp(-h * 6.8);
	float middle = (0.17 + 0.38 * plumes) * exp(-h * 2.8);
	float streamers = (0.31 * equator + 0.61 * east + 0.49 * west)
		* feathers * exp(-h * mix(1.9, 0.83, equator));
	float prominence = 0.8 * pow(max(cos(angle - 2.26), 0.0), 280.0)
		+ 0.53 * pow(max(cos(angle + 0.66), 0.0), 400.0);
	float arch = (r - 1.102 - 0.027 * cos(angle * 23.0)) / 0.039;
	prominence *= exp(-arch * arch);
	return vec3(0.92, 0.99, 1.15) * inner + vec3(0.66, 0.76, 1.0) * middle
		+ vec3(1.0, 0.96, 0.87) * streamers + vec3(1.9, 0.035, 0.12) * prominence;
}

float line_at(float value, float width) {
	return 1.0 - smoothstep(width * 0.48, width, abs(value));
}

vec3 gravity(vec2 p, float r) {
	float grid_radius = max(r, 1.12);
	vec2 warped = p * (1.0 - 0.43 / (grid_radius * grid_radius));
	vec2 cells = fract(warped / 0.67 + 0.5) - 0.5;
	float grid = line_at(min(abs(cells.x), abs(cells.y)), 0.019);
	float arcs = line_at(r - 1.66, 0.015) + 0.7 * line_at(r - 3.21, 0.016)
		+ 0.44 * line_at(r - 4.66, 0.020);
	float fade = smoothstep(1.11, 1.49, r) * exp(-r * r * 0.019);
	float drift = 0.76 + 0.24 * sin(weather_time * 1.25 - r * 1.8);
	return vec3(0.87, 0.40, 0.105) * fade * (0.19 * grid * drift + 0.26 * arcs);
}

vec3 star_field(vec3 ray, vec3 right, vec3 up) {
	vec3 field = vec3(0.0);
	for (int i = 0; i < 14; i++) {
		vec3 position = hyades[i].xyz;
		float strength = hyades[i].w;
		float d = length(ray - position);
		float pin = exp(-d * d / 0.00000105) + 0.19 * exp(-d * d / 0.0000086);
		field += pin * strength * mix(vec3(0.79, 0.89, 1.16), vec3(1.0, 0.68, 0.31), step(12.5, float(i)));
		if (lensing) {
			vec3 radial = normalize(position - sun_direction * dot(position, sun_direction));
			float bend = 0.022 / max(length(position - sun_direction) * 11.0, 0.44);
			float along = dot(ray - position, radial);
			vec3 tangent = normalize(cross(radial, position));
			float side = dot(ray - position, tangent);
			float stroke = line_at(side - 1.1 * along * along, 0.00095);
			stroke *= smoothstep(0.0, 0.0016, along) * (1.0 - smoothstep(bend * 0.8, bend, along));
			float tip = length(ray - normalize(position + radial * bend));
			float newton = length(ray - normalize(position + radial * (bend * 0.87 / 1.75)));
			field += vec3(1.10, 0.54, 0.14) * (0.48 * stroke + 0.55 * exp(-tip * tip / 0.0000018));
			field += vec3(0.43, 0.80, 1.17) * 0.64 * line_at(newton - 0.0014, 0.00075);
		}
	}
	vec2 coords = vec2(dot(ray, right), dot(ray, up)) * 131.0;
	vec2 cell = floor(coords);
	float seed = hash31(vec3(cell, 74.0));
	float faint = exp(-dot(fract(coords) - 0.5, fract(coords) - 0.5) * 96.0);
	faint *= smoothstep(0.93, 1.0, seed) * smoothstep(0.12, 0.5, ray.y)
		* smoothstep(0.16, 0.27, length(ray - sun_direction));
	return (field + vec3(0.16, 0.22, 0.38) * faint) * totality;
}

vec3 celestial(vec3 ray, vec3 base) {
	vec3 right = normalize(cross(sun_direction, vec3(0, 1, 0)));
	vec3 up = cross(right, sun_direction);
	float facing = dot(ray, sun_direction);
	if (facing < 0.42) {
		return base;
	}
	vec2 p = vec2(dot(ray, right), dot(ray, up)) / (SOLAR_RADIUS * facing);
	float r = length(p);
	float angle = atan(p.y, p.x);
	float moon = length(p - vec2(moon_offset, -0.095 * moon_offset));
	float limb = smoothstep(1.047, 1.066, moon);
	float photosphere = (1.0 - smoothstep(0.981, 1.002, r)) * limb;
	float bead_side = -sign(moon_offset);
	// Valleys in the grazing lunar limb separate the last traces of photosphere.
	float valleys = smoothstep(0.30, 0.81, cos(angle * 79.0 + sin(angle * 17.0) * 2.0));
	vec2 diamond = p - vec2(bead_side * 0.958, 0.285 * bead_side);
	float diamond_radius = length(diamond);
	float flare = exp(-diamond_radius * diamond_radius * 140.0);
	float halo = 0.48 * exp(-diamond_radius * 4.1) + 0.083 * exp(-diamond_radius * 1.35);
	vec2 lens = diamond * vec2(0.53, 27.0);
	float diffraction = exp(-dot(lens, lens));
	float grazing = exp(-abs(r - 1.0) * 110.0) * valleys
		* smoothstep(0.59, 0.98, p.x * bead_side) * limb;
	vec3 color = base + star_field(ray, right, up);
	color = mix(color, vec3(0.001, 0.0014, 0.0023), (1.0 - limb) * smoothstep(0.16, 0.84, darkness));
	color += vec3(7.4, 5.3, 3.1) * photosphere * (1.0 + contact * 0.45);
	color += corona(r, angle) * limb * max(totality, contact * 0.42) * exp(-max(r - 4.0, 0.0));
	color += contact * (vec3(26.0, 22.0, 16.0) * flare + vec3(4.0, 2.8, 1.9) * halo
		+ vec3(0.62, 0.52, 0.76) * diffraction + vec3(9.0, 5.8, 2.4) * grazing);
	if (lensing) {
		color += gravity(p, r);
	}
	return color;
}

void sky() {
	vec3 ray = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		float cosine = dot(ray, sun_direction);
		COLOR = clear_sky(ray);
		if (cosine > 0.94) {
			vec3 right = normalize(cross(sun_direction, vec3(0, 1, 0)));
			vec3 up = cross(right, sun_direction);
			vec2 p = vec2(dot(ray, right), dot(ray, up)) / (SOLAR_RADIUS * cosine);
			float r = length(p);
			float disk = 1.0 - smoothstep(0.95, 1.06, r);
			COLOR *= 1.0 - disk * totality;
			COLOR += corona(r, atan(p.y, p.x)) * smoothstep(1.02, 1.12, r) * totality;
			COLOR += vec3(2.7, 2.3, 1.95) * exp(-r * 0.70) * (1.0 - totality);
		}
	} else if (AT_QUARTER_RES_PASS) {
		vec4 volume = clouds(ray);
		COLOR = volume.rgb;
		ALPHA = volume.a;
	} else {
		vec4 volume = QUARTER_RES_COLOR;
		COLOR = celestial(ray, clear_sky(ray)) * (1.0 - volume.a) + volume.rgb;
	}
}
