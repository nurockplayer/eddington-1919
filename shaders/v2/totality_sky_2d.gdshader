shader_type canvas_item;
// Provenance: original procedural engraving for Eddington 1919, V2-1.
// Art brief: cut warm laid-paper sky into hatched cloud banks, a ruled lunar
// limb, and tapered corona streamers inspired by the game's title plate.
// The drifting cloud field and star positions come from EclipseSim.
// V2-10 brief: original procedural cuts, with faceted points on the limb and
// an uneven fan of long burin strokes. Lift the paper tone under its ruling.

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

float ruled_hatch(float coord, float pitch, float width, float footprint) {
	// Coverage is the difference between the two filtered edges of the cut.
	float dist = (fract(coord / pitch + 0.5) - 0.5) * pitch;
	return clamp(0.5 + (dist + width) / footprint, 0.0, 1.0)
		- clamp(0.5 + (dist - width) / footprint, 0.0, 1.0);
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

	// The sky and clouds share the same parallel cuts. Density changes their
	// weight without overlaying a second ruling.
	vec3 paper = mix(vec3(0.77, 0.68, 0.54), vec3(0.245, 0.208, 0.173), darkness);
	vec3 ink = mix(vec3(0.27, 0.207, 0.151), vec3(0.081, 0.066, 0.056), darkness);
	float cloud_mass = smoothstep(0.21, 0.48, density);
	float cloud_shadow = smoothstep(0.43, 0.93, density);
	vec3 cloud_paper = mix(vec3(0.86, 0.77, 0.62), vec3(0.32, 0.27, 0.213), darkness);
	cloud_paper = mix(cloud_paper, paper, cloud_shadow * 0.7);
	float transmittance = 1.0 - density;
	vec3 highlight = vec3(0.99, 0.90, 0.72);
	vec2 diamond_axis = normalize(vec2(2.15, -0.15));
	vec2 from_bead = lp - diamond_axis;
	float diamond_light = 0.0;
	vec3 sky_paper = mix(paper, cloud_paper, cloud_mass);
	if (diamond > 0.0) {
		float sun_clear = 1.0 - sample_cloud_with_seam(sun_uv - wind * cloud_time, cloud_time);
		diamond_light = diamond * mix(sun_clear, min(sun_clear, transmittance), 0.45);
		float wash = mix(0.14, 0.55, 1.0 - smoothstep(1.0, 10.0, length(from_bead)));
		sky_paper = mix(sky_paper, highlight, diamond_light * wash);
	}
	float stroke_width = mix(mix(0.55, 1.01, darkness), mix(0.63, 1.40, cloud_shadow), cloud_mass);
	float sky_ruling = dot(px, vec2(-0.30, 0.954));
	float sky_hatch = ruled_hatch(sky_ruling, 4.4, stroke_width, fwidth(sky_ruling));
	vec3 col = mix(sky_paper, ink, sky_hatch * 0.67);

	float night = smoothstep(0.39, 1.0, darkness);
	// Match the simulation's clear fraction for stars and faint streamers.
	// The high-contrast lunar edge and solar cuts remain legible through haze.
	float limb_visibility = sqrt(transmittance);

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
	float sun_rules = ruled_hatch(sun_edge, 4.4, 0.48, aa * 2.0);
	vec3 sun_paper = mix(vec3(1.0, 0.985, 0.95), vec3(0.89, 0.83, 0.73), sun_rules);
	col = mix(col, sun_paper, crescent * pow(transmittance, 0.12));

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
	float moon_ruling = dot(px, vec2(0.82, 0.57));
	float moon_hatch = ruled_hatch(moon_ruling, 4.6, 0.54, fwidth(moon_ruling));
	moon_paper = mix(moon_paper, vec3(0.048, 0.035, 0.027), moon_hatch * mix(0.29, 0.56, night));
	moon_paper += vec3(0.145, 0.112, 0.077) * lunar_rule;
	col = mix(col, moon_paper, moon_disc * mix(0.75, 1.0, night) * limb_visibility);

	if (beads > 0.0 && abs(sun_edge) < 9.0) {
		float bead_cuts = 0.0;
		for (int b = 0; b < 4; b++) {
			float grain = hash21(vec2(float(b), 11.0));
			float a = -0.07 + (float(b) - 1.5) * 0.20 + (grain - 0.5) * 0.06;
			vec2 axis = vec2(cos(a), sin(a));
			vec2 p = (lp - axis) * sun_radius_px - axis * 1.6;
			vec2 facet = vec2(dot(p, axis) * 0.63, dot(p, vec2(-axis.y, axis.x)));
			bead_cuts = max(bead_cuts, engraved_star(facet, mix(1.9, 3.2, grain), aa));
		}
		col = mix(col, highlight, beads * bead_cuts * transmittance);
	}
	if (diamond_light > 0.0 && r < 9.0) {
		float ray_r = length(from_bead);
		float direction = atan(dot(from_bead, vec2(-diamond_axis.y, diamond_axis.x)), dot(from_bead, diamond_axis));
		float track = (direction + 0.020 * ray_r * sin(direction * 2.0 + 0.7)) * 17.0;
		float index = floor(track + 0.5);
		float grain = hash21(vec2(index, 29.0));
		float fan = 1.0 - smoothstep(0.40, 1.95, abs(index) / 17.0);
		float reach = 0.9 + fan * mix(2.5, 7.0, grain);
		float taper = 1.0 - smoothstep(reach * 0.38, reach, ray_r);
		float side = (track - index - (grain - 0.5) * 0.62) / 17.0 * ray_r * sun_radius_px;
		float ray = cut(side, mix(0.65, 1.85, grain) * mix(0.4, 1.0, taper), aa);
		ray *= taper * smoothstep(0.0, 0.38, fan) * (1.0 - moon_disc);
		float core = engraved_star(from_bead * sun_radius_px, 7.0, aa);
		col = mix(col, sun_paper, diamond_light * max(ray, core));
	}

	COLOR = vec4(col, 1.0);
}
