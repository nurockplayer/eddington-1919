shader_type sky;

#include "res://v3/acts/act3_principe/sky3d_atmosphere.gdshaderinc"
#include "res://v3/acts/act3_principe/horizon_haze.gdshaderinc"

uniform vec3 sky_zenith;
uniform vec3 sky_horizon;
uniform float daylight;
uniform bool totality;
uniform float corona_scale = 1.0;
uniform float inner_corona_gain = 1.0;
uniform float corona_visibility = 0.0;
uniform vec2 arrival_sky_gain = vec2(1.0);
uniform float diamond;
// Energy, Gaussian width, taper start and cutoff (radii relative to the Sun).
uniform vec4 ingress_flare;
uniform vec3 sun_direction;
uniform vec3 celestial_east;
uniform vec3 celestial_north;
uniform float sun_radius;
uniform float moon_radius;
uniform vec2 moon_offset;
uniform vec4 coronal_axes;
uniform float prominence_pa;

float angle_from(float pa, float axis) {
	return atan(sin(pa - axis), cos(pa - axis));
}

float wing(float pa, float axis, float width) {
	float a = angle_from(pa, axis) / width;
	return exp(-a * a);
}

vec3 corona(vec2 point, float r) {
	float a = atan(point.x, point.y);
	float height = max(0.0, r - 1.0);
	float east = wing(a, coronal_axes.x + 0.12 * height, 0.31) * exp(-height * 0.83);
	float west = wing(a, coronal_axes.y - 0.10 * height, 0.45) * exp(-height * 0.67);
	float striation = 0.65 + 0.20 * cos(a * 29.0 + height * 2.0) + 0.15 * cos(a * 57.0);
	float north = wing(a, coronal_axes.z, 0.44) * exp(-height * 2.9);
	float plume_angle = angle_from(a, coronal_axes.z);
	north *= (1.0 - smoothstep(0.49, 0.56, abs(plume_angle)))
		* pow(0.5 + 0.5 * cos(plume_angle * 52.0 - height), 3.0);
	float south = wing(a, coronal_axes.w, 0.29) * exp(-height * 1.4);
	float outer = (0.54 * east + 0.62 * west) * striation + north * 0.30 + south * 0.23;
	float inner = 0.13 * (1.0 - smoothstep(0.0, 0.5, height));
	float rim = 1.0 - smoothstep(3.8, 5.4, r);
	float u = angle_from(prominence_pa + 0.035, a) / 0.68;
	float arch = sin(PI * clamp(u, 0.0, 1.0));
	float crest = 1.02 + 0.23 * arch;
	float thread = exp(-abs(r - crest) * 55.0) + 0.5 * exp(-abs(r - crest + 0.065 * arch) * 45.0);
	vec3 prominence = vec3(1.35, 0.19, 0.37) * thread * smoothstep(0.0, 0.4, arch);
	return vec3(0.82, 0.90, 1.0) * (inner + outer) * rim + prominence;
}

void sky() {
	vec3 dir = EYEDIR;
	float altitude = abs(dir.y);
	float edge_width = 0.00075;
	if (!AT_CUBEMAP_PASS) {
		edge_width = 1.5 * length(vec2(dFdx(dir.y), dFdy(dir.y)));
	}
	vec3 sky_light = totality_bank(dir, horizon_twilight) * horizon_shadow.y;
	if (arrival_sky_gain.x != 1.0) {
		sky_light *= mix(1.0, arrival_sky_gain.x, smoothstep(0.15, 0.30, altitude));
	}
	vec3 night_bank = sky_light;
	float solar_distance = distance(dir, sun_direction);
	float shadow = horizon_shadow.x;
	if (shadow < 1.0) {
		vec3 air = mix(sky_zenith, sky_horizon, exp(-altitude * 24.0));
		air = mix(air, daylight * sky3d_daylight(dir, sun_direction), 0.32);
		air *= arrival_sky_gain.y;
		sky_light = mix(air, sky_light, shadow);
	}
	if (horizon_closure > 0.0) {
		float bank = 1.0 - smoothstep(0.048, 0.24, altitude);
		sky_light = paint_horizon(sky_light, dir, edge_width, bank, night_bank, horizon_returning);
	}
	COLOR = sky_light;

	// Take derivatives before branching. Every solar feature has finite support
	// well inside the shaded patch, including the diamond bead.
	if (!AT_CUBEMAP_PASS) {
		float pixel = max(length(dFdx(dir)), length(dFdy(dir)));
		if (solar_distance < sun_radius * 6.0) {
			vec2 point = vec2(dot(dir, celestial_east), dot(dir, celestial_north)) / sun_radius;
			float r = length(point);
			float moon_r = length(point - moon_offset);
			float aa = max(0.025, pixel / sun_radius * 0.65);
			if (totality) {
				float moon = 1.0 - smoothstep(moon_radius - aa, moon_radius + aa, moon_r);
				float limb = smoothstep(0.0, 0.20, moon_r - moon_radius);
				if (corona_scale < 1.0) {
					vec2 bead = -normalize(moon_offset);
					vec2 growing = bead + (point - bead) / corona_scale;
					COLOR = mix(sky_light, sky_light * 0.42, moon * corona_scale)
						+ corona(growing, length(growing)) * limb * corona_scale;
				} else {
					COLOR = mix(sky_light, sky_light * 0.42, moon) + corona(point, r) * limb;
				}
				if (inner_corona_gain > 1.0 && r < 2.0) {
					// Reveal the full lunar disc and the inner corona at contact.
					// Blend into the arriving streamers beyond the close limb.
					vec3 inner = mix(sky_light, sky_light * 0.42, moon)
						+ corona(point, r) * limb * inner_corona_gain;
					COLOR = mix(COLOR, inner, 1.0 - smoothstep(1.45, 2.0, r));
				}
			} else {
				if (corona_visibility > 0.0) {
					float moon = 1.0 - smoothstep(moon_radius - aa, moon_radius + aa, moon_r);
					float limb = smoothstep(0.0, 0.20, moon_r - moon_radius);
					COLOR = mix(sky_light, sky_light * 0.42, moon * corona_visibility)
						+ corona(point, r) * limb * corona_visibility * horizon_shadow.y;
				}
				float sun_edge = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
				float fringe = min(sun_edge, smoothstep(moon_radius - aa, moon_radius + aa, moon_r));
				// Subtract coincident edge coverage so a hairline stays a crescent.
				float cut = max(0.0, min(fringe, (moon_r - r + 1.0 - moon_radius) / (2.0 * aa)));
				COLOR += vec3(0.96, 0.91, 0.80) * cut * (diamond > 0.0 ? 0.0 : 1.0);
				if (diamond > 0.0) {
					float bead = length(point + normalize(moon_offset));
					float falloff = exp(-bead * bead / 0.24);
					COLOR += vec3(1.0, 0.93, 0.79) * 2.5 * diamond * falloff;
					if (ingress_flare.x > 0.0 && bead < ingress_flare.w) {
						float radius = bead / ingress_flare.y;
						float taper = 1.0 - smoothstep(ingress_flare.z, ingress_flare.w, bead);
						COLOR += vec3(0.82, 0.87, 0.87) * ingress_flare.x * exp(-radius * radius) * taper;
					}
				}
			}
		}
	}
}
