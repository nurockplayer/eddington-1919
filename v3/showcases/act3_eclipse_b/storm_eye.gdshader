shader_type sky;

#include "eclipse_light.gdshaderinc"

uniform vec3 sun_direction;
uniform float eye_open;
uniform float totality;
uniform float beads;
uniform float diamond;
uniform float moon_offset;
uniform bool show_grid;

const float DISC = 0.049;

float star(vec2 p, vec2 center, float brightness) {
	vec2 d = abs(p - center);
	float core = exp(-dot(d, d) * 290000.0);
	float halo = exp(-length(d) * 300.0) * 0.24;
	float cross_glint = exp(-min(d.x, d.y) * 1950.0 - max(d.x, d.y) * 280.0);
	return brightness * (core + halo + cross_glint * 0.25);
}

vec3 contact_light(vec2 p, float limb, float moon, float theta) {
	vec3 light = vec3(1.0, 0.77, 0.44) * 8.0 * limb * (1.0 - moon);
	float arc = smoothstep(-0.67, 0.54, cos(theta));
	float scattered = pow(max(0.0, cos(theta * 39.0 + 0.8 * sin(theta * 11.0))), 11.0);
	float pearls = exp(-abs(length(p) - DISC * 0.977) * 950.0) * scattered * arc;
	light += beads * pearls * vec3(13.0, 7.8, 3.1);

	vec2 position = vec2((moon_offset <= 0.0 ? 1.0 : -1.0) * DISC, -0.004);
	vec2 flare = p - position;
	float flash = exp(-length(flare) * 370.0) * 39.0 + exp(-length(flare) * 51.0) * 2.2;
	float rays = exp(-abs(flare.x + flare.y * 0.37) * 560.0 - abs(flare.y) * 16.0);
	rays += 0.50 * exp(-abs(flare.y - flare.x * 0.19) * 582.0 - abs(flare.x) * 10.0);
	light += diamond * (flash + rays * 4.1) * vec3(1.0, 0.84, 0.59);
	return light;
}

vec3 corona(vec2 p, float theta, float outside, float visible_moon) {
	float r = length(p);
	float polar_warp = theta + 0.22 * sin(18.0 * r + theta * 4.0) + 0.008 * sin(TIME * 0.5);
	float fans = pow(abs(cos(polar_warp + 0.47)), 12.0) + 0.45 * pow(abs(cos(polar_warp * 2.0 - 0.51)), 9.0);
	float strands = 0.57 + 0.24 * sin(polar_warp * 56.0) + 0.16 * sin(polar_warp * 127.0);
	float loops = noise2(vec2(polar_warp * 13.0, r * 119.0 - TIME * 0.12));
	float skirt = exp(-outside * (22.0 - 11.0 * fans)) * (0.30 + strands * fans * (0.75 + loops));
	float inner = exp(-outside * 77.0) * (1.8 + 0.64 * strands);
	float edge = exp(-abs(r - DISC * 1.035) * 760.0) * (1.15 + 0.3 * sin(theta * 62.0));
	vec3 pearl = mix(vec3(0.33, 0.57, 0.95), vec3(1.0, 0.82, 0.61), 0.53 + 0.40 * sin(theta * 2.0 + outside * 31.0));
	vec3 light = pearl * (skirt + inner) + vec3(1.0, 0.92, 0.84) * edge;
	float prominences = pow(max(0.0, cos(theta + 2.12)), 280.0) + pow(max(0.0, cos(theta - 0.69)), 386.0);
	float arch = exp(-abs(r - DISC * (1.11 + 0.031 * sin(theta * 128.0))) * 530.0);
	light += vec3(3.6, 0.095, 0.16) * arch * prominences;
	return light * visible_moon;
}

