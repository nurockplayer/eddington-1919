shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;

uniform float wave_time = 0.0;
// Temporary starboard sightline. The ephemeris and star field belong to the next step.
uniform vec3 moon_direction = vec3(0.578, 0.071, -0.813);
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 wave(vec2 point, vec2 direction, float rate, float period, float steepness) {
	float phase = dot(point, direction) * rate - wave_time * period;
	// Round troughs and narrower crests, without bright foam.
	return direction * steepness * (cos(phase) + 0.24 * cos(2.0 * phase));
}

void fragment() {
	vec3 ray = normalize(world_point - CAMERA_POSITION_WORLD);
	vec3 moon = normalize(moon_direction);
	float altitude = max(ray.y, 0.0);
	vec3 sky = mix(vec3(0.020, 0.029, 0.052), vec3(0.005, 0.011, 0.030),
	               smoothstep(0.0, 0.30, altitude));
	float moon_offset = length(ray - moon);
	float disk = 1.0 - smoothstep(0.0060, 0.0072, moon_offset);
	float crescent_plane = dot(ray - moon, normalize(cross(vec3(0.0, 1.0, 0.0), moon)));
	float lit_face = smoothstep(-0.0024, 0.001, crescent_plane);
	sky += vec3(0.54, 0.61, 0.70) * disk * mix(0.045, 1.0, lit_face);
	sky += vec3(0.012, 0.015, 0.023) * exp(-moon_offset * 43.0);

	// Ray intersection with a level ocean outside the roll rig. Overlapping
	// travelling slopes give the sky reflection its broken wave bands.
	vec3 color = sky;
	if (ray.y < 0.001) {
		float distance_out = min((CAMERA_POSITION_WORLD.y + 2.7) / max(-ray.y, 0.0004), 10000.0);
		vec2 p = CAMERA_POSITION_WORLD.xz + ray.xz * distance_out;
		vec2 slopes = wave(p, vec2(0.24, -0.97), 0.94, 2.13, 0.140)
		            + wave(p, vec2(0.63, -0.78), 1.77, 2.91, 0.097)
		            + wave(p, vec2(-0.36, -0.93), 2.89, 3.63, 0.072);
		vec2 ripples = wave(p, vec2(0.11, -0.99), 5.27, 4.53, 0.043)
		             + wave(p, vec2(0.82, -0.57), 8.28, 5.71, 0.035)
		             + wave(p, vec2(-0.59, -0.81), 12.58, 6.93, 0.024);
		slopes += ripples * (1.0 - smoothstep(65.0, 255.0, distance_out));
		vec3 normal = normalize(vec3(-slopes.x, 1.0, -slopes.y));
		vec3 reflected = reflect(ray, normal);
		float fresnel = pow(1.0 - clamp(dot(-ray, normal), 0.0, 1.0), 5.0);
		vec3 water = mix(vec3(0.0027, 0.0055, 0.012), vec3(0.014, 0.025, 0.049), fresnel);
		water *= mix(0.48, 1.25, smoothstep(-0.28, 0.29, reflected.y));
		float alignment = max(dot(reflected, moon), 0.0);
		float glint = 0.15 * pow(alignment, 87.0) + 0.23 * pow(alignment, 550.0);
		glint *= (1.0 - smoothstep(100.0, 290.0, distance_out));
		water += vec3(0.37, 0.53, 0.81) * glint;
		water = mix(water, vec3(0.008, 0.015, 0.031), smoothstep(140.0, 1700.0, distance_out));
		color = mix(water, sky, smoothstep(-0.0007, 0.0009, ray.y));
	}
	ALBEDO = color;
}
