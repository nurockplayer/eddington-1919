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
		vec3 haze = totality_bank(sight, sky_fill);
		vec3 dark_water = sky_fill * 0.12 + water * 0.70;
		if (sight.y > -0.034) {
			float azimuth = horizon_azimuth(sight) + 0.012 * swell * swell_detail + 0.30 * sight.y;
			vec2 ripples = vec2(azimuth * 126.0 + sight.y * 88.0, sight.y * 940.0);
			float glint = smoothstep(0.48, 0.86, horizon_noise(ripples));
			float reach = 1.0 - smoothstep(0.012, 0.034, -sight.y);
			dark_water += horizon_fill * horizon_openings(azimuth) * reach * (0.07 + 0.86 * glint);
		}
		sea = paint_horizon(mix(dark_water, haze, 1.0 - smoothstep(0.006, 0.011, -sight.y)), sight, edge_width);
	}
	ALBEDO = sea;
}
