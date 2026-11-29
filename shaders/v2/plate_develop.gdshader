shader_type canvas_item;
render_mode blend_premul_alpha;

// Self-authored procedural treatment of the existing bench engraving and negative.
// Art direction: red-lit developer across grained glass, with patchy silver fog.
uniform float develop_progress : hint_range(0.0, 1.0) = 0.0;
uniform float slosh_energy : hint_range(0.0, 1.0) = 0.0;
uniform float slosh_phase = 0.0;
uniform float plate_fog : hint_range(0.0, 1.0) = 0.0;

float hash_cell(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float mottling(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(
		mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), f.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0)), f.x),
		f.y);
}

vec2 glass_uv(vec2 uv) {
	float depth = (uv.y - 0.16) / 0.65;
	// The lip and glass both widen toward the viewer.
	return vec2((uv.x - mix(0.16, 0.13, depth)) / mix(0.69, 0.78, depth), depth);
}

float edge_distance(vec2 uv) {
	vec2 edge = min(uv, 1.0 - uv);
	return min(edge.x, edge.y);
}

vec4 over(vec4 below, vec3 tint, float alpha) {
	return vec4(tint * alpha, alpha) + below * (1.0 - alpha);
}

void fragment() {
	vec2 uv = UV;
	vec2 rounded = max(abs(uv - 0.5) - vec2(0.45, 0.40), vec2(0.0));
	float rim_dist = length(rounded * vec2(1.0, 0.5));
	float water = 1.0 - smoothstep(0.037, 0.045, rim_dist);
	float rim = smoothstep(0.026, 0.034, rim_dist) * water;
	vec4 col = over(vec4(0.0), vec3(0.30, 0.14, 0.10), 0.29 * water);

	vec2 plate = glass_uv(uv);
	float face = smoothstep(-0.003, 0.002, edge_distance(plate));
	vec2 underside = glass_uv(uv - vec2(-0.013, 0.030));
	float thickness = smoothstep(-0.003, 0.002, edge_distance(underside));
	float stripe = smoothstep(0.984, 0.995, max(underside.x, underside.y));
	vec3 cut_edge = mix(vec3(0.21, 0.13, 0.10), vec3(0.70, 0.53, 0.39), stripe);
	col = over(col, cut_edge, thickness * 0.91);

	vec2 ripple = vec2(
		sin(uv.y * 18.0 + slosh_phase * 5.2) * cos(uv.x * 9.0),
		cos(uv.x * 16.0 - slosh_phase * 4.4) * sin(uv.y * 10.0));
	vec2 refracted = clamp(plate + ripple * 0.0035 * slosh_energy, vec2(0.0), vec2(1.0));
	// Recover exposure density from the negative tones in plate_render.gd.
	float density = clamp((0.81 - texture(TEXTURE, refracted).r) / 0.72, 0.0, 1.0);
	float patches = 0.74 * mottling(refracted * vec2(3.3, 2.5) + vec2(1.0, 3.0));
	patches += 0.26 * mottling(refracted * 8.0);
	density = clamp(density + (patches - 0.43) * 2.1 * plate_fog * (1.0 - density), 0.0, 1.0);
	float reveal = smoothstep(0.02, 0.90, develop_progress);
	float deposit = pow(density, mix(1.85, 1.0, reveal)) * reveal;

	float grain = (hash_cell(floor(plate * vec2(360.0, 160.0))) - 0.5) * 0.105;
	vec3 glass = vec3(0.65, 0.56, 0.48) + grain;
	vec3 silver = vec3(0.075, 0.045, 0.037) + grain * 0.28;
	float bevel = (1.0 - smoothstep(0.001, 0.014, min(plate.x, plate.y))) * 0.57;
	vec3 emulsion = mix(mix(glass, silver, deposit), vec3(0.83, 0.68, 0.52), bevel);
	col = over(col, emulsion, face * clamp(0.64 + deposit * 0.36 + bevel, 0.0, 1.0));

	// A shallow reflection crosses the engraving and the glass on the same liquid plane.
	float arc = uv.y - 0.31 - 0.19 * uv.x - 0.12 * sin(uv.x * 3.6)
		- 0.035 * sin(uv.x * 8.0 + slosh_phase * 2.8) * slosh_energy;
	float streak = arc / 0.024;
	float glint = (arc - 0.037) / 0.012;
	float reflection = exp(-streak * streak) * 0.25 + exp(-glint * glint) * 0.11;
	float lamp_side = 1.0 - smoothstep(0.31, 0.94, uv.x);
	col = over(col, vec3(0.94, 0.70, 0.51),
		water * (reflection * (0.38 + 0.62 * lamp_side) + rim * (0.12 + 0.24 * lamp_side)));
	COLOR = col;
}
