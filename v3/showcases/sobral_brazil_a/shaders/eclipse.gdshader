shader_type sky;
#include "hyades.gdshaderinc"

uniform vec3 sun_direction = vec3(-0.27, 0.42, -0.87);
uniform float moon_offset = 2.52;
uniform float daylight : hint_range(0.0, 1.0) = 1.0;
uniform float totality : hint_range(0.0, 1.0) = 0.0;

float air_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sobral_hash(i), sobral_hash(i + vec2(1.0, 0.0)), f.x),
		mix(sobral_hash(i + vec2(0.0, 1.0)), sobral_hash(i + vec2(1.0)), f.x), f.y);
}

void sky() {
	vec3 direction = normalize(sun_direction);
	vec3 right = normalize(cross(direction, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, direction);
	vec2 p = vec2(dot(EYEDIR, right), dot(EYEDIR, up)) / 0.024;
	float facing = max(0.0, dot(EYEDIR, direction));
	float altitude = max(EYEDIR.y, 0.0);
	float horizon = exp(-altitude * 7.4);
	float haze = pow(facing, 14.0);

	vec3 day = mix(vec3(0.098, 0.277, 0.512), vec3(0.96, 0.56, 0.245), horizon);
	day += vec3(0.48, 0.29, 0.13) * haze * (0.42 + 0.58 * horizon);
	vec3 night = vec3(0.0018, 0.0039, 0.010) + vec3(0.074, 0.031, 0.014) * pow(horizon, 2.9);
	vec3 color = mix(night, day, daylight);
	if (!AT_CUBEMAP_PASS) {
		vec2 air = EYEDIR.xz * (3.1 / (altitude + 0.24));
		float cloud = air_noise(air) * 0.57 + air_noise(air * 2.17) * 0.31 + air_noise(air * 5.13) * 0.12;
		color += vec3(0.56, 0.33, 0.19) * smoothstep(0.59, 0.82, cloud)
			* smoothstep(0.0, 0.12, altitude) * (1.0 - smoothstep(0.14, 0.52, altitude)) * daylight;
		if (totality > 0.0 && EYEDIR.y > 0.015) {
			vec2 grid = SKY_COORDS * vec2(320.0, 160.0);
			vec2 cell = floor(grid);
			float seed = sobral_hash(cell);
			vec2 center = 0.25 + 0.5 * vec2(sobral_hash(cell + 9.0), sobral_hash(cell + 27.0));
			float star = exp(-length(fract(grid) - center) * 28.0) * step(0.94, seed);
			color += vec3(0.32, 0.48, 0.77) * star * totality;
		}
	}

	if (facing > 0.96) {
		float r = length(p);
		float angle = atan(p.y, p.x);
		float moon = length(p - vec2(moon_offset, moon_offset * 0.20));
		float occlusion = 1.0 - smoothstep(1.000, 1.026, moon);
		float photosphere = (1.0 - smoothstep(0.989, 1.013, r)) * (1.0 - occlusion);
		color += vec3(7.6, 4.5, 1.97) * photosphere * (0.71 + 0.29 * sqrt(max(1.0 - r, 0.0)));
		float penumbra = exp(-r * 2.2) * daylight;
		color += penumbra * vec3(0.77, 0.45, 0.17);
		if (totality > 0.0) {
			float equatorial = pow(abs(cos(angle + 0.17)), 5.5);
			float fan_angle = angle + 0.027 * sin(r * 1.7 + angle * 5.0) * (r - 1.0);
			float plume = 0.62 + 0.22 * sin(17.0 * fan_angle + sin(7.0 * angle))
				+ 0.12 * sin(41.0 * fan_angle + cos(13.0 * angle))
				+ 0.07 * sin(91.0 * fan_angle + sin(29.0 * angle));
			float streamer = pow(0.53 + 0.47 * cos(4.0 * angle + 0.66 * sin(3.0 * angle)), 12.0);
			float height = max(r - 1.0, 0.0);
			float corona = 1.75 * exp(-height * 5.7)
				+ (0.21 + equatorial * 0.76) * plume * exp(-height / (0.24 + equatorial * 1.38))
				+ 0.22 * streamer * exp(-height / (0.45 + equatorial * 1.6));
			color += vec3(0.80, 0.91, 1.15) * corona * totality * smoothstep(0.997, 1.042, r);
			float prominence = pow(max(sin(angle * 5.0 + 0.9) * cos(angle * 8.0), 0.0), 12.0);
			color += vec3(1.7, 0.31, 0.18) * prominence * exp(-abs(r - 1.038) * 48.0) * totality;
			color = mix(color, vec3(0.00035, 0.00052, 0.0011), occlusion * totality);
			if (!AT_CUBEMAP_PASS) {
				for (int i = 0; i < 10; i++) {
					vec2 delta = p - HYADES[i];
					float radius = length(delta);
					float core = exp(-radius * radius * 1650.0);
					float halo = exp(-radius * 19.0) * 0.28;
					float flare = exp(-abs(delta.x) * 150.0 - abs(delta.y) * 18.0);
					vec3 tint = i == 0 ? vec3(1.0, 0.66, 0.32) : vec3(0.69, 0.83, 1.0);
					color += tint * (core * 3.2 + halo + flare * 0.18) * MAGNITUDE[i] * totality;
				}
			}
		}
	}
	COLOR = color;
}
