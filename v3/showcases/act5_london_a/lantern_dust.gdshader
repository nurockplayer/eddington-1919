shader_type particles;
render_mode disable_force, disable_velocity;

uniform vec3 aperture;
uniform vec3 gate;

float random(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void start() {
	float n = float(INDEX) + 1.0;
	CUSTOM = vec4(random(n), random(n + 193.0), random(n + 89.0), random(n + 401.0));
	TRANSFORM = mat4(1.0);
	float scale = mix(0.30, 1.0, CUSTOM.w);
	TRANSFORM[0].x = scale;
	TRANSFORM[1].y = scale;
	TRANSFORM[2].z = scale;
}

void process() {
	float depth = 0.05 + 0.93 * CUSTOM.x;
	vec2 q = (CUSTOM.yz - 0.5) * 1.64;
	q += vec2(sin(TIME * 0.64 + CUSTOM.x * 26.0), cos(TIME * 0.51 + CUSTOM.z * 18.0)) * 0.13;
	vec2 width = mix(vec2(0.14), vec2(2.63, 1.36), depth);
	TRANSFORM[3].xyz = mix(aperture, gate, depth) + vec3(q * width, 0.0);
	COLOR = vec4(1.0, 0.70, 0.34, 0.38 + 0.45 * sin(TIME * 0.8 + CUSTOM.y * 20.0));
}
