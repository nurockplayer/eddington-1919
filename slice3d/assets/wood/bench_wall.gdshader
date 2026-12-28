shader_type spatial;
render_mode unshaded, fog_disabled;

varying vec2 wall_position;

void vertex() {
	wall_position = VERTEX.xy;
}

float plaster_grain(vec2 cell) {
	vec3 seed = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.x + seed.y) * seed.z);
}

void fragment() {
	vec2 offset = wall_position - vec2(-0.30, -0.085);
	float falloff = (offset.x / 0.33) * (offset.x / 0.33)
		+ (offset.y / 0.145) * (offset.y / 0.145);
	float wash = exp(-falloff) * (1.0 - smoothstep(0.005, 0.105, wall_position.y));
	float rail_height = wall_position.y + 0.058;
	float rail = smoothstep(-0.008, -0.005, rail_height)
		* (1.0 - smoothstep(0.006, 0.009, rail_height));
	float crown = 1.0 - smoothstep(0.001, 0.004, abs(rail_height - 0.006));
	float shadow = smoothstep(-0.032, -0.011, rail_height)
		* (1.0 - smoothstep(-0.010, -0.006, rail_height));
	vec2 plaster = wall_position * 245.0;
	vec2 cell = floor(plaster);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(plaster));
	float grain = mix(mix(plaster_grain(cell), plaster_grain(cell + vec2(1.0, 0.0)), blend.x),
		mix(plaster_grain(cell + vec2(0.0, 1.0)), plaster_grain(cell + vec2(1.0)), blend.x), blend.y) - 0.5;
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	float variation = 0.0016 * grain * smoothstep(0.015, 0.20, wash)
		+ 0.0016 * dither * smoothstep(0.0, 0.075, wash);
	float tone = 0.00038 + wash * (0.0109 + 0.0006 * rail + 0.0006 * crown - 0.0028 * shadow);
	ALBEDO = vec3(1.0, 0.86, 0.72) * (tone + variation);
}