void sky() {
	vec3 ray = normalize(EYEDIR);
	float sunward = max(0.0, dot(ray, sun_direction));
	vec3 horizon = horizon_light(ray, sun_direction, totality);
	vec3 blue = mix(vec3(0.074, 0.133, 0.200), vec3(0.008, 0.017, 0.041), totality);
	blue *= 1.0 + 0.57 * pow(sunward, 5.0) * exp(-abs(ray.y) * 4.0);
	if (AT_CUBEMAP_PASS) {
		COLOR = blue + horizon + vec3(0.57, 0.49, 0.41) * pow(sunward, 170.0);
	} else {
		vec2 p = eclipse_plane(ray, sun_direction);
		float r = length(p);
		float theta = atan(p.y, p.x + 0.000001);
		float moon = 1.0 - smoothstep(DISC * 1.024, DISC * 1.035, length(p - vec2(moon_offset, 0.0)));
		float limb = 1.0 - smoothstep(DISC * 0.990, DISC, r);
		float around = step(0.05, sunward);
		float outside = max(0.0, r - DISC * 1.025);
		vec3 clear_sky = blue + horizon;
		float starlight = star(p, vec2(-0.144, -0.087), 1.05);
		starlight += star(p, vec2(0.132, -0.115), 0.92);
		starlight += star(p, vec2(0.173, -0.132), 1.07);
		starlight += star(p, vec2(0.201, -0.106), 0.61);
		starlight += star(p, vec2(0.258, -0.114), 0.80);
		starlight += star(p, vec2(0.282, -0.140), 0.92);
		starlight += star(p, vec2(0.226, 0.094), 0.62);
		clear_sky += starlight * around * totality * vec3(0.73, 0.84, 1.0);
		clear_sky = mix(clear_sky, vec3(0.0013, 0.0022, 0.0054), moon * around);
		clear_sky += around * (contact_light(p, limb, moon, theta) + totality * corona(p, theta, outside, 1.0 - moon));

		// Perspective stretches the lower cloud bank into the horizon. A
		// separate silhouette field frays the opening around the lunar disc.
		vec2 winding = vec2(atan(ray.x, -ray.z + 0.000001), ray.y);
		vec2 wind = vec2(TIME * 0.051, -TIME * 0.018);
		vec2 field = winding * vec2(5.0, 12.6) + wind;
		vec2 bend = vec2(noise2(field * 0.8), noise2(field * 0.8 + vec2(7.3, 3.7)));
		field += (bend - 0.5) * 1.35;
		float fill = storm_field(field);
		float upwind = storm_field(field + vec2(-0.35, -0.24));
		float wisps = storm_field(field * vec2(1.0, 3.0) + vec2(14.3, 5.1));
		float round_eye = length((p + vec2(-0.008, 0.012)) * vec2(0.87, 1.27));
		float border = mix(0.029, 0.376, eye_open) + 0.088 * (fill - 0.5) + 0.047 * sin(theta * 5.0 - 0.6);
		float wall = smoothstep(-0.025, 0.066, round_eye - border);
		float eye = mix(1.0, wall, around);
		float low_bank = mix(0.42, 1.0, smoothstep(0.015, 0.15, ray.y));
		float thickness = smoothstep(0.24, 0.66, fill + 0.14 * wisps);
		float opacity = eye * low_bank * (0.19 + 0.80 * thickness);
		float silver = clamp((fill - upwind) * 2.6 + 0.21, 0.0, 0.95);
		float hot_edge = eye * exp(-max(0.0, round_eye - border) * 13.0) * around;
		float open_rim = hot_edge * mix(0.56, 1.0, totality) * (0.27 + silver + diamond * 0.45);
		vec3 cloud = mix(vec3(0.016, 0.022, 0.044), vec3(0.10, 0.135, 0.216), silver);
		cloud += open_rim * mix(vec3(0.47, 0.27, 0.16), vec3(0.62, 0.71, 0.91), smoothstep(0.08, 0.55, ray.y));
		cloud += horizon * (0.065 + 0.25 * silver);
		vec3 composition = mix(clear_sky, cloud, opacity);
		composition += open_rim * max(0.0, fill - upwind) * vec3(0.22, 0.28, 0.40);

		if (show_grid && around > 0.0) {
			vec2 deflected = p * (1.0 - 0.00195 / (dot(p, p) + 0.009));
			vec2 cell = abs(fract(deflected * 14.0 + 0.5) - 0.5);
			float lines = 1.0 - smoothstep(0.007, 0.020, min(cell.x, cell.y));
			composition += lines * (1.0 - smoothstep(0.16, 0.38, r)) * (1.0 - moon) * vec3(0.10, 0.37, 0.44);
		}
		COLOR = composition;
	}
}
