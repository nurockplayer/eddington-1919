shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float storm_time = 0.0;
uniform float lightning = 0.0;
varying vec3 ocean_position;
varying vec2 swell_position;
varying float crest;

void gerstner(vec2 direction, float length_m, float height_m, float phase_offset,
		vec2 p, inout vec3 offset, inout vec3 tangent_x, inout vec3 tangent_z) {
	vec2 d = normalize(direction);
	float k = TAU / length_m;
	float phase = k * dot(d, p) - sqrt(9.81 * k) * storm_time + phase_offset;
	float c = cos(phase);
	float s = sin(phase);
	float chop = 0.82;
	offset += height_m * vec3(chop * d.x * c, s, chop * d.y * c);
	vec3 slope = k * height_m * vec3(-chop * d.x * s, c, -chop * d.y * s);
	tangent_x += slope * d.x;
	tangent_z += slope * d.y;
}

void vertex() {
	swell_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec3 offset = vec3(0.0);
	vec3 tangent_x = vec3(1.0, 0.0, 0.0);
	vec3 tangent_z = vec3(0.0, 0.0, 1.0);
	gerstner(vec2(0.58, -0.81), 39.0, 1.49, 0.6, swell_position, offset, tangent_x, tangent_z);
	gerstner(vec2(0.14, -0.99), 22.0, 0.74, 2.1, swell_position, offset, tangent_x, tangent_z);
	gerstner(vec2(0.93, -0.41), 14.0, 0.45, 0.9, swell_position, offset, tangent_x, tangent_z);
	gerstner(vec2(-0.34, -0.94), 10.0, 0.24, 3.5, swell_position, offset, tangent_x, tangent_z);
	VERTEX += offset;
	NORMAL = normalize(cross(tangent_z, tangent_x));
	crest = offset.y + (1.0 - length(cross(tangent_z, tangent_x))) * 3.7;
	ocean_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)),
		dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + 1.0, vec2(127.1, 311.7)));
	vec4 v = fract(sin(h) * 43758.5453);
	return mix(mix(v.x, v.y, f.x), mix(v.z, v.w, f.x), f.y);
}

void fragment() {
	vec2 drift = swell_position + vec2(-0.62, 1.8) * storm_time;
	float ripples = noise(drift * vec2(1.9, 3.8));
	float cells = noise(drift * 0.54) + 0.42 * noise(drift * 1.6) + 0.19 * ripples;
	float spray = smoothstep(3.12, 4.14, crest + (cells - 0.6) * 1.75);
	vec3 eye = CAMERA_POSITION_WORLD - ocean_position;
	float distance_m = length(eye);
	float near_detail = 1.0 - smoothstep(42.0, 185.0, distance_m);
	vec3 view_world = normalize(eye);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 chop = vec3(
		cos(drift.x * 2.4 + drift.y * 3.1 + cells * 2.0),
		0.0,
		cos(drift.y * 3.8 - drift.x * 1.3 + ripples * 2.0)
	);
	n = normalize(n + chop * 0.085 * near_detail);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float grazing = pow(1.0 - max(0.0, dot(n, view_world)), 4.0);
	float trough = smoothstep(-2.8, 1.75, ocean_position.y + 5.45);
	vec3 deep = mix(vec3(0.006, 0.025, 0.035), vec3(0.012, 0.16, 0.183), trough);
	deep += grazing * vec3(0.031, 0.056, 0.078);
	vec3 foam = mix(vec3(0.21, 0.34, 0.37), vec3(0.52, 0.65, 0.63), ripples);
	ALBEDO = mix(deep, foam, spray);
	ROUGHNESS = mix(0.21 + ripples * 0.18, 0.79, spray);
	METALLIC = mix(0.25, 0.0, spray);
	SPECULAR = 0.61;

	vec3 amber = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec3 light_position = vec3(-8.2 + float(i) * 4.4, 2.54, -2.9);
		vec3 half_direction = normalize(normalize(light_position - ocean_position) + view_world);
		float glint = pow(max(0.0, dot(n, half_direction)), 15.0 + ripples * 23.0);
		float reach = 1.0 / (1.0 + dot(light_position - ocean_position, light_position - ocean_position) * 0.020);
		amber += glint * reach * vec3(1.37, 0.40, 0.075);
	}
	vec3 reflection_ray = reflect(-view_world, n);
	vec3 bolt = normalize(vec3(151.0, 22.0, 106.0) - ocean_position);
	float electric = pow(max(0.0, dot(reflection_ray, bolt)), 24.0);
	float haze = smoothstep(96.0, 460.0, distance_m);
	EMISSION = mix(amber + spray * vec3(0.035, 0.080, 0.088)
		+ grazing * vec3(0.013, 0.039, 0.063)
		+ lightning * (0.075 + electric * (0.55 + 0.7 * ripples)) * vec3(0.18, 0.52, 1.15),
		vec3(0.034, 0.090, 0.127) * (1.0 + lightning * 0.65), haze);
}
