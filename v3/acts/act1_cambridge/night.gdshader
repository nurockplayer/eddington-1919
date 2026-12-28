shader_type sky;

uniform vec3 galactic_pole;
uniform vec3 moon;
uniform bool moonlit = false;

void sky() {
	vec3 ray = EYEDIR;
	float latitude = dot(ray, galactic_pole);
	float band = exp(-latitude * latitude / 0.012);
	float variation = 0.62 + 0.15 * sin(dot(ray, vec3(49.0, 20.0, -38.0)))
		+ 0.12 * sin(dot(ray, vec3(22.0, -57.0, 19.0)));
	COLOR = vec3(0.004, 0.007, 0.015);
	COLOR += vec3(0.004, 0.005, 0.008) * band * variation * (moonlit ? 0.20 : 1.0);
	if (moonlit) {
		vec3 limb = ray - moon;
		float radius = length(limb) / 0.0045;
		float lit = dot(limb, normalize(cross(moon, vec3(0.0, 1.0, 0.0)))) / 0.0045
			+ 0.126 * sqrt(max(0.0, 1.0 - radius * radius));
		COLOR += vec3(0.23, 0.24, 0.25) * (1.0 - smoothstep(0.95, 1.02, radius))
			* smoothstep(-0.04, 0.04, lit);
	}
}
