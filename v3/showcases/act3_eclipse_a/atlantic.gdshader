shader_type spatial;
render_mode unshaded, cull_disabled;

#include "twilight.gdshaderinc"

uniform vec3 sun_direction;
uniform float storm;

varying vec3 ocean_world;
varying vec3 swell_normal;

void gerstner(vec2 p, vec2 direction, float wavelength, float amplitude, float steepness,
		inout vec3 surface, inout vec3 dx, inout vec3 dz) {
	float k = TAU / wavelength;
	float a = k * dot(direction, p) - sqrt(9.81 * k) * weather_time;
	float c = cos(a);
	float s = sin(a);
	surface += vec3(direction.x * steepness * amplitude * c, amplitude * s,
		direction.y * steepness * amplitude * c);
	vec3 tangent = vec3(-direction.x * steepness * s, c, -direction.y * steepness * s) * amplitude * k;
	dx += tangent * direction.x;
	dz += tangent * direction.y;
}

void vertex() {
	vec3 point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float amplitude = mix(0.67, 1.7, storm);
	vec3 dx = vec3(1, 0, 0);
	vec3 dz = vec3(0, 0, 1);
	vec3 displacement = vec3(0.0);
	gerstner(point.xz, vec2(0.60, 0.80), 24.0, 0.55 * amplitude, 0.47, displacement, dx, dz);
	gerstner(point.xz, vec2(-0.28, 0.96), 13.0, 0.26 * amplitude, 0.55, displacement, dx, dz);
	gerstner(point.xz, vec2(0.96, 0.28), 7.4, 0.14 * amplitude, 0.51, displacement, dx, dz);
	gerstner(point.xz, vec2(-0.8, 0.6), 4.8, 0.094 * amplitude, 0.59, displacement, dx, dz);
	VERTEX += displacement;
	ocean_world = point + displacement;
	swell_normal = normalize(cross(dz, dx));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - ocean_world;
	float distance_to_eye = length(eye);
	vec3 view_dir = normalize(eye);
	vec2 p = ocean_world.xz;
	float micro = exp(-distance_to_eye * 0.0024);
	vec3 chop = vec3(sin(dot(p, vec2(1.87, 3.44)) + weather_time * 2.7)
		+ 0.48 * cos(dot(p, vec2(4.39, -2.07)) - weather_time * 5.3), 0.0,
		cos(dot(p, vec2(1.49, -2.67)) - weather_time * 3.8)
		+ 0.54 * sin(dot(p, vec2(5.12, 1.71)) + weather_time * 6.1)) * 0.058 * micro;
	vec3 n = normalize(mix(vec3(0, 1, 0), swell_normal + chop, mix(0.12, 1.0, micro)));
	vec3 reflected = reflect(-view_dir, n);
	float fresnel = 0.029 + 0.83 * pow(1.0 - max(dot(n, view_dir), 0.0), 4.2);
	vec3 deep = mix(vec3(0.016, 0.062, 0.083), vec3(0.009, 0.019, 0.034), darkness);
	vec3 sky_color = clear_sky(vec3(reflected.x, abs(reflected.y), reflected.z));
	vec3 glint = vec3(0.80, 0.53, 0.28) * pow(max(dot(reflected, sun_direction), 0.0), 96.0);
	glint *= mix(0.30, 0.98, darkness);
	float foam = smoothstep(0.89, 1.57, ocean_world.y - MODEL_MATRIX[3].y)
		* smoothstep(0.22, 0.82, sin(p.x * 1.58 + p.y * 1.53 + cos(p.y * 2.88))) * micro;
	vec3 sea = mix(deep, sky_color, fresnel) + glint + foam * vec3(0.15, 0.20, 0.23) * (1.0 - 0.73 * darkness);
	vec3 distance_haze = clear_sky(normalize(vec3(-view_dir.x, 0.004, -view_dir.z)));
	ALBEDO = mix(sea, distance_haze * mix(0.71, 0.77, darkness), smoothstep(200.0, 1900.0, distance_to_eye) * 0.54);
}
