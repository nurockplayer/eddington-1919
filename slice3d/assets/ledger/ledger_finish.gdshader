shader_type spatial;

uniform int surface_kind = 0;
uniform sampler2D fibre : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paper_roughness : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D lettering : filter_linear, repeat_disable;
uniform float ink_reveal = 0.0;
uniform float ink_roughness = 0.82;

varying vec3 book_position;

void vertex() {
	book_position = VERTEX;
}

float grain(float cycles) {
	return sin(TAU * cycles) * (1.0 - smoothstep(0.22, 0.72, fwidth(cycles)));
}

void fragment() {
	if (surface_kind == 2) {
		// Two woven directions over the board, with pressed hinges at the spine.
		float warp = grain(2900.0 * (book_position.x + 0.31 * book_position.y));
		float weft = grain(2650.0 * (book_position.z - 0.27 * book_position.y));
		float hinge = exp(-abs(abs(book_position.x) - 0.012) * 1200.0);
		float rubbed = smoothstep(0.43, 0.5, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
		ALBEDO = vec3(0.066, 0.024, 0.020) * (1.0 + 0.12 * warp * weft + 0.22 * rubbed - 0.3 * hinge);
		ROUGHNESS = 0.87 + 0.055 * warp * weft - 0.10 * rubbed;
	} else if (surface_kind == 1) {
		float along = book_position.x + book_position.z;
		float layer = 4780.0 * book_position.y + sin(along * 764.0) * 0.14;
		float stack = 0.58 * grain(layer) + 0.42 * grain(layer * 0.19);
		float binding = smoothstep(0.002, 0.024, abs(book_position.x));
		ALBEDO = vec3(0.57, 0.43, 0.28) * (0.75 + 0.25 * binding + 0.11 * stack);
		ROUGHNESS = 0.86 + 0.09 * stack;
	} else {
		float fibres = texture(fibre, UV).r;
		float laid = grain(book_position.z * 1750.0);
		float chain = pow(0.5 + 0.5 * grain(book_position.x * 52.0), 12.0);
		float gutter = 1.0 - smoothstep(0.001, 0.027, abs(book_position.x));
		float side = smoothstep(0.147, 0.172, abs(book_position.x));
		float ends = smoothstep(0.080, 0.120, abs(book_position.z));
		float falloff = max(gutter, max(side, ends));
		float mottle = sin(dot(book_position.xz, vec2(75.0, 94.0)))
			* sin(dot(book_position.xz, vec2(43.0, -51.0)));
		vec3 paper = vec3(0.69, 0.71, 0.58) * (0.63 + 0.38 * fibres
			+ 0.024 * laid - 0.035 * chain - 0.22 * falloff + 0.045 * mottle);
		paper *= mix(0.60, 1.0, smoothstep(-0.010, 0.010, book_position.x));

		// Supersample the live canvas across the projected pixel footprint.
		vec2 dx = dFdx(UV) * 0.29;
		vec2 dy = dFdy(UV) * 0.29;
		vec3 mark = 0.25 * (texture(lettering, UV + dx + dy).rgb + texture(lettering, UV - dx + dy).rgb
			+ texture(lettering, UV + dx - dy).rgb + texture(lettering, UV - dx - dy).rgb);
		// A left-to-right wipe within each of the three successive writing lines.
		float line = clamp(floor((UV.y * 1080.0 - 296.0) / 90.0), 0.0, 2.0);
		float stroke = (line + clamp((UV.x - 0.55) / 0.42, 0.02, 0.97)) / 3.0;
		float written = smoothstep(stroke - 0.006, stroke + 0.006, ink_reveal);
		float live_page = step(0.5, UV.x);
		float ink = mark.g * mix(1.0, written, live_page);
		paper = mix(paper, vec3(0.34, 0.22, 0.17), mark.b * 0.38);
		paper = mix(paper, vec3(0.075, 0.044, 0.028), mark.r);
		vec3 ink_tone = mix(vec3(0.014, 0.031, 0.100), vec3(0.020, 0.031, 0.052), live_page);
		ALBEDO = mix(paper, ink_tone, ink);
		SPECULAR = mix(0.25, 0.55, ink);
		ROUGHNESS = mix(0.68 + 0.25 * texture(paper_roughness, UV).r + 0.02 * laid, ink_roughness, ink);
	}
}
