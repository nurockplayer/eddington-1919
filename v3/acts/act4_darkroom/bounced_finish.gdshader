shader_type spatial;

uniform vec4 finish : source_color;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool wood = true;
uniform bool enamel = false;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Diffuse area-patch approximation of the two practicals' indirect paths.
// The broad ceiling return receives the upward reflection of both work surfaces.
vec3 return_from(vec3 normal, vec3 centre, vec3 facing, vec3 power, float area) {
	vec3 ray = centre - world_position;
	float distance_squared = dot(ray, ray);
	vec3 incoming = normalize(ray);
	float exchange = max(dot(normal, incoming), 0.0) * max(dot(facing, -incoming), 0.0);
	return power * exchange / (distance_squared + area);
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 p = world_position;
	vec3 reflectance = finish.rgb;
	if (wood) {
		vec3 weights = pow(abs(n), vec3(6.0));
		weights /= weights.x + weights.y + weights.z;
		float scan = texture(grain, p.zy * vec2(1.5, 0.8)).r * weights.x
			+ texture(grain, p.xz * vec2(1.2, 1.5)).r * weights.y
			+ texture(grain, p.xy * vec2(1.2, 0.8)).r * weights.z;
		reflectance *= mix(0.82, 1.22, smoothstep(0.028, 0.36, scan));
	}
	ALBEDO = reflectance;
	ROUGHNESS = enamel ? 0.31 : 0.71;
	SPECULAR = enamel ? 0.47 : 0.17;

	const vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 returned = return_from(n, vec3(-0.23, 0.012, -0.035), up, vec3(0.25, 0.16, 0.09), 0.27);
	returned += return_from(n, vec3(0.27, 0.025, -0.128), up, vec3(0.19, 0.15, 0.10), 0.25);
	returned += return_from(n, vec3(-0.053, 0.102, -0.042), up, vec3(0.10, 0.12, 0.15), 0.25);
	returned += return_from(n, vec3(0.08, 2.11, -1.08), -up, vec3(1.55, 1.27, 1.04), 4.6);
	EMISSION = reflectance * returned;
	if (enamel) {
		vec3 eye = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
		vec3 ceiling_reflection = normalize(eye + normalize(vec3(0.18, 1.0, 0.1)));
		EMISSION += returned * 0.37 * pow(max(dot(n, ceiling_reflection), 0.0), 15.0);
		EMISSION += reflectance * 0.85 * returned;
	}
}
