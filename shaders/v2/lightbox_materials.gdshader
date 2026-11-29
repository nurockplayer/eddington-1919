shader_type canvas_item;
render_mode unshaded;

// V2-3 art prompt: an Edwardian walnut lightbox, copperplate-cut grain and hatching,
// warm brass screws, and a backlit photographic emulsion under the study lamp.
// Original procedural artwork. Room sampler reuses cambridge_study_night.jpg.
// A two-swatch material study selected the denser cross-cuts for the walnut.
uniform sampler2D study : source_color, repeat_disable, filter_linear;

float grain(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

float cut(float phase) {
	float distance_to_cut = abs(fract(phase) - 0.5);
	return 1.0 - smoothstep(0.07, 0.24, distance_to_cut);
}

vec3 walnut(vec2 wood, float light) {
	float flow = wood.y + 2.2 * sin(wood.x * 0.017 + wood.y * 0.12)
		+ 0.8 * sin(wood.x * 0.047 + wood.y * 0.28);
	float long_cuts = cut(flow / 3.6) * (0.48 + 0.52 * sin(wood.x * 0.031 + flow) * sin(wood.x * 0.031 + flow));
	float cross_cuts = cut((wood.x + wood.y * 1.5) / 4.6 + 0.12 * sin(flow));
	float tone = 0.52 + 0.21 * sin(flow * 0.42) + 0.13 * sin(flow * 0.15)
		- 0.25 * long_cuts - 0.12 * cross_cuts;
	return mix(vec3(0.124, 0.071, 0.039), vec3(0.565, 0.374, 0.203), clamp(tone * light, 0.0, 1.0));
}

void fragment() {
	vec2 uv = UV;
	vec2 p = uv * vec2(1600.0, 900.0);
	// The pane follows DeskLightbox._glass() on the 1600 × 900 design canvas.
	vec2 plate = abs(p - vec2(800.0, 414.0)) - vec2(576.0, 306.0);
	float edge = max(plate.x, plate.y);
	vec3 room = texture(study, vec2(0.395, 0.21) + uv * vec2(0.605, 0.72)).rgb;
	vec2 lamp = uv - vec2(0.17, 0.29);
	float pool = exp(-dot(lamp * vec2(2.3, 2.7), lamp * vec2(2.3, 2.7)));
	vec3 surface = room * (0.50 + 0.34 * pool);

	// The case rests on the study desktop. The shaft of lamplight catches its grain.
	if (p.y > 748.0) {
		float falloff = (uv.x - 0.32) * 3.6;
		float spill = exp(-falloff * falloff);
		surface = walnut(vec2(p.x + p.y * 0.18, p.y * 1.3), 0.42 + 0.36 * spill);
		surface *= 0.72 + 0.28 * smoothstep(748.0, 769.0, p.y);
		surface -= vec3(0.036) * cut(1.0 + (p.y - 748.0) / 48.0);
	}

	vec2 shadow_edge = abs(p - vec2(803.0, 426.0)) - vec2(599.0, 328.0);
	surface *= mix(0.29, 1.0, smoothstep(0.0, 20.0, max(shadow_edge.x, shadow_edge.y)));

	if (edge < 34.0 && p.y >= 414.0 && plate.y > 0.0) {
		surface = walnut(p + vec2(0.0, 63.0), 0.79);
		surface *= mix(1.0, 0.48, smoothstep(27.0, 33.0, plate.y));
	}
	if (edge < 25.0) {
		// Mitred rails with a narrow bead and an inset lip.
		vec2 rail = plate.x > plate.y ? p.yx : p;
		float rail_light = 0.82 + 0.58 * pool;
		surface = walnut(rail, rail_light);
		surface *= 0.66 + 0.32 * smoothstep(4.0, 11.0, edge);
		surface += vec3(0.17, 0.105, 0.052) * (1.0 - smoothstep(0.6, 1.65, abs(edge - 22.0)));
		surface += vec3(0.14, 0.09, 0.051) * (1.0 - smoothstep(0.5, 1.4, abs(edge - 7.0)));
		surface *= 0.61 + 0.39 * smoothstep(0.0, 3.0, abs(plate.x - plate.y));
		vec2 screw = plate - vec2(13.5);
		float radius = length(screw);
		vec3 brass = mix(vec3(0.23, 0.12, 0.045), vec3(0.82, 0.61, 0.32),
			clamp(0.61 - (screw.x + screw.y) * 0.053, 0.15, 1.0));
		brass *= 1.0 - 0.64 * (1.0 - smoothstep(0.35, 1.1, abs(screw.x * 0.6 + screw.y)));
		surface = mix(surface, vec3(0.10, 0.059, 0.028), 1.0 - smoothstep(5.9, 7.0, radius));
		surface = mix(surface, brass, 1.0 - smoothstep(4.3, 5.4, radius));
	}
	if (edge <= 0.0) {
		vec2 pane = (p - vec2(742.0, 375.0)) / vec2(576.0, 306.0);
		float light = exp(-0.49 * dot(pane, pane));
		float fog = 0.5 + 0.26 * sin(p.x * 0.018 + sin(p.y * 0.031))
			+ 0.24 * sin(p.y * 0.023 + p.x * 0.024);
		float silver = 0.022 * (grain(p) - 0.5) + 0.019 * fog;
		float stipple = 0.016 * cut((p.x - 2.1 * p.y) / 6.4) * (1.0 - light);
		surface = mix(vec3(0.67, 0.55, 0.40), vec3(0.978, 0.916, 0.77), light) + silver - stipple;
		// Polished glass edge surrounding the slightly denser silver emulsion.
		float emulsion = smoothstep(9.0, 12.0, -edge);
		surface += vec3(0.075, 0.071, 0.065) * (1.0 - emulsion);
		surface -= vec3(0.14, 0.11, 0.077) * (1.0 - smoothstep(1.0, 6.0, -edge));
		surface -= vec3(0.058, 0.041, 0.025) * (1.0 - smoothstep(0.0, 1.4, abs(edge + 11.0)));
	}
	COLOR = vec4(surface, 1.0);
}
