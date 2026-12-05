shader_type spatial;
render_mode unshaded;

#include "eclipse_light.gdshaderinc"

uniform vec3 sun_direction;
uniform float totality;
uniform float diamond;
varying vec3 world_point;

vec3 swell(vec2 p) {
	vec2 east = vec2(0.075, 0.31);
	vec2 west = vec2(0.16, -0.44);
	vec2 crest = vec2(-0.38, 0.18);
	float a = dot(p, east) - TIME * 1.38;
	float b = dot(p, west) - TIME * 1.85;
	float c = dot(p, crest) - TIME * 1.74;
	float height = sin(a) * 0.65 + sin(b) * 0.39 + sin(c) * 0.20;
	vec2 slope = east * cos(a) * 0.65 + west * cos(b) * 0.39 + crest * cos(c) * 0.20;
	return vec3(slope, height);
}

void vertex() {
	// Keep the grid dense around the headland and sparse at the horizon.
	VERTEX.xz = sign(VERTEX.xz) * pow(abs(VERTEX.xz) / 1450.0, vec2(2.15)) * 1450.0;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += swell(world_point.xz).z * (1.0 - smoothstep(65.0, 180.0, length(world_point.xz)));
	world_point.y += VERTEX.y;
}

void fragment() {
	vec2 p = world_point.xz;
	vec3 wave = swell(p);
	float range = distance(CAMERA_POSITION_WORLD, world_point);
	float detail = 1.0 - smoothstep(35.0, 400.0, range);
	float chop = noise2(p * vec2(0.29, 0.67) + vec2(TIME * 0.9, -TIME * 0.28));
	vec2 capillary = vec2(cos(p.x * 4.29 + p.y * 4.68 - TIME * 2.8),
		cos(p.x * 2.10 - p.y * 5.65 - TIME * 3.2));
	vec3 normal = normalize(vec3(-wave.x + 0.048 * capillary.x * detail, 1.0,
		-wave.y + 0.082 * capillary.y * detail));
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_point);
	vec3 reflected = reflect(-view, normal);
	float fresnel = pow(1.0 - max(dot(normal, view), 0.0), 4.0);
	float sunward = max(0.0, dot(reflected, sun_direction));
	vec3 sky = horizon_light(reflected, sun_direction, totality);
	sky += vec3(0.76, 0.86, 1.0) * pow(sunward, 127.0) * (0.8 + 2.2 * totality);
	sky += vec3(1.0, 0.62, 0.27) * pow(sunward, 208.0) * diamond * 4.0;
	vec3 water = mix(vec3(0.012, 0.027, 0.048), vec3(0.032, 0.088, 0.119), chop);
	water += (vec3(0.079, 0.115, 0.20) + sky) * (0.16 + 0.80 * fresnel);
	float boiling = 1.0 - smoothstep(0.35, 1.8, abs(length(p * vec2(0.91, 1.08)) - 5.9));
	float crest = smoothstep(0.74, 1.10, wave.z + 0.40 * chop);
	float lace = smoothstep(0.50, 0.78, chop + 0.17 * noise2(p * 2.1 - TIME * 0.44));
	float foam = detail * lace * (crest * 0.65 + boiling * 0.85);
	water = mix(water, vec3(0.47, 0.57, 0.65) + 0.16 * sky, clamp(foam, 0.0, 0.9));
	vec3 far_haze = vec3(0.095, 0.079, 0.102) + 0.48 * horizon_light(-view, sun_direction, totality);
	ALBEDO = mix(water, far_haze, smoothstep(290.0, 765.0, range));
}
