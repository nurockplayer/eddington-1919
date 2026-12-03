shader_type canvas_item;
render_mode unshaded;

// V2-3 art prompt: an Edwardian walnut lightbox, copperplate-cut grain and hatching,
// warm brass screws, and a backlit photographic emulsion under the study lamp.
// Original procedural artwork. Room sampler reuses cambridge_study_night.jpg.
// A two-swatch material study selected the denser cross-cuts for the walnut.
uniform sampler2D study : source_color, repeat_disable, filter_linear;
uniform bool room_behind = false;

float grain(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

float cut(float phase) {
	float distance_to_cut = abs(fract(phase) - 0.5);
	return 1.0 - smoothstep(0.07, 0.24, distance_to_cut);
}

vec3 walnut(vec2 wood, float light) {
	float flow = wood.y + 0.85 * sin(wood.x * 0.023 + wood.y * 0.16);
	// A 4.2-unit pitch on the design canvas makes 5-pixel cuts at 1080p.
	float long_cuts = cut(flow / 4.2);
	float cross_cuts = cut(dot(wood, vec2(0.60, 0.80)) / 4.2 + 0.07 * sin(flow));
	float highlight = 0.64 + 0.07 * sin(flow * 0.31) + 0.04 * sin(flow * 0.095);
	float tone = highlight * light - 0.29 * long_cuts - 0.23 * cross_cuts;
	return mix(vec3(0.105, 0.071, 0.041), vec3(0.62, 0.46, 0.29), clamp(tone, 0.0, 1.0));
}

void fragment() {
	float fade = COLOR.a;
	vec2 uv = UV;
	vec2 p = uv * vec2(1600.0, 900.0);
	// The pane follows DeskLightbox._glass() on the 1600 × 900 design canvas.
	vec2 plate = abs(p - vec2(800.0, 414.0)) - vec2(576.0, 306.0);
	float edge = max(plate.x, plate.y);
	// The inset case covers the original lightbox in this crop, below the lamp.
	vec3 room = texture(study, vec2(0.30, 0.32) + uv * vec2(0.70, 0.60)).rgb;
	vec2 lamp = uv - vec2(0.18, 0.21);
	float pool = exp(-dot(lamp * vec2(2.3, 2.7), lamp * vec2(2.3, 2.7)));
	vec3 surface = room * (0.50 + 0.34 * pool);

	// The case rests on the study desktop. The shaft of lamplight catches its grain.
	if (p.y > 748.0) {
		float falloff = (uv.x - 0.32) * 3.6;
		float spill = exp(-falloff * falloff);
		surface = walnut(vec2(p.x + p.y * 0.18, p.y), 0.70 + 0.26 * spill);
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
		float light = exp(-0.91 * dot(pane, pane));
		float fog = 0.5 + 0.26 * sin(p.x * 0.018 + sin(p.y * 0.031))
			+ 0.24 * sin(p.y * 0.023 + p.x * 0.024);
		float silver = 0.022 * (grain(p) - 0.5) + 0.019 * fog;
		float hatch = 0.13 * cut((p.x - 2.1 * p.y) / 6.4) * (1.0 - light);
		surface = mix(vec3(0.81, 0.74, 0.62), vec3(1.0, 0.98, 0.90), light) + silver - hatch;
		// The rebate is dark. The polished bevel catches the light inside it.
		float depth = -edge;
		surface -= vec3(0.17, 0.13, 0.088) * (1.0 - smoothstep(1.0, 3.8, depth));
		float bevel = smoothstep(2.0, 4.0, depth) * (1.0 - smoothstep(6.0, 10.0, depth));
		float reflection = mix(0.50, 0.85, 1.0 - uv.x * uv.y);
		surface = mix(surface, vec3(1.0, 0.93, 0.76), bevel * reflection);
		surface -= vec3(0.065, 0.052, 0.035) * (1.0 - smoothstep(0.4, 1.9, abs(depth - 12.0)));
	}
	float opacity = 1.0;
	if (room_behind) {
		float case_edge = edge - ((p.y >= 414.0 && plate.y > 0.0) ? 34.0 : 25.0);
		opacity = 1.0 - smoothstep(-1.0, 2.0, case_edge);
		float shadow = 0.33 * (1.0 - smoothstep(0.0, 20.0, max(shadow_edge.x, shadow_edge.y)));
		surface = mix(vec3(0.13, 0.087, 0.052), surface, opacity);
		opacity = max(opacity, shadow);
	}
	COLOR = vec4(surface, opacity * fade);
}
