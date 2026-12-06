shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform bool limewash = false;
uniform vec4 zinc_paint : source_color = vec4(0.78, 0.75, 0.69, 1.0);
uniform vec4 lime_paint : source_color = vec4(0.68, 0.65, 0.59, 1.0);
uniform vec4 brick : source_color = vec4(0.48, 0.37, 0.30, 1.0);

float noise_at(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float grain(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(mix(noise_at(cell), noise_at(cell + vec2(1, 0)), blend.x),
		mix(noise_at(cell + vec2(0, 1)), noise_at(cell + vec2(1, 1)), blend.x), blend.y);
}

void fragment() {
	float dust = grain(UV * 1.8) * 0.16 + grain(UV * 12.0) * 0.07;
	if (limewash) {
		vec2 courses = UV / vec2(0.235, 0.075);
		courses.x += 0.5 * mod(floor(courses.y), 2.0);
		vec2 joint = min(fract(courses), 1.0 - fract(courses));
		float face = smoothstep(0.014, 0.034, joint.x) * smoothstep(0.035, 0.082, joint.y);
		float wear = smoothstep(0.57, 0.82, grain(UV * 1.9)) * 0.30;
		float brick_variation = noise_at(floor(courses)) * 0.035;
		ALBEDO = mix(lime_paint.rgb, brick.rgb, face * (0.08 + wear + brick_variation)) * (1.0 - dust);
		ROUGHNESS = 0.92;
	} else {
		float lap = 1.0 - smoothstep(0.002, 0.007, abs(mod(UV.y + 0.11, 1.03) - 0.515));
		ALBEDO = zinc_paint.rgb * (1.0 - dust - lap * 0.12);
		ROUGHNESS = 0.76;
	}
}
