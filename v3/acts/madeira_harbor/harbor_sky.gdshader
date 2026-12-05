shader_type sky;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float soft_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), part.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void sky() {
	float height = max(0.0, EYEDIR.y);
	float west = exp(-pow((EYEDIR.x + 0.22) * 2.5, 2.0));
	vec3 rim = mix(vec3(0.135, 0.214, 0.301), vec3(0.239, 0.324, 0.429), west);
	vec3 dusk = mix(rim, vec3(0.023, 0.042, 0.092), smoothstep(0.0, 0.52, height));
	vec2 p = vec2(EYEDIR.x * 8.0, EYEDIR.y * 29.0);
	float mist = soft_noise(p) * 0.63 + soft_noise(p * 2.8) * 0.25 + soft_noise(p * 7.1) * 0.12;
	float cloud = smoothstep(0.47, 0.81, mist) * smoothstep(0.014, 0.060, height);
	COLOR = mix(dusk, vec3(0.045, 0.069, 0.126), cloud * 0.75);
}
