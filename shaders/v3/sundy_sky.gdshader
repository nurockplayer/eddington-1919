shader_type canvas_item;
// Provenance: original procedural engraving for Eddington 1919 v3, adapted
// from shaders/v2/totality_sky_2d.gdshader (same cloud sampling so the gap
// forecast matches EclipseSim, same corona/bead/diamond cuts) but drawn in
// the v3 ink/paper duotone: cream/brown by day, blue-grey/indigo at totality,
// with the corona, beads and diamond ring as white line work.

uniform sampler2D cloud_tex : repeat_enable, filter_linear;
uniform sampler2D contact_cloud_tex : repeat_enable, filter_linear;
uniform float contact_cloud_mix = 0.0;
uniform vec2 sun_uv = vec2(0.0, 0.0);
uniform vec2 wind = vec2(0.0042, 0.0026);
uniform float cloud_time = 0.0;
uniform float middle_seam_time = -100.0;
uniform vec2 star_pos[12];
uniform vec2 venus_offset = vec2(-7.5, 2.2);   // solar radii from the Sun

uniform vec2 viewport_size = vec2(1600.0, 900.0);
uniform vec2 sun_screen = vec2(0.64, 0.17);
uniform float sun_radius_px = 46.0;

uniform float eclipse_t : hint_range(0.0, 1.0) = 0.0;  // partial-phase dimming
uniform float umbra_x = -10.0;   // shadow centre, viewport heights from screen centre
uniform vec2 umbra_radius = vec2(2.4, 1.5);
uniform float umbra_soft = 0.30;
uniform float daylight_return : hint_range(0.0, 1.0) = 0.0;
uniform float night : hint_range(0.0, 1.0) = 0.0;      // clear-sky visibility
uniform float contact : hint_range(0.0, 1.0) = 0.6;    // 1 = moon centred on the Sun
uniform float returning = 0.0;                          // 1 after third contact
uniform float beads : hint_range(0.0, 1.0) = 0.0;
uniform float diamond : hint_range(0.0, 1.0) = 0.0;
uniform float bead_growth : hint_range(0.0, 1.0) = 0.0;
uniform vec3 day_paper : source_color = vec3(0.925, 0.875, 0.775);
uniform vec3 day_ink : source_color = vec3(0.30, 0.205, 0.125);
uniform vec3 night_paper : source_color = vec3(0.385, 0.425, 0.49);
uniform vec3 night_ink : source_color = vec3(0.065, 0.075, 0.175);
uniform vec3 line_white : source_color = vec3(0.96, 0.97, 1.0);
uniform vec3 warm_ink : source_color = vec3(0.93, 0.60, 0.31);
uniform float horizon_glow : hint_range(0.0, 1.0) = 0.0;  // 360-degree band at totality
uniform float horizon_y_px = 500.0;                         // screen y of the sea horizon

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float sample_cloud_with_seam(vec2 uv, float t) {
	float dens = texture(cloud_tex, uv).r;
	if (contact_cloud_mix > 0.0) {
		dens = mix(dens, texture(contact_cloud_tex, uv).r, contact_cloud_mix);
	}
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

float cut(float dist, float width, float aa) {
	return 1.0 - smoothstep(max(0.0, width - aa), width + aa, abs(dist));
}

// `footprint` = screen-space derivative of `coord`, taken in fragment().
float ruled(float coord, float pitch, float width, float fp) {
	float footprint = max(fp, 0.0001);
	float dist = (fract(coord / pitch + 0.5) - 0.5) * pitch;
	float cov = clamp(0.5 + (dist + width) / footprint, 0.0, 1.0)
		- clamp(0.5 + (dist - width) / footprint, 0.0, 1.0);
	float mean_cov = clamp(2.0 * width / pitch, 0.0, 1.0);
	return mix(cov, mean_cov, smoothstep(0.35 * pitch, 0.9 * pitch, footprint));
}

float corona_cuts(float angle, float r, float count, float phase, float radius, float aa) {
	// Bound the turning angle so adjacent cuts cannot fold into hooks.
	float bend = 1.0 - exp(1.0 - r);
	float twist = (0.14 * sin(angle * 3.0 - 0.3) + 0.06 * sin(angle * 7.0 + phase)) * bend;
	float track = (angle + twist) * count / TAU + phase;
	float index = floor(track + 0.5);
	float seed = hash21(vec2(mod(index, count), count));
	float direction = (index - phase) * TAU / count;
	float fan = pow(abs(cos(direction - 0.12)), 5.0);
	float tuft = pow(0.5 + 0.5 * sin(direction * 5.0 + 1.2), 3.0);
	float reach = 1.22 + (0.44 + 2.75 * fan + 0.82 * tuft) * (0.35 + 0.65 * seed);
	float taper = 1.0 - smoothstep(mix(1.0, reach, 0.50), reach, r);
	float dist = (track - index) * TAU / count * r * radius;
	float width = mix(0.52, 1.12, seed) * mix(0.45, 1.0, taper);
	return cut(dist, width, aa) * taper * mix(0.55, 1.0, seed);
}

float engraved_star(vec2 offset, float size, float aa) {
	vec2 p = abs(vec2(offset.x + offset.y * 0.31, offset.y - offset.x * 0.31));
	return 1.0 - smoothstep(size - aa, size + aa, p.x + p.y * 0.72);
}

void fragment() {
	vec2 px = UV * viewport_size;
	vec2 delta_px = px - sun_screen * viewport_size;
	float fpx = max(fwidth(px.x), fwidth(px.y));
	float aa = 0.5 * fpx;
	vec2 lp = delta_px / sun_radius_px;
	float r = length(lp);
	float angle = atan(lp.y, lp.x);

	vec2 along = normalize(wind);
	vec2 across = vec2(-along.y, along.x);
	// At contact and totality the long corona rays share the solar cloud bank.
	// Sample a wider projection of that field while keeping the Sun on its forecast track.
	float cloud_scale = mix(0.00025, 0.018 / viewport_size.y, smoothstep(0.0, 0.1, max(night, diamond)));
	vec2 c_uv = sun_uv - wind * cloud_time + (along * delta_px.x + across * delta_px.y) * cloud_scale;
	float density = sample_cloud_with_seam(c_uv, cloud_time);
	float transmittance = 1.0 - density;

	// Moon shadow arriving from the west across the sky, plus partial dimming.
	vec2 sp = (px - 0.5 * viewport_size) / viewport_size.y;
	float ell = length(vec2(sp.x - umbra_x, sp.y + 0.1) / umbra_radius);
	float umbra = 1.0 - smoothstep(1.0 - umbra_soft, 1.0 + umbra_soft, ell);
	float dim = clamp(eclipse_t + 0.15 * (0.5 - sp.x / max(viewport_size.x / viewport_size.y, 0.1)) * eclipse_t, 0.0, 1.0);
	float progress = daylight_return;
	float stage = 6.0 * (progress + 0.8 * progress * (1.0 - progress) * (0.5 - UV.x));
	float daylight = (floor(stage) + smoothstep(0.0, 1.0, fract(stage))) / 6.0;
	float dark = mix(dim, 1.0, umbra) * (1.0 - daylight);
	vec3 paper = mix(day_paper, night_paper, dark);
	vec3 ink = mix(day_ink, night_ink, dark);

	// Sky and cloud share one ruling; density and darkness thicken the cuts.
	float cloud_mass = smoothstep(0.21, 0.48, density);
	float cloud_shadow = smoothstep(0.43, 0.93, density);
	float stroke = mix(mix(0.30, 0.95, dark), mix(0.55, 1.45, cloud_shadow), cloud_mass);
	float sky_rule = dot(px, vec2(-0.30, 0.954));
	float sky_hatch = ruled(sky_rule, 4.6, stroke, fpx);
	vec3 sky_paper = mix(paper, mix(paper * 1.05, paper * 0.9, cloud_shadow), cloud_mass);
	vec3 col = mix(min(sky_paper, vec3(1.0)), ink, sky_hatch * 0.72);
	float cross_rule = dot(px, vec2(0.82, 0.57));
	col = mix(col, ink, ruled(cross_rule, 5.2, 0.5, fpx) * smoothstep(0.55, 1.0, dark) * cloud_mass * 0.5);

	// Warm third ink low on the sky: ruled lines, denser towards the horizon.
	if (horizon_glow > 0.0) {
		float above = (horizon_y_px - px.y) / viewport_size.y;
		float band = smoothstep(-0.01, 0.01, above) * (1.0 - smoothstep(0.02, 0.16, above));
		float hz = ruled(px.y, 4.2, mix(0.35, 1.3, 1.0 - smoothstep(0.0, 0.16, above)), fpx);
		col = mix(col, warm_ink, hz * band * horizon_glow * 0.9);
	}

	vec3 sky_before_stars = col;
	// Sparse stipple stars and the Hyades at the simulation's offsets; Venus.
	vec2 cell = floor((px + vec2(23.0, 13.0)) / 41.0);
	float seed = hash21(cell);
	vec2 point = (cell + vec2(0.24 + 0.52 * hash21(cell + 11.0), 0.23 + 0.53 * hash21(cell + 23.0))) * 41.0;
	float stipple = engraved_star(px + vec2(23.0, 13.0) - point, 1.3, aa);
	col = mix(col, line_white, stipple * step(0.80, seed) * night * 0.7 * transmittance);
	if (night > 0.0 && r < 9.0) {
		for (int i = 0; i < 12; i++) {
			float weight = 1.0 - float(i) * 0.050;
			float star = engraved_star((lp - star_pos[i]) * sun_radius_px, 1.05 + 1.85 * weight, aa);
			col = mix(col, line_white, star * night * weight * transmittance);
		}
		float venus = engraved_star((lp - venus_offset) * sun_radius_px, 4.2, aa);
		col = mix(col, line_white, venus * night * sqrt(transmittance));
	}

	// Crescent before/after totality.
	float offset = 1.0 - contact;
	vec2 moon_centre = vec2(2.15, -0.15) * mix(offset, -offset, returning);
	float moon_r = length(lp - moon_centre) * sun_radius_px;
	float sun_edge = (r - 1.0) * sun_radius_px;
	float moon_edge = moon_r - sun_radius_px;
	float sun_disc = 1.0 - smoothstep(-aa, aa, sun_edge);
	float moon_disc = 1.0 - smoothstep(-aa, aa, moon_edge);
	float crescent = sun_disc * (1.0 - moon_disc) * (1.0 - night);
	float sun_rule = dot(delta_px, vec2(0.47, 0.88));
	vec3 sun_paper = mix(vec3(1.0, 0.985, 0.95), vec3(0.89, 0.83, 0.73), ruled(sun_rule, 4.4, 0.38, fpx));
	col = mix(col, sun_paper, crescent * pow(transmittance, 0.12));
	vec3 clouded_sky = col;

	float scale = viewport_size.y / 1080.0;
	float core_radius = mix(3.0, 6.0, bead_growth) * scale;
	vec2 diamond_axis = normalize(vec2(2.15, -0.15));
	vec2 bead_centre = moon_centre * sun_radius_px + diamond_axis * (sun_radius_px + core_radius - aa);
	vec2 p = delta_px - bead_centre;
	float bead_distance = length(p);
	float bead_visibility = 0.0;
	if (returning > 0.0 && diamond > 0.0 && r < 10.0) {
		bead_visibility = diamond * (1.0 - 0.22 * smoothstep(0.15, 0.58, density))
			* (1.0 - smoothstep(0.58, 0.88, density));
	}

	// Corona: two interleaved families of tapered white cuts and a rim.
	float corona_alpha = 0.0;
	if (night > 0.0 && r > 0.97 && r < 5.3) {
		float corona = max(corona_cuts(angle, r, 107.0, 0.0, sun_radius_px, aa),
			corona_cuts(angle, r, 69.0, 0.47, sun_radius_px, aa) * 0.73);
		corona *= smoothstep(-aa, aa, sun_edge);
		float rim = cut(sun_edge - 1.1, 1.15, aa);
		float washed = bead_visibility * (1.0 - smoothstep(150.0, 215.0, bead_distance / scale));
		corona_alpha = night * clamp(corona * 1.8 + rim * 1.1, 0.0, 1.0) * (1.0 - 0.62 * washed);
		col = mix(col, line_white, corona_alpha);
	}

	// Moon: indigo ruled disc with an engraved limb.
	float lunar_rule = cut(moon_edge + 2.7, 0.6, aa) * (0.65 + 0.35 * sin(angle * 11.0));
	float moon_visible = max(night, returning);
	vec3 moon_paper = mix(paper, night_ink, mix(0.45, 1.0, moon_visible));
	float moon_rule = dot(px, vec2(0.82, 0.57));
	moon_paper = mix(moon_paper, night_ink * 0.6, ruled(moon_rule, 4.6, 0.54, fpx) * mix(0.3, 0.6, moon_visible));
	moon_paper += vec3(0.10, 0.11, 0.16) * lunar_rule;
	col = mix(col, moon_paper, moon_disc * moon_visible);

	float outside_limb = smoothstep(0.0, aa, moon_edge);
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
		col = mix(col, line_white, beads * bead_cuts * mix(1.0, outside_limb * (1.0 - diamond), returning));
	}

	if (diamond > 0.0 && returning == 0.0 && r < 10.0) {
		vec2 from_bead = lp - diamond_axis;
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
		col = mix(col, line_white, diamond * max(ray, core));
	}

	vec3 visible_sky = mix(clouded_sky, col, transmittance);
	vec3 halo_sky = visible_sky;
	vec3 contact_sky = visible_sky;
	float core_light = 0.0;
	if (bead_visibility > 0.0) {
		// The photosphere shines through light cloud and scatters into a wider, softer wash.
		float scatter = smoothstep(0.15, 0.58, density);
		float glow_radius = mix(70.0, 105.0, bead_growth) * mix(1.0, 1.32, scatter) * scale;
		float glow = (1.0 - smoothstep(core_radius, glow_radius, bead_distance)) * mix(0.82, 0.66, scatter);
		float bead_light = bead_visibility * outside_limb;
		vec3 bead_paper = vec3(1.0, 0.965, 0.89);
		halo_sky = mix(visible_sky, bead_paper, glow * bead_light);

		float rays = 0.0;
		for (int i = -3; i <= 3; i++) {
			float a = float(i) * 0.43 - 0.07;
			vec2 axis = vec2(cos(a), sin(a));
			float along_ray = dot(p, axis);
			float grain = hash21(vec2(float(i), 29.0));
			float reach = mix(52.0, 79.0, bead_growth) * mix(0.78, 1.0, grain) * scale;
			float taper = 1.0 - smoothstep(reach * 0.40, reach, along_ray);
			float side = dot(p, vec2(-axis.y, axis.x));
			float ray = cut(side, mix(0.60, 1.65, taper) * scale, aa);
			rays = max(rays, ray * taper * smoothstep(0.0, aa, along_ray));
		}
		contact_sky = mix(halo_sky, bead_paper, rays * bead_light * mix(0.98, 0.88, scatter));
		core_light = exp2(-dot(p, p) / (core_radius * core_radius)) * bead_light;
		contact_sky = mix(contact_sky, vec3(1.0), core_light);
	}
	COLOR = vec4(contact_sky, 1.0);
}
