shader_type canvas_item;
// Provenance: original procedural engraving for Eddington 1919, V2-1.
// Art brief: cut warm laid-paper sky into hatched cloud banks, a ruled lunar
// limb, and tapered corona streamers inspired by the game's title plate.
// The drifting cloud field and star positions come from EclipseSim.

uniform sampler2D cloud_tex : repeat_enable, filter_linear;
uniform vec2 sun_uv = vec2(0.0, 0.0);
uniform vec2 wind = vec2(0.0042, 0.0026);
uniform float cloud_time = 0.0;
uniform float middle_seam_time = -100.0;
uniform float darkness : hint_range(0.0, 1.0) = 1.0; // 0 pre-totality overcast, 1 full totality
uniform float contact : hint_range(0.0, 1.0) = 1.0;  // 1 moon centered on sun
uniform float diamond : hint_range(0.0, 1.0) = 0.0;  // Third-contact diamond ring
uniform float beads : hint_range(0.0, 1.0) = 0.0;    // Baily's beads
uniform bool returning_daylight = false;
uniform vec2 star_pos[12];

// Screen position of the eclipsed Sun: shifted slightly right-of-center so the
// upstream wind side (left/lower-left) gives an 8-12 second visual forecast!
uniform vec2 sun_screen = vec2(0.60, 0.46);
uniform float sun_radius_px = 38.0;
uniform vec2 viewport_size = vec2(1280.0, 480.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float sample_cloud_with_seam(vec2 uv, float t) {
	float dens = texture(cloud_tex, uv).r;
	float elapsed = t - middle_seam_time;
	if (middle_seam_time >= 0.0 && abs(elapsed) < 9.0) {
		vec2 along = normalize(wind);
		vec2 sun_t = sun_uv - wind * t;
		vec2 offset = uv - sun_t - 2.25 * wind * elapsed;
		float side = dot(offset, vec2(-along.y, along.x));
		float scallop = 0.005 * (sin(side * 96.0) + 0.5 * sin(side * 211.0)) * smoothstep(0.010, 0.034, abs(side));
		vec2 island = vec2((dot(offset, along) + 0.006 + scallop) / 0.020, side / 0.048);
		float d = 0.020 * (length(island) - 1.0);
		float cover = (1.0 - smoothstep(-0.001, 0.001, d)) * (1.0 - smoothstep(7.0, 9.0, abs(elapsed)));
		dens = mix(dens, max(dens, 0.93), cover);
	}
	return dens;
}

// A stroke in layout pixels, antialiased at the actual framebuffer scale.
float cut(float dist, float width, float aa) {
	return 1.0 - smoothstep(max(0.0, width - aa), width + aa, abs(dist));
}

float ruled_hatch(float coord, float pitch, float width, float aa) {
	float dist = (fract(coord / pitch + 0.5) - 0.5) * pitch;
	return cut(dist, width, aa);
}

// Each cut has its own curvature, length and taper. Wider bundles on both
// sides form the main streamers, with smaller fans around the poles.
float corona_cuts(float angle, float r, float count, float phase, float radius, float aa) {
	float twist = (0.14 * sin(angle * 3.0 - 0.3) + 0.06 * sin(angle * 7.0 + phase)) * (r - 1.0);
	float track = (angle + twist) * count / TAU + phase;
	float index = floor(track + 0.5);
	float seed = hash21(vec2(mod(index, count), count));
	float direction = (index - phase) * TAU / count;
	float fan = pow(abs(cos(direction - 0.24)), 5.0);
	float tuft = pow(0.5 + 0.5 * sin(direction * 5.0 + 1.2), 3.0);
	float end = 1.22 + (0.30 + 1.95 * fan + 0.86 * tuft) * (0.35 + 0.65 * seed);
	float taper = 1.0 - smoothstep(mix(1.0, end, 0.36), end, r);
	float dist = (track - index) * TAU / count * r * radius;
	float width = mix(0.35, 0.95, seed) * mix(0.45, 1.0, taper);
	return cut(dist, width, aa) * taper * mix(0.55, 1.0, seed);
}

float engraved_star(vec2 offset, float size, float aa) {
	// An incised point with a longer facet on one diagonal.
	vec2 p = abs(vec2(offset.x + offset.y * 0.31, offset.y - offset.x * 0.31));
	return 1.0 - smoothstep(size - aa, size + aa, p.x + p.y * 0.72);
}

void fragment() {
	vec2 px = UV * viewport_size;
	vec2 delta_px = px - sun_screen * viewport_size;
	float aa = 0.5 * max(fwidth(px.x), fwidth(px.y));
	vec2 lp = delta_px / sun_radius_px;
	float r = length(lp);
	float angle = atan(lp.y, lp.x);

	// Keep the live forecast aligned with the simulation's wind and cloud track.
	vec2 along = normalize(wind);
	vec2 across = vec2(-along.y, along.x);
	vec2 c_uv = sun_uv - wind * cloud_time + (along * delta_px.x + across * delta_px.y) * 0.00025;
	float density = sample_cloud_with_seam(c_uv, cloud_time);

	// Flat paper and ink tints shift at contact. Stroke weight, cross-hatching
	// and the curved cloud banks supply the spatial tones.
	vec3 paper = mix(vec3(0.77, 0.68, 0.54), vec3(0.245, 0.208, 0.173), darkness);
	vec3 ink = mix(vec3(0.27, 0.207, 0.151), vec3(0.081, 0.066, 0.056), darkness);
	float wander = 0.65 * sin(px.x * 0.022 + px.y * 0.011) + 0.34 * sin(px.x * 0.061 - px.y * 0.027);
	float sky_hatch = ruled_hatch(0.87 * px.y - 0.49 * px.x + wander, 4.2, mix(0.49, 0.93, darkness), aa);
	float cross_hatch = ruled_hatch(0.57 * px.y + 0.82 * px.x - wander, 4.6, 0.54, aa);
	vec3 col = mix(paper, ink, sky_hatch * 0.65 + cross_hatch * 0.17 * darkness);

	float cloud_mass = smoothstep(0.21, 0.48, density);
	float cloud_shadow = smoothstep(0.43, 0.93, density);
	float cloud_cut = ruled_hatch(0.98 * px.y + 0.20 * px.x + wander + density * 18.0,
		4.4, mix(0.53, 1.35, cloud_shadow), aa);
	float cloud_cross = ruled_hatch(0.72 * px.y - 0.69 * px.x - wander - density * 8.0, 4.7, 0.76, aa);
	vec3 cloud_paper = mix(vec3(0.86, 0.77, 0.62), vec3(0.32, 0.27, 0.213), darkness);
	cloud_paper = mix(cloud_paper, paper, cloud_shadow * 0.7);
	vec3 bank = mix(cloud_paper, ink, cloud_cut * 0.69 + cloud_cross * 0.29 * cloud_shadow);
	col = mix(col, bank, cloud_mass);

	float night = smoothstep(0.39, 1.0, darkness);
	// Match the simulation's clear fraction for stars and faint streamers.
	// The high-contrast lunar edge and solar cuts remain legible through haze.
	float transmittance = 1.0 - density;
	float limb_visibility = sqrt(transmittance);
	vec3 highlight = vec3(0.99, 0.90, 0.72);

	// Sparse background stipple, fixed to the plate. The Hyades below retain
	// the simulation's exact coordinates and relative brightness ordering.
	vec2 cell = floor((px + vec2(23.0, 13.0)) / 39.0);
	float seed = hash21(cell);
	vec2 point = (cell + vec2(0.24 + 0.52 * hash21(cell + 11.0), 0.23 + 0.53 * hash21(cell + 23.0))) * 39.0;
	float stipple = engraved_star(px + vec2(23.0, 13.0) - point, 1.35, aa);
	col = mix(col, highlight, stipple * step(0.79, seed) * night * 0.70 * transmittance);
	if (night > 0.0 && r < 4.5) {
		for (int i = 0; i < 12; i++) {
			float weight = 1.0 - float(i) * 0.050;
			float star = engraved_star((lp - star_pos[i]) * sun_radius_px, 1.05 + 1.85 * weight, aa);
			col = mix(col, highlight, star * night * weight * transmittance);
		}
	}

	// Photosphere rules follow the crescent and the lunar silhouette.
	float offset = 1.0 - contact;
	vec2 moon_center = vec2(2.15, -0.15) * (returning_daylight ? -offset : offset);
	float moon_r = length(lp - moon_center) * sun_radius_px;
	float sun_edge = (r - 1.0) * sun_radius_px;
	float moon_edge = moon_r - sun_radius_px;
	float sun_disc = 1.0 - smoothstep(-aa, aa, sun_edge);
	float moon_disc = 1.0 - smoothstep(-aa, aa, moon_edge);
	float crescent = sun_disc * (1.0 - moon_disc) * (1.0 - night);
	float sun_rules = ruled_hatch(sun_edge + wander * 0.44, 4.4, 0.70, aa);
	vec3 sun_paper = mix(highlight, vec3(0.60, 0.39, 0.22), sun_rules * 0.62);
	col = mix(col, sun_paper, crescent * limb_visibility);

	// Two interleaved families of tapered cuts and an engraved inner rim.
	if (night > 0.0 && r > 0.97 && r < 4.4) {
		float corona = max(corona_cuts(angle, r, 107.0, 0.0, sun_radius_px, aa),
			corona_cuts(angle, r, 69.0, 0.47, sun_radius_px, aa) * 0.73);
		corona *= smoothstep(-aa, aa, sun_edge) * (1.0 - moon_disc);
		float rim = cut(sun_edge - 1.1, 0.87, aa);
		float corona_ink = corona * transmittance * 1.32 + rim * limb_visibility * 0.82;
		col = mix(col, highlight, clamp(night * corona_ink, 0.0, 1.0));
	}

	float lunar_rule = cut(moon_edge + 2.7, 0.6, aa) * (0.65 + 0.35 * sin(angle * 11.0));
	vec3 moon_paper = mix(paper, vec3(0.073, 0.053, 0.041), mix(0.38, 1.0, night));
	moon_paper = mix(moon_paper, vec3(0.048, 0.035, 0.027), cross_hatch * mix(0.29, 0.56, night));
	moon_paper += vec3(0.145, 0.112, 0.077) * lunar_rule;
	col = mix(col, moon_paper, moon_disc * mix(0.75, 1.0, night) * limb_visibility);

	// Third contact: individual beads comb outward from the bright limb.
	// The diamond is a denser fan of cuts on the same side of the rim.
	if (beads + diamond > 0.0) {
		float edge_angle = -0.07;
		float bead_cuts = 0.0;
		for (int b = 0; b < 4; b++) {
			float a = edge_angle + (float(b) - 1.5) * 0.16;
			vec2 axis = vec2(cos(a), sin(a));
			vec2 p = (lp - axis) * sun_radius_px;
			float outwards = dot(p, axis);
			float side = dot(p, vec2(-axis.y, axis.x));
			float taper = 1.0 - smoothstep(2.0, 9.0 + float(b) * 3.0, outwards);
			float line = cut(side, taper * 1.1, aa) * taper * smoothstep(-2.0, 0.0, outwards);
			bead_cuts = max(bead_cuts, line);
		}
		vec2 edge = vec2(cos(edge_angle), sin(edge_angle));
		vec2 p = (lp - edge) * sun_radius_px;
		float outwards = dot(p, edge);
		float side = dot(p, vec2(-edge.y, edge.x));
		float fan_width = 1.0 + max(0.0, outwards) * 0.15;
		float ray = clamp(floor(side / fan_width + 0.5), -4.0, 4.0);
		float reach = 23.0 + hash21(vec2(ray + 4.0, 9.0)) * 24.0 - abs(ray) * 3.3;
		float taper = (1.0 - smoothstep(4.0, reach, outwards)) * smoothstep(-2.0, 1.0, outwards);
		float fan = cut(side - ray * fan_width, taper * 0.96, aa) * taper;
		float diamond_core = engraved_star(p, 3.0, aa);
		float contact_ink = max(beads * bead_cuts, diamond * max(fan, diamond_core));
		col = mix(col, highlight, contact_ink * limb_visibility);
	}

	COLOR = vec4(col, 1.0);
}
