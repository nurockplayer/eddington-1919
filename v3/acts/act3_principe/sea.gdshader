shader_type spatial;
render_mode unshaded;

#include "res://v3/acts/act3_principe/horizon_haze.gdshaderinc"

uniform vec3 sky_fill;
uniform vec3 horizon_fill;
uniform vec3 sun_direction;
uniform float clock;
uniform bool totality;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 sight = normalize(world_position - CAMERA_POSITION_WORLD);
	float grazing = exp(sight.y * (totality ? 56.0 : 32.0));
	float west = 0.48 + 0.52 * pow(max(0.0, dot(normalize(sight.xz), normalize(sun_direction.xz))), 4.0);
	vec2 p = world_position.xz;
	float phase = dot(p, vec2(0.079, 0.124)) + 0.55 * clock;
	float swell = sin(phase + 1.6 * sin(dot(p, vec2(-0.034, 0.061))));
	float swell_detail = 1.0 - smoothstep(0.35, 1.5, fwidth(phase));
	float ripple = 0.025 * swell * swell_detail;
	vec3 water = sky_fill * (vec3(0.29, 0.41, 0.52) + ripple);
	vec3 reflection = horizon_fill * west * (0.40 + ripple);
	vec3 sea = mix(water, reflection, grazing);
	if (totality) {
		vec3 haze = totality_horizon(sight, sky_fill, horizon_fill);
		float openings = horizon_openings(horizon_azimuth(sight));
		vec3 reflected_amber = horizon_fill * openings * exp(sight.y * 34.0) * (0.065 + ripple);
		vec3 dark_water = sky_fill * 0.12 + water * 0.70 + reflected_amber;
		sea = mix(dark_water, haze, 1.0 - smoothstep(0.006, 0.011, -sight.y));
	}
	ALBEDO = sea;
}
