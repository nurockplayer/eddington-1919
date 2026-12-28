shader_type spatial;
render_mode unshaded;

#include "res://v3/acts/act3_principe/horizon_haze.gdshaderinc"

uniform vec3 sky_fill;
uniform vec3 horizon_fill;
uniform vec3 sun_direction;
uniform float clock;
uniform vec2 totality_water_gain;
uniform vec2 glow_reflection;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float horizon_hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float horizon_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(horizon_hash(cell), horizon_hash(cell + vec2(1.0, 0.0)), f.x),
		mix(horizon_hash(cell + vec2(0.0, 1.0)), horizon_hash(cell + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec3 sight = normalize(world_position - CAMERA_POSITION_WORLD);
	float edge_width = 1.5 * length(vec2(dFdx(sight.y), dFdy(sight.y)));
	float grazing = exp(sight.y * 32.0);
	float west = 0.48 + 0.52 * pow(max(0.0, dot(normalize(sight.xz), normalize(sun_direction.xz))), 4.0);
	vec2 p = world_position.xz;
	float phase = dot(p, vec2(0.079, 0.124)) + 0.55 * clock;
	float swell = sin(phase + 1.6 * sin(dot(p, vec2(-0.034, 0.061))));
	float swell_detail = 1.0 - smoothstep(0.35, 1.5, fwidth(phase));
	float ripple = 0.025 * swell * swell_detail;
	vec3 water = sky_fill * (vec3(0.29, 0.41, 0.52) + ripple);
	vec3 reflection = horizon_fill * west * (0.40 + ripple);
	vec3 sea = mix(water, reflection, grazing);
	vec3 shadow_sea = vec3(0.0);
	if (horizon_shadow.x > 0.0) {
		vec3 haze = totality_bank(sight, horizon_twilight);
		vec3 twilight_water = horizon_twilight * (vec3(0.29, 0.41, 0.52) + ripple);
		vec3 dark_water = horizon_twilight * 0.12 + twilight_water * 0.70;
		// Angular detail keeps the distant swell legible when world-space ripples filter out.
		vec2 waves = vec2(horizon_azimuth(sight) * 58.0, sight.y * 540.0);
		waves.y += 1.8 * horizon_noise(waves * vec2(0.28, 0.06));
		waves += vec2(0.07, -0.18) * clock;
		float distant_swell = 2.0 * horizon_noise(waves) - 1.0;
		float water_gain = totality_water_gain.x + totality_water_gain.y
			* mix(distant_swell, swell, 0.25 * swell_detail);
		dark_water *= water_gain;
		shadow_sea = mix(dark_water, haze * water_gain, 1.0 - smoothstep(0.006, 0.011, -sight.y));
		// Keep the settled shadow's rounding independent of the daylight blend.
		shadow_sea *= horizon_shadow.y;
		float depth = max(0.0, -asin(sight.y) - 0.010);
		if (depth < glow_reflection.y) {
			// Tilt the reflected ray with the swell and sample the same glow used above the sea.
			vec2 bearing = sight.xz + vec2(sight.z, -sight.x) * (0.015 * distant_swell);
			vec3 reflected = vec3(bearing.x, 0.003 + 0.004 * distant_swell, bearing.y);
			vec3 air = totality_bank(reflected, horizon_twilight) * horizon_shadow.y;
			vec3 glow = paint_horizon(air, reflected, edge_width, 1.0, air, horizon_returning);
			float warmth = smoothstep(0.0, 0.10, (glow.r - glow.b) * horizon_exposure);
			float streak = mix(0.32, 1.0, smoothstep(-0.55, 0.55, distant_swell));
			float fade = 1.0 - smoothstep(0.005, glow_reflection.y, depth);
			shadow_sea += glow * (glow_reflection.x * warmth * streak * fade);
		}
		sea = horizon_shadow.x < 1.0 ? mix(sea, shadow_sea, horizon_shadow.x) : shadow_sea;
	}
	if (horizon_closure > 0.0) {
		float bank = 1.0 - smoothstep(0.010, 0.034, -sight.y);
		sea = paint_horizon(sea, sight, edge_width, bank, shadow_sea, horizon_returning);
	}
	ALBEDO = sea;
}
