shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float storm_time;
uniform float gust;
uniform float flash;
varying vec3 ocean_position;
varying float compression;

vec3 wave(vec2 p, vec2 direction, float amplitude, float k, float speed, inout vec3 dx, inout vec3 dz) {
	float phase = k * dot(direction, p) - speed * storm_time;
	float a = amplitude * (1.0 + gust * 0.22);
	float s = sin(phase);
	float c = cos(phase);
	float q = 0.78;
	dx += k * a * direction.x * vec3(-q * direction.x * s, c, -q * direction.y * s);
	dz += k * a * direction.y * vec3(-q * direction.x * s, c, -q * direction.y * s);
	return a * vec3(q * direction.x * c, s, q * direction.y * c);
}

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec3 dx = vec3(1.0, 0.0, 0.0);
	vec3 dz = vec3(0.0, 0.0, 1.0);
	vec3 offset = wave(p, vec2(0.34, 0.9404), 0.94, 0.51, 1.97, dx, dz);
	offset += wave(p, vec2(-0.48, 0.8773), 0.51, 0.91, 2.50, dx, dz);
	offset += wave(p, vec2(0.81, 0.5864), 0.28, 1.54, 3.3, dx, dz);
	offset += wave(p, vec2(-0.86, -0.5103), 0.14, 2.71, 4.7, dx, dz);
	offset += wave(p, vec2(0.14, 0.9901), 0.065, 4.27, 5.8, dx, dz);
	VERTEX += offset;
	NORMAL = normalize(cross(dz, dx));
	ocean_position = vec3(p.x, offset.y, p.y);
	compression = dx.x * dz.z - dx.z * dz.x;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), w.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1)), w.x), w.y);
}

void fragment() {
	vec2 p = ocean_position.xz;
	float strands = noise(p * vec2(2.7, 6.0) - vec2(0.0, storm_time * 0.62));
	float lace = noise(p * 8.2 + vec2(storm_time * 0.29, 0.0)) * 0.27 + strands * 0.33;
	float crest = smoothstep(0.40, 0.78, (1.0 - compression) * 0.77 + lace + ocean_position.y * 0.10);
	float ripple = sin(dot(p, vec2(13.0, 8.9)) + strands * 7.0 + storm_time * 2.0);
	float ripple2 = sin(dot(p, vec2(-5.9, 20.0)) - strands * 5.0 - storm_time * 1.7);
	float facing = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	vec3 deep = mix(vec3(0.006, 0.020, 0.028), vec3(0.035, 0.115, 0.145), strands);
	ALBEDO = mix(deep, vec3(0.36, 0.56, 0.57), crest);
	METALLIC = 0.19 * (1.0 - crest);
	ROUGHNESS = mix(0.23 + (ripple + ripple2) * 0.035, 0.87, crest);
	NORMAL = normalize(NORMAL + vec3(ripple * 0.08, ripple2 * 0.055, 0.0) * (1.0 - crest));
	EMISSION = ALBEDO * (0.16 + 0.19 * facing + flash * 0.22);
}
