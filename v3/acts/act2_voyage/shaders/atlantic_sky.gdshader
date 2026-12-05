shader_type sky;

float cloud_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 h = vec4(dot(cell, vec2(127.1, 311.7))) + vec4(0.0, 127.1, 311.7, 438.8);
	vec4 noise = fract(sin(h) * 43758.54);
	return mix(mix(noise.x, noise.y, w.x), mix(noise.z, noise.w, w.x), w.y);
}

void sky() {
	float height = max(EYEDIR.y, 0.0);
	float west = pow(clamp(dot(normalize(EYEDIR.xz + vec2(0.0001)),
		normalize(vec2(-0.72, -0.69))), 0.0, 1.0), 5.0);
	vec3 horizon = mix(vec3(0.25, 0.35, 0.45), vec3(0.61, 0.48, 0.43), west * 0.44);
	vec3 sky_tone = mix(horizon, vec3(0.033, 0.066, 0.124), pow(smoothstep(0.0, 0.72, height), 0.58));
	vec2 clouds = vec2(EYEDIR.x * 7.0 + EYEDIR.z * 4.0, height * 55.0);
	float band = cloud_noise(clouds) * 0.67 + cloud_noise(clouds * 2.07) * 0.33;
	float veil = smoothstep(0.51, 0.79, band) * smoothstep(0.005, 0.055, height)
		* (1.0 - smoothstep(0.26, 0.75, height));
	COLOR = mix(sky_tone, sky_tone * vec3(0.53, 0.66, 0.80), veil * 0.76);
}
