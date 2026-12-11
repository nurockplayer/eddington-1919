shader_type spatial;
render_mode unshaded, cull_disabled;

uniform bool motion = true;
varying vec3 water_position;

void vertex() {
	water_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 to_eye = CAMERA_POSITION_WORLD - water_position;
	float distance_to_eye = length(to_eye);
	float grazing = 1.0 - clamp(normalize(to_eye).y, 0.0, 1.0);
	float phase = motion ? TIME * 0.47 : 0.0;
	vec2 p = water_position.xz;
	float crosswind = sin(p.x * 0.17 + p.y * 0.24 + phase * 0.6);
	float swell = sin(p.y * 1.18 + crosswind * 1.44 + phase);
	float ripples = sin(p.y * 3.3 + p.x * 0.30 + crosswind + phase * 1.6);
	float detail = 1.0 - smoothstep(20.0, 125.0, distance_to_eye);
	float ribbon = pow(max(0.0, swell * 0.73 + ripples * 0.27), 3.0) * detail;
	float distance_haze = smoothstep(38.0, 580.0, distance_to_eye);
	float sky_band = exp(-pow((normalize(to_eye).x - 0.22) * 2.9, 2.0));
	vec3 near_water = vec3(0.029, 0.060, 0.095);
	vec3 reflected_sky = vec3(0.106, 0.179, 0.256) + sky_band * vec3(0.046, 0.058, 0.068);
	ALBEDO = mix(near_water, reflected_sky, pow(grazing, 4.1) * 0.68 + distance_haze * 0.32)
		+ ribbon * vec3(0.030, 0.052, 0.071) * grazing;
}
