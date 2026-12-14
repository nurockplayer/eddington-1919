shader_type canvas_item;
// Provenance: original procedural engraving treatment for Eddington 1919 v3.
// One shared layer shader for every depth layer of the Sundy panorama:
// luminance maps to mix(ink, paper); darkness reveals more ruled hatching
// (a tonal art map) instead of multiplying towards black. The moon shadow is
// a large soft ellipse swept west -> east with a per-layer delay set by
// sundy_lighting.gd, which drives all the "global" values below from one
// eclipse_t so every layer shares the same ink and paper.

uniform float eclipse_t : hint_range(0.0, 1.0) = 0.0;  // partial-phase dimming
uniform float west_dim : hint_range(0.0, 1.0) = 0.0;   // west side darkens first
uniform float umbra_x = -10.0;        // ellipse centre, layer heights from layer centre
uniform vec2 umbra_radius = vec2(2.4, 1.5);
uniform float umbra_soft = 0.30;
uniform float daylight_return : hint_range(0.0, 1.0) = 0.0;
uniform float layer_aspect = 1.8;     // texture width / height
uniform vec3 day_paper : source_color = vec3(0.925, 0.875, 0.775);
uniform vec3 day_ink : source_color = vec3(0.30, 0.205, 0.125);
uniform vec3 night_paper : source_color = vec3(0.385, 0.425, 0.49);
uniform vec3 night_ink : source_color = vec3(0.065, 0.075, 0.175);
uniform vec3 warm_ink : source_color = vec3(0.93, 0.60, 0.31);
uniform float hatch_pitch = 3.0;      // texture pixels between cuts (~5 px at 1080)
uniform float sky_key = 0.0;          // 1 keys pale paper sky out of a placeholder photo
uniform vec2 sky_key_y = vec2(0.36, 0.52);
uniform float sky_key_lum = 0.80;
uniform float horizon_glow : hint_range(0.0, 1.0) = 0.0;
uniform float horizon_y = 1.0;
uniform float rim_light : hint_range(0.0, 1.0) = 0.0;
uniform float bands : hint_range(0.0, 1.0) = 0.0;
uniform float ground_y = 0.7;
uniform float band_time = 0.0;
uniform float flecks : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fleck_rect = vec4(0.33, 0.70, 0.52, 0.11);
uniform float fleck_phase = 0.5;
uniform bool replace_ground = false;
uniform sampler2D clean_ground : filter_linear_mipmap, repeat_disable;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Box-filtered coverage of one family of parallel cuts. Past the Nyquist
// limit it settles to the mean ink coverage, so zooming out never moires.
// `footprint` = screen-space derivative of `coord`, taken in fragment().
float ruled(float coord, float pitch, float width, float fp) {
	float footprint = max(fp, 0.0001);
	float dist = (fract(coord / pitch + 0.5) - 0.5) * pitch;
	float cov = clamp(0.5 + (dist + width) / footprint, 0.0, 1.0)
		- clamp(0.5 + (dist - width) / footprint, 0.0, 1.0);
	float mean_cov = clamp(2.0 * width / pitch, 0.0, 1.0);
	return mix(cov, mean_cov, smoothstep(0.35 * pitch, 0.9 * pitch, footprint));
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	// The registered far plate has clean ground under the camp's baked reflections.
	if (replace_ground) {
		float footline = mix(0.837, 0.787, pow(smoothstep(0.27, 0.65, UV.x), 1.35));
		src = mix(src, texture(clean_ground, UV), smoothstep(footline, footline + 0.013, UV.y));
	}
	float lum = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	float fpx = max(fwidth(px.x), fwidth(px.y));

	vec2 q = vec2((UV.x - 0.5) * layer_aspect - umbra_x, UV.y - 0.4);
	float ell = length(q / umbra_radius);
	float umbra = 1.0 - smoothstep(1.0 - umbra_soft, 1.0 + umbra_soft, ell);
	float dim = clamp(eclipse_t + west_dim * (1.0 - UV.x) * 0.35, 0.0, 1.0);
	float p = daylight_return;
	float stage = 6.0 * (p + 0.8 * p * (1.0 - p) * (0.5 - UV.x));
	float daylight = (floor(stage) + smoothstep(0.0, 1.0, fract(stage))) / 6.0;
	float dark = mix(dim, 1.0, umbra) * (1.0 - daylight);

	vec3 paper = mix(day_paper, night_paper, dark);
	vec3 ink = mix(day_ink, night_ink, dark);
	// Keep the source engraving's own lines; tone comes from the cuts below.
	float ground_night = dark * step(horizon_y, UV.y);
	float base = mix(1.0, smoothstep(0.08, 0.92, lum), mix(0.82, 0.65, ground_night));
	vec3 col = mix(ink, paper, base);

	float tone = lum * (1.0 - 0.62 * dark);
	float pitch = hatch_pitch * mix(1.0, 0.68, ground_night);
	float w = pitch * 0.17;
	float h1 = ruled(dot(px, vec2(0.954, -0.300)), pitch, w, fpx);
	float h2 = ruled(dot(px, vec2(0.300, 0.954)), pitch, w * 1.1, fpx);
	float h3 = ruled(dot(px, vec2(0.707, 0.707)), pitch * 0.9, w * 1.25, fpx);
	float cover = h1 * smoothstep(0.0, 0.12, 0.82 - tone);
	cover = max(cover, h2 * smoothstep(0.0, 0.12, 0.58 - tone));
	cover = max(cover, h3 * smoothstep(0.0, 0.12, 0.36 - tone));
	col = mix(col, ink, cover * 0.9);

	if (bands > 0.0) {
		float wave = px.x * 0.9 + px.y * 0.35 + 6.0 * sin(px.y * 0.05 + band_time * 1.7);
		float stripe = 0.5 + 0.5 * sin(wave * 0.06 - band_time * 9.0);
		float m = smoothstep(0.55, 0.85, stripe) * smoothstep(ground_y, ground_y + 0.04, UV.y) * bands;
		float hb = ruled(dot(px, vec2(0.6, 0.8)), hatch_pitch, hatch_pitch * 0.24, fpx);
		col = mix(col, ink, m * hb * 0.8);
	}

	if (flecks > 0.0) {
		vec2 inside = step(fleck_rect.xy, UV) * step(UV, fleck_rect.xy + fleck_rect.zw);
		float cell_px = 16.0;
		vec2 cell = floor(px / cell_px);
		vec2 centre = (cell + vec2(0.3 + 0.4 * hash21(cell), 0.3 + 0.4 * hash21(cell + 7.0))) * cell_px;
		vec2 rel = px - centre;
		float r = 3.3;
		float disc = 1.0 - smoothstep(r - 0.6, r + 0.6, length(rel));
		float bite = 1.0 - smoothstep(r - 0.6, r + 0.6, length(rel - vec2(fleck_phase * 2.6, -0.8)));
		float crescent = disc * (1.0 - bite) * step(0.45, hash21(cell + 3.0));
		col = mix(col, min(paper * 1.12, vec3(1.0)), crescent * flecks * inside.x * inside.y);
	}

	if (horizon_glow > 0.0) {
		float band = 1.0 - smoothstep(0.0, 0.055, abs(UV.y - horizon_y));
		float hz = ruled(px.y, hatch_pitch * 0.9, hatch_pitch * 0.15, fpx);
		col = mix(col, warm_ink, hz * band * horizon_glow * 0.85);
	}

	if (rim_light > 0.0) {
		vec2 lit_uv = UV - vec2(0.5, 2.0) * fpx * TEXTURE_PIXEL_SIZE;
		float rim = clamp(src.a - texture(TEXTURE, lit_uv).a, 0.0, 1.0);
		col = mix(col, mix(night_paper, warm_ink, 0.28), rim * rim_light * 0.8);
	}

	float key = sky_key * (1.0 - smoothstep(sky_key_y.x, sky_key_y.y, UV.y))
		* smoothstep(sky_key_lum - 0.07, sky_key_lum + 0.02, lum);
	COLOR = vec4(col, src.a * (1.0 - key));
}
