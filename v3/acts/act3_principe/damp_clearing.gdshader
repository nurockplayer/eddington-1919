shader_type spatial;

uniform sampler2D mud_diffuse : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mud_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mud_roughness : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sky_fill;

varying vec2 clearing_position;

void vertex() {
	clearing_position = VERTEX.xz;
}

float pool_at(vec2 centre, vec2 radius, vec2 p) {
	vec2 offset = p - centre;
	vec2 across = vec2(0.35, 0.937);
	vec2 along = vec2(across.y, -across.x);
	vec2 basin = vec2(dot(offset, across), dot(offset, along)) / radius;
	float margin = length(basin) + 0.10 * sin(4.0 * basin.x + 3.0 * basin.y)
		+ 0.065 * sin(7.0 * basin.y - 2.0 * basin.x);
	return 1.0 - smoothstep(0.72, 1.0, margin);
}

void fragment() {
	vec2 p = clearing_position;
	float pool = max(pool_at(vec2(4.67, -4.89), vec2(0.46, 0.30), p),
		max(pool_at(vec2(5.90, -4.35), vec2(0.49, 0.24), p),
			pool_at(vec2(4.42, -2.68), vec2(0.43, 0.24), p)));
	vec3 mud = texture(mud_diffuse, UV).rgb * vec3(0.50, 0.65, 0.86);
	ALBEDO = mud * (1.0 - pool);
	NORMAL_MAP = mix(texture(mud_normal, UV).rgb, vec3(0.5, 0.5, 1.0), pool);
	NORMAL_MAP_DEPTH = 0.35;
	ROUGHNESS = mix(texture(mud_roughness, UV).r, 0.20, pool);
	SPECULAR = 0.12 * (1.0 - pool);

	// The mud picks up diffuse sky fill. Still water reflects a narrower part of the same sky.
	vec3 scattered_sky = min(sky_fill, vec3(0.013, 0.015, 0.021)) * vec3(0.045, 0.038, 0.026);
	vec3 sky_ray = reflect(-normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), vec3(0.0, 1.0, 0.0));
	float grazing = pow(max(0.0, 1.0 - sky_ray.y), 3.0);
	float cloud = 0.97 + 0.06 * sin(dot(sky_ray, vec3(6.0, 18.0, 3.0)));
	vec3 reflected_sky = sky_fill * vec3(0.30, 0.26, 0.23) * cloud * (0.94 + 0.22 * grazing);
	EMISSION = mix(scattered_sky, reflected_sky, pool);
}
