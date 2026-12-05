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
	float cosine = max(dot(ray, sun_direction), 0.0);
	float t = 0.29 / max(ray.y, 0.087);
	float step_length = 0.085 / max(ray.y, 0.24);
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
		vec3 bounce = vec3(0.20, 0.076, 0.039) * exp(-max(ray.y, 0.0) * 6.5)
			* horizon_opening(ray) * darkness;
		color += transmission * optical_depth * (slate + bite * rim * (0.75 + 3.5 * pow(cosine, 15.0)) + bounce);
		transmission *= 1.0 - optical_depth;
		t += step_length;
	}
	float cutoff = smoothstep(-0.016, 0.055, ray.y);
	// A second, far deck trails into the haze. It has no drawn plane edge.
	float vapour = billows(ray * vec3(8.4, 30.0, 8.4) + vec3(weather_time * 0.029, 13.0, 4.0));
	float skirt = smoothstep(0.45, 0.68, vapour - 0.3 * spread) * (1.0 - smoothstep(0.06, 0.31, ray.y));
	color += skirt * transmission * mix(vec3(0.16, 0.19, 0.21), vec3(0.057, 0.031, 0.038), darkness);
	return vec4(color * cutoff, (1.0 - transmission * (1.0 - skirt)) * cutoff);
}

vec3 corona(float r, float angle) {
	float p = angle + 0.19;
	float tilt = p + 0.062 * log(max(r, 1.0)) * sin(p * 3.0);
	float wings = pow(0.5 + 0.5 * cos(2.0 * tilt - 0.1), 2.6);
	float plumes = pow(0.5 + 0.5 * sin(tilt * 11.0 + cos(tilt * 3.0)), 2.1);
	float filigree = pow(0.5 + 0.5 * cos(tilt * 51.0 + 2.2 * sin(tilt * 17.0)
		+ 0.12 * sin(weather_time * 0.62 + tilt * 8.0)), 4.6);
	float strands = pow(0.5 + 0.5 * cos(tilt * 103.0 - sin(tilt * 9.0) * 3.0), 3.5);
	float h = max(r - 1.05, 0.0);
	float inner = 1.7 * exp(-h * 7.2);
	float outer = (0.13 + 1.03 * wings + 0.47 * plumes)
		* (0.35 + 0.66 * filigree + 0.28 * strands) * exp(-h * mix(2.9, 0.87, wings));
	float prominence = pow(max(cos(angle - 2.26), 0.0), 240.0) * 0.89
		+ pow(max(cos(angle + 0.66), 0.0), 490.0) * 0.54;
	prominence *= exp(-abs(h - 0.024 - 0.018 * sin(angle * 44.0)) * 28.0);
	return vec3(0.91, 0.97, 1.21) * inner + vec3(1.04, 0.98, 0.86) * outer
		+ vec3(2.6, 0.072, 0.21) * prominence;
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
			field += vec3(1.10, 0.54, 0.14) * (0.48 * stroke + 0.55 * exp(-tip * tip / 0.0000018));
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
	float flare = exp(-length(diamond) * 6.5);
	float halo = exp(-length(diamond) * 0.85);
	vec3 dispersion = vec3(exp(-length(diamond - vec2(0.024, 0.0)) * 15.0),
		exp(-length(diamond) * 18.0), exp(-length(diamond + vec2(0.029, 0.0)) * 15.0));
	float diffraction = exp(-abs(diamond.y + diamond.x * 0.11) * 37.0 - abs(diamond.x) * 1.96);
	float grazing = exp(-abs(r - 1.0) * 110.0) * valleys
		* smoothstep(0.59, 0.98, p.x * bead_side) * limb;
	vec3 color = base + star_field(ray, right, up);
	color *= mix(1.0, 0.040, (1.0 - limb) * smoothstep(0.16, 0.84, darkness));
	color += vec3(7.4, 5.3, 3.1) * photosphere * (1.0 + contact * 2.0);
	color += corona(r, angle) * limb * max(totality, contact * 0.42) * exp(-max(r - 4.0, 0.0));
	color += contact * (vec3(5.4, 2.65, 0.74) * (flare + 0.123 * halo)
		+ vec3(4.0, 3.1, 3.5) * dispersion + vec3(1.6, 0.86, 0.46) * diffraction
		+ vec3(14.0, 9.0, 3.0) * grazing);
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
