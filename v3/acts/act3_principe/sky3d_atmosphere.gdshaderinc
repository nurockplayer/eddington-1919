// Adapted from Sky3D v2.1.0 SkyMaterial.gdshader and Common.gdshaderinc.
// Copyright (c) 2023-2025 Cory Petkovsek and Contributors
// Copyright (c) 2021 J. Cuéllar. MIT, see LICENSE-Sky3D.txt.

vec3 sky3d_daylight(vec3 direction, vec3 sun) {
	float path = 1.0 / max(0.03, direction.y + 0.03);
	vec3 beta_ray = vec3(0.00001, 0.00001, 0.00003) * 0.7;
	vec3 beta_mie = vec3(0.00000003038);
	vec3 extinction = exp(-(beta_ray * (8400.0 * path) + beta_mie * (1250.0 * path)));
	float mu = dot(direction, sun);
	float rayleigh_phase = 3.0 / (8.0 * PI) * (1.0 + mu * mu);
	float mie_phase = 4.0 * PI * 0.36 * pow(max(0.0001, 1.64 - 1.6 * mu), -1.5);
	vec3 scatter = (beta_ray * rayleigh_phase + beta_mie * mie_phase) / (beta_ray + beta_mie);
	vec3 tint = mix(vec3(0.808, 0.91, 1.0), vec3(0.98, 0.635, 0.463), 1.0 - max(direction.y, 0.0));
	return 18.0 * scatter * (1.0 - extinction) * extinction * tint;
}
