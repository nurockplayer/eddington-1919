shader_type spatial;

uniform float seconds;
uniform float lightning;
varying float rise;
varying vec3 wave_position;

void gerstner(vec2 direction, float steepness, float wavelength, vec2 p,
		inout vec3 displacement, inout vec3 tangent, inout vec3 binormal) {
	float k = 6.2831853 / wavelength;
	float f = k * (dot(direction, p) - sqrt(9.8 / k) * seconds);
	float amplitude = steepness / k;
	float s = sin(f);
	float c = cos(f);
	displacement += vec3(direction.x * amplitude * c, amplitude * s, direction.y * amplitude * c);
	tangent += vec3(-direction.x * direction.x * steepness * s,
		direction.x * steepness * c, -direction.x * direction.y * steepness * s);
	binormal += vec3(-direction.x * direction.y * steepness * s,
		direction.y * steepness * c, -direction.y * direction.y * steepness * s);
}

void vertex() {
	vec3 p = vec3(0);
	vec3 tangent = vec3(1, 0, 0);
	vec3 binormal = vec3(0, 0, 1);
	gerstner(vec2(.6, .8), .45, 8.1, VERTEX.xz, p, tangent, binormal);
	gerstner(vec2(-.8, .6), .27, 4.9, VERTEX.xz, p, tangent, binormal);
	gerstner(vec2(.28, -.96), .16, 2.7, VERTEX.xz, p, tangent, binormal);
	gerstner(vec2(.96, .28), .10, 1.9, VERTEX.xz, p, tangent, binormal);
	VERTEX += p;
	NORMAL = normalize(cross(binormal, tangent));
	rise = p.y;
	wave_position = VERTEX;
}

void fragment() {
	float lace = sin(wave_position.x * 4.4 + wave_position.z * 2.9 + sin(wave_position.z * 7.7));
	float foam = smoothstep(.37, .70, rise + lace * .10);
	vec3 sea = mix(vec3(.010, .053, .079), vec3(.19, .37, .40), foam);
	ALBEDO = sea;
	METALLIC = .29;
	ROUGHNESS = mix(.26, .59, foam);
	EMISSION = sea * (.23 + lightning * 1.8);
}
