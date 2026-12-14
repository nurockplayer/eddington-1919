shader_type spatial;
render_mode unshaded;

uniform bool reference = false;

float star(vec2 uv, vec2 p) {
	vec2 delta = (uv - p) * vec2(1.0, 0.66);
	return exp(-dot(delta, delta) * 17400.0) + 0.13 * exp(-dot(delta, delta) * 1300.0);
}

void fragment() {
	vec2 uv = UV;
	vec2 delta = uv - vec2(0.52, 0.48);
	float radius = length(delta * vec2(1.0, 0.66));
	float limb = 0.56 * exp(-abs(radius - 0.13) * 63.0);
	float shifting = reference ? 0.014 : 0.0;
	float stars = star(uv, vec2(0.235 + shifting, 0.285))
		+ star(uv, vec2(0.77 - shifting, 0.335))
		+ star(uv, vec2(0.19 + shifting, 0.61))
		+ star(uv, vec2(0.735 - shifting, 0.74))
		+ star(uv, vec2(0.43, 0.81 - shifting));
	float reticle = 1.0 - smoothstep(0.001, 0.003, min(abs(delta.x), abs(delta.y)));
	float edge = smoothstep(0.008, 0.033, min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y)));
	vec3 field = reference ? vec3(0.085, 0.09, 0.062) : vec3(0.048, 0.082, 0.105);
	ALBEDO = edge * (field + vec3(stars * 1.12) + vec3(reticle * 0.10)
		+ (reference ? vec3(0.0) : vec3(0.40, 0.66, 0.91) * limb));
}
