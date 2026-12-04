shader_type spatial;
render_mode unshaded, fog_disabled;

varying vec2 wall_position;

void vertex() {
	wall_position = VERTEX.xy;
}

float plaster_grain(vec2 cell) {
	return fract(52.9829189 * fract(dot(cell, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	vec2 offset = wall_position - vec2(-0.30, -0.085);
	float falloff = (offset.x / 0.39) * (offset.x / 0.39)
		+ (offset.y / 0.145) * (offset.y / 0.145);
	float wash = exp(-falloff) * (1.0 - smoothstep(0.005, 0.105, wall_position.y));
	float rail_height = wall_position.y + 0.058;
	float rail = smoothstep(-0.008, -0.005, rail_height)
		* (1.0 - smoothstep(0.006, 0.009, rail_height));
	float crown = 1.0 - smoothstep(0.001, 0.004, abs(rail_height - 0.006));
	float shadow = smoothstep(-0.032, -0.011, rail_height)
		* (1.0 - smoothstep(-0.010, -0.006, rail_height));
	float grain = plaster_grain(floor(wall_position * 225.0)) - 0.5;
	float dither = plaster_grain(FRAGCOORD.xy) - 0.5;
	float variation = (0.0019 * grain + 0.0011 * dither) * smoothstep(0.0, 0.40, wash);
	float tone = 0.00038 + wash * (0.0124 + 0.0010 * rail + 0.0017 * crown - 0.0037 * shadow);
	ALBEDO = vec3(1.0, 0.86, 0.72) * (tone + variation);
}
