shader_type canvas_item;
render_mode blend_premul_alpha;

// Self-authored procedural treatment of the tray engraving and negative.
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
	// The glass widens toward the viewer.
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
	vec2 plate = glass_uv(uv);
	float face = smoothstep(-0.003, 0.002, edge_distance(plate));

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

	// Measure from the plate centre in framebuffer pixels. Smooth random cells
	// keep the grain legible at 720p and fixed to the glass as the developer moves.
	mat2 uv_per_pixel = mat2(dFdx(uv), dFdy(uv));
	vec2 grain_px = inverse(uv_per_pixel) * (uv - vec2(0.5, 0.485));
	float emulsion_density = clamp((0.81 - texture(TEXTURE, clamp(plate, vec2(0.0), vec2(1.0))).r)
		/ 0.72, 0.0, 1.0);
	float fine_grain = (mottling(grain_px / 2.2) - 0.5) * 0.180;
	float silver_grain = (mottling(grain_px / 3.1 + vec2(17.0, 5.0)) - 0.5) * 0.220;
	float grain = (fine_grain + silver_grain * emulsion_density) * reveal;
	vec3 glass = vec3(0.65, 0.56, 0.48);
	vec3 silver = vec3(0.075, 0.045, 0.037);
	vec3 negative = mix(glass, silver, deposit);
	// Keep the dense star cores dark while the surrounding silver gains texture.
	negative += grain * smoothstep(0.04, 0.24, negative.g);
	float bevel = (1.0 - smoothstep(0.001, 0.014, min(plate.x, plate.y))) * 0.18;
	vec3 emulsion = mix(negative, vec3(0.83, 0.68, 0.52), bevel);
	vec4 col = over(vec4(0.0), emulsion, clamp(0.64 + deposit * 0.36 + bevel, 0.0, 1.0));

	// The developer tints the whole face and carries a soft safelight reflection.
	float arc = uv.y - 0.31 - 0.19 * uv.x - 0.12 * sin(uv.x * 3.6)
		- 0.035 * sin(uv.x * 8.0 + slosh_phase * 2.8) * slosh_energy;
	float streak = arc / 0.024;
	float glint = (arc - 0.037) / 0.012;
	float reflection = exp(-streak * streak) * 0.20 + exp(-glint * glint) * 0.08;
	float lamp_side = 1.0 - smoothstep(0.31, 0.94, uv.x);
	col = over(col, vec3(0.38, 0.14, 0.10), 0.19);
	col = over(col, vec3(0.90, 0.48, 0.36), reflection * (0.38 + 0.62 * lamp_side));

	// Inner edge of the engraved near rim, in the transformed plate quad's UVs.
	float near_rim = 0.754 - 0.050 * uv.x;
	COLOR = col * face * (1.0 - smoothstep(near_rim - 0.004, near_rim, uv.y));
}
