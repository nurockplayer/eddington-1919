shader_type spatial;
render_mode unshaded;

uniform vec3 sky_fill;
uniform vec3 horizon_fill;
uniform vec3 sun_direction;
uniform float clock;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 sight = normalize(world_position - CAMERA_POSITION_WORLD);
	float grazing = exp(sight.y * 32.0);
	float west = 0.48 + 0.52 * pow(max(0.0, dot(normalize(sight.xz), normalize(sun_direction.xz))), 4.0);
	vec2 p = world_position.xz;
	float phase = dot(p, vec2(0.079, 0.124)) + 0.55 * clock;
	float swell = sin(phase + 1.6 * sin(dot(p, vec2(-0.034, 0.061))));
	float swell_detail = 1.0 - smoothstep(0.5, 2.8, fwidth(phase));
	vec3 water = sky_fill * (vec3(0.29, 0.41, 0.52) + 0.09 * swell * swell_detail);
	vec3 reflection = horizon_fill * west * (0.40 + 0.09 * swell * swell_detail);
	ALBEDO = mix(water, reflection, grazing);
}
