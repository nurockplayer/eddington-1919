shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;

uniform sampler2D star_catalogue : filter_linear_mipmap, repeat_disable;
uniform vec3 solar_mass = vec3(0.0, 15.7, -28.0);
uniform float exposure : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ray = normalize(world_point - CAMERA_POSITION_WORLD);
	vec3 axis = normalize(solar_mass - CAMERA_POSITION_WORLD);
	vec3 east = normalize(cross(axis, vec3(0.0, 1.0, 0.0)));
	vec3 north = cross(east, axis);
	float facing = dot(ray, axis);
	vec2 theta = vec2(dot(ray, east), dot(ray, north)) / max(0.01, facing);
	float impact_squared = dot(theta, theta);
	// Thin point-mass lens: beta = theta - theta_E^2 * theta / |theta|^2.
	// The angular scale is enlarged for this visualisation.
	vec2 beta = theta * (1.0 - (0.095 * 0.095) / max(impact_squared, 0.0001));
	vec3 source_ray = normalize(axis + east * beta.x + north * beta.y);
	vec2 source = source_ray.xy / max(0.01, -source_ray.z);
	vec2 uv = 0.5 + source * vec2(0.5, -0.8);
	float field = step(0.01, -source_ray.z) * step(0.01, facing);
	float stars = texture(star_catalogue, uv).r * field;
	float limb = 0.069;
	float distance_to_limb = max(0.0, sqrt(impact_squared) - limb);
	float halo = 0.16 * exp(-distance_to_limb * 125.0) * step(0.01, facing);
	ALBEDO = exposure * (vec3(0.006, 0.010, 0.020)
		+ vec3(0.73, 0.83, 1.0) * (stars * 1.58 + halo));
}
