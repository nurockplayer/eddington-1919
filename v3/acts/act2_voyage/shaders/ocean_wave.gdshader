shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float sea_time = 0.0;
varying vec3 surface_position;
varying vec3 swell_normal;
varying vec2 wave_origin;
varying float crest;

void gerstner(vec2 p, vec2 direction, float wavelength, float amplitude, float detail,
		inout vec3 offset, inout vec3 tangent, inout vec3 binormal) {
	vec2 d = normalize(direction);
	float k = TAU / wavelength;
	float phase = k * dot(d, p) - sqrt(9.81 * k) * sea_time;
	float sine = sin(phase);
	float cosine = cos(phase);
	float a = amplitude * detail;
	float steepness = 0.78;
	offset += a * vec3(steepness * d.x * cosine, sine, steepness * d.y * cosine);
	tangent += k * a * d.x * vec3(-steepness * d.x * sine, cosine, -steepness * d.y * sine);
	binormal += k * a * d.y * vec3(-steepness * d.x * sine, cosine, -steepness * d.y * sine);
}

float foam_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 dots = vec4(dot(cell, vec2(41.31, 289.14))) + vec4(0.0, 41.31, 289.14, 330.45);
	vec4 h = fract(sin(dots) * 45758.54);
	return mix(mix(h.x, h.y, w.x), mix(h.z, h.w, w.x), w.y);
}

void vertex() {
	wave_origin = VERTEX.xz;
	float distance_to_seat = length(wave_origin);
	float deep = 1.0 - smoothstep(85.0, 210.0, distance_to_seat);
	float medium = 1.0 - smoothstep(26.0, 95.0, distance_to_seat);
	float wind = 1.0 - smoothstep(14.0, 52.0, distance_to_seat);
	vec3 offset = vec3(0.0);
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, 1.0);
	gerstner(wave_origin, vec2(0.82, 0.57), 17.0, 0.43, deep, offset, tangent, binormal);
	gerstner(wave_origin, vec2(0.38, 0.92), 8.0, 0.24, medium, offset, tangent, binormal);
	gerstner(wave_origin, vec2(0.97, -0.24), 3.6, 0.095, wind, offset, tangent, binormal);
	crest = offset.y;
	VERTEX += offset;
	surface_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	swell_normal = normalize(cross(binormal, tangent));
}

void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - surface_position);
	float distance_to_eye = distance(CAMERA_POSITION_WORLD, surface_position);
	vec2 p = wave_origin;
	float near_ripples = 1.0 - smoothstep(12.0, 64.0, distance_to_eye);
	vec3 detail = vec3(cos(dot(p, vec2(12.0, 6.1)) - sea_time * 6.0), 0.0,
		cos(dot(p, vec2(4.8, -17.8)) - sea_time * 7.3)) * 0.047 * near_ripples;
	vec3 normal = normalize(swell_normal + detail);
	float fresnel = 0.0204 + 0.9796 * pow(1.0 - max(dot(to_eye, normal), 0.0), 5.0);
	vec3 reflected = reflect(-to_eye, normal);
	float west = pow(max(dot(reflected, normalize(vec3(-0.72, 0.02, -0.69))), 0.0), 13.0);
	vec3 sky = mix(vec3(0.22, 0.31, 0.41), vec3(0.042, 0.090, 0.155),
		smoothstep(0.0, 0.66, max(reflected.y, 0.0))) + vec3(0.16, 0.09, 0.052) * west;
	vec3 water = mix(vec3(0.012, 0.035, 0.057), sky, fresnel * 0.92);
	vec2 streak = vec2(dot(p, vec2(0.82, 0.57)) * 4.5, dot(p, vec2(-0.57, 0.82)) * 0.82);
	float lace = foam_noise(streak - vec2(sea_time * 0.44, 0.0)) * 0.70
		+ foam_noise(streak * 3.11 + sea_time * 0.09) * 0.30;
	float foam = smoothstep(0.46, 0.66, crest) * smoothstep(0.52, 0.81, lace)
		* (1.0 - smoothstep(24.0, 90.0, distance_to_eye));
	water = mix(water, vec3(0.36, 0.48, 0.51), foam * 0.83);
	ALBEDO = mix(water, vec3(0.22, 0.30, 0.39), smoothstep(80.0, 1120.0, distance_to_eye) * 0.82);
}
