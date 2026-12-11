shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform bool comparison = false;
uniform float offset = 0.0;
uniform bool backlit = false;

const vec3 STARS[15] = {
	vec3(0.13, 0.29, 0.0031), vec3(0.24, 0.69, 0.0036),
	vec3(0.29, 0.18, 0.0021), vec3(0.35, 0.79, 0.0028),
	vec3(0.45, 0.70, 0.0025), vec3(0.52, 0.21, 0.0040),
	vec3(0.55, 0.56, 0.0031), vec3(0.59, 0.36, 0.0025),
	vec3(0.65, 0.84, 0.0038), vec3(0.69, 0.59, 0.0046),
	vec3(0.73, 0.49, 0.0034), vec3(0.78, 0.41, 0.0060),
	vec3(0.82, 0.33, 0.0032), vec3(0.86, 0.72, 0.0029),
	vec3(0.88, 0.20, 0.0033)
};

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(21.32, 77.17))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float silver = grain(floor(uv * 900.0));
	float mottling = 0.025 * sin(31.0 * uv.x + 7.0 * uv.y) * sin(23.0 * uv.y - 5.0 * uv.x);
	float chemistry = reveal + mottling + (silver - 0.5) * 0.05;
	float developed = smoothstep(0.14, 0.84, chemistry);
	vec2 p = (uv - vec2(0.357, 0.493)) * vec2(1.45, 1.0);
	float r = length(p);
	float angle = atan(p.y, p.x);
	float lunar_edge = 0.132;
	float outside = smoothstep(lunar_edge - 0.003, lunar_edge + 0.002, r);
	float radial = max(r - lunar_edge, 0.0);
	float stream = 0.48 + 0.18 * sin(angle * 6.0 + radial * 5.0)
		+ 0.14 * sin(angle * 13.0 - radial * 18.0)
		+ 0.10 * sin(angle * 27.0 + radial * 11.0);
	float wisps = exp(-radial * (13.0 + 14.0 * stream)) * (0.34 + 0.66 * stream);
	float rim = exp(-radial * 230.0) * 0.67;
	float corona = outside * (wisps + rim) * developed * (comparison ? 0.0 : 1.0);

	float stars = 0.0;
	for (int i = 0; i < 15; i++) {
		vec3 star = STARS[i];
		vec2 drift = comparison ? vec2(0.009, -0.004) * normalize(star.xy - vec2(0.36, 0.49)) : vec2(0.0);
		vec2 delta = (uv - star.xy - drift - vec2(offset, 0.0)) * vec2(1.45, 1.0);
		float d = length(delta) / star.z;
		float appearance = smoothstep(0.37 + float(i % 4) * 0.08, 0.89, chemistry);
		stars += (exp(-d * d) + 0.30 * exp(-d * 0.95)) * appearance;
	}

	float border = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float field = smoothstep(0.024, 0.044, border);
	float glass_edge = smoothstep(0.003, 0.009, border) * (1.0 - smoothstep(0.017, 0.024, border));
	float vignette = max(0.35, 1.0 - dot(uv - 0.5, uv - 0.5) * 1.29);
	float density = field * vignette * (0.014 + 0.044 * developed + (silver - 0.4) * 0.010);
	float eclipse_shadow = comparison ? 1.0 : mix(1.0, 0.19 + 0.81 * outside, developed);
	vec3 silver_color = backlit ? vec3(0.68, 0.83, 1.0) : vec3(0.91, 0.68, 0.55);
	vec3 image = silver_color * (corona * 0.89 + stars * 0.94) * field;
	image += (density * eclipse_shadow + glass_edge * 0.034) * silver_color;
	ALBEDO = vec3(0.017, 0.012, 0.014) + image * 0.34;
	EMISSION = image * (backlit ? 1.58 : 0.91);
	ROUGHNESS = mix(0.23, 0.09, float(backlit));
	SPECULAR = 0.40;
}
