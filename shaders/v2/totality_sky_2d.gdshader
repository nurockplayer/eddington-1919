shader_type canvas_item;
// Real-time 2D totality sky & drifting cloud forecast viewport.
// Samples the EXACT EclipseSim cloud_img texture & wind formula so what the
// player sees drifting across the Sun is 1:1 what the photographic plate records!

uniform sampler2D cloud_tex : repeat_enable, filter_linear;
uniform vec2 sun_uv = vec2(0.0, 0.0);
uniform vec2 wind = vec2(0.0042, 0.0026);
uniform float cloud_time = 0.0;
uniform float middle_seam_time = -100.0;
uniform float darkness : hint_range(0.0, 1.0) = 1.0; // 0 pre-totality overcast, 1 full totality
uniform float contact : hint_range(0.0, 1.0) = 1.0;  // 1 moon centered on sun
uniform float diamond : hint_range(0.0, 1.0) = 0.0;  // 3rd-contact diamond ring flare
uniform float beads : hint_range(0.0, 1.0) = 0.0;    // Baily's beads
uniform float exposing_glow : hint_range(0.0, 1.0) = 0.0;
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

void fragment() {
	vec2 px = UV * viewport_size;
	vec2 sun_px = sun_screen * viewport_size;
	vec2 delta_px = px - sun_px;
	float aspect = viewport_size.x / max(viewport_size.y, 1.0);

	// Map screen delta into cloud_tex UV space aligned with the wind vector so
	// approaching cloud gaps drift cleanly from LEFT to RIGHT toward the Sun!
	vec2 along = normalize(wind);
	vec2 across = vec2(-along.y, along.x);
	// Scale: ~0.00028 UV per pixel gives ~14-18 game-seconds of visible upstream sky!
	float uv_per_px = 0.00025;
	// Left of Sun (delta_px.x < 0) samples UPSTREAM along -wind so clouds move L -> R.
	vec2 world_offset = along * (delta_px.x * uv_per_px) + across * (delta_px.y * uv_per_px);
	vec2 c_uv = (sun_uv - wind * cloud_time) + world_offset;

	// Multi-tap soft cloud density for painterly engraved cloud volume.
	float k = 0.0045;
	float dens = (
		sample_cloud_with_seam(c_uv, cloud_time) * 2.0
		+ sample_cloud_with_seam(c_uv + vec2(k, 0.0), cloud_time)
		+ sample_cloud_with_seam(c_uv - vec2(k, 0.0), cloud_time)
		+ sample_cloud_with_seam(c_uv + vec2(0.0, k), cloud_time)
		+ sample_cloud_with_seam(c_uv - vec2(0.0, k), cloud_time)
	) / 6.0;

	// Secondary edge contour for readable cloud bank silhouettes.
	float dens_up = sample_cloud_with_seam(c_uv + vec2(0.0, -0.008), cloud_time);
	float cloud_rim = clamp((dens - dens_up) * 2.4, -0.4, 0.5);

	// Base sky gradient: humid overcast daylight -> deep velvet Prussian totality -> warm horizon.
	float alt = 1.0 - UV.y;
	vec3 day_sky = mix(vec3(0.68, 0.66, 0.60), vec3(0.46, 0.50, 0.56), clamp(alt, 0.0, 1.0));
	vec3 tot_sky = mix(vec3(0.085, 0.115, 0.215), vec3(0.022, 0.032, 0.072), clamp(alt * 1.15, 0.0, 1.0));
	// 360-degree amber horizon glow at totality.
	vec3 horizon_glow = vec3(0.68, 0.36, 0.16) * exp(-max(alt, 0.0) * 6.8) * darkness;
	vec3 sky_col = mix(day_sky, tot_sky, darkness) + horizon_glow;

	// Transmittance through clouds (matches EclipseSim clarity).
	float clarity = 1.0 - smoothstep(0.18, 0.86, dens);

	// Subtle background starfield visible through cloud breaks during totality.
	if (darkness > 0.3) {
		vec2 sgrid = floor(px * 0.12);
		float sh = hash21(sgrid);
		if (sh > 0.992) {
			vec2 cell_uv = fract(px * 0.12) - 0.5;
			float pt = exp(-dot(cell_uv, cell_uv) * 32.0);
			float twinkle = 0.72 + 0.28 * sin(TIME * 2.3 + sh * 90.0);
			sky_col += vec3(0.95, 0.94, 0.88) * pt * twinkle * darkness * clarity * 0.85;
		}
	}

	// Solar & lunar discs in solar-radius coordinates.
	vec2 lp = delta_px / sun_radius_px;
	float r = length(lp);
	float a = atan(lp.y, lp.x);

	vec3 solar = vec3(0.0);
	vec2 moon_c = vec2((1.0 - contact) * 2.15, -0.15 * (1.0 - contact));
	float in_sun = 1.0 - smoothstep(0.95, 1.02, r);
	float in_moon = 1.0 - smoothstep(0.97, 1.03, length(lp - moon_c));
	float photosphere = in_sun * (1.0 - in_moon);

	// Pre-totality / post-totality crescent glare.
	solar += photosphere * vec3(2.8, 2.55, 2.15) * (1.0 - darkness * 0.95);
	solar += (1.0 - darkness) * vec3(0.95, 0.88, 0.72) * 0.55 * exp(-max(r - 1.0, 0.0) * 0.55);

	// Pearly silk coronal streamers during totality.
	float streamer_a = 0.55 + 0.45 * sin(a * 3.0 + 0.9) * cos(a * 2.0 - 0.4);
	float streamer_b = 0.5 + 0.5 * sin(a * 7.0 - 1.1 + TIME * 0.08);
	float equatorial = 0.55 + 0.75 * pow(abs(cos(a - 0.18)), 2.2);
	float corona_inner = exp(-max(r - 1.0, 0.0) * 2.4) * (0.95 + 0.35 * streamer_b);
	float corona_outer = pow(1.0 / max(r, 1.0), 2.55) * (0.45 + 0.75 * streamer_a * equatorial);
	float corona = (r > 0.94) ? (corona_inner * 0.85 + corona_outer * 0.92) : 0.0;

	// Through thin cloud corona is crisp & pearly; through thick cloud it softens into a wide halo.
	float thick_halo = exp(-r * 0.34) * (1.0 - clarity) * 0.34 * darkness;
	solar += darkness * clarity * corona * vec3(0.98, 0.95, 0.89);
	solar += thick_halo * vec3(0.55, 0.58, 0.68);

	// Delicate crimson solar prominences at the lunar limb when sky is clear.
	float prom = smoothstep(1.12, 1.0, r) * smoothstep(0.96, 1.01, r) * pow(max(sin(a * 5.0 + 1.8), 0.0), 9.0);
	solar += darkness * clarity * prom * vec3(1.4, 0.32, 0.36);

	// Hyades field stars (exact EclipseSim.star_offsets positions!).
	for (int i = 0; i < 12; i++) {
		vec2 sp = star_pos[i];
		float sd = length(lp - sp);
		float mag = 1.15 - float(i) * 0.065;
		float star_core = exp(-sd * sd * 380.0);
		float star_halo = exp(-sd * sd * 45.0) * 0.25;
		solar += darkness * clarity * mag * (star_core + star_halo) * vec3(0.98, 0.96, 0.88);
	}

	// Keep lunar silhouette velvet-black over inner corona.
	vec3 col = sky_col + solar;
	col = mix(col, vec3(0.015, 0.018, 0.032), in_moon * darkness * (0.65 + 0.35 * clarity));

	// Cloud body composition: rich layered indigo-slate banks with warm lunar/coronal silver lining!
	vec3 cloud_day = mix(vec3(0.76, 0.73, 0.67), vec3(0.42, 0.43, 0.45), smoothstep(0.25, 0.92, dens));
	vec3 cloud_tot = mix(vec3(0.11, 0.145, 0.24), vec3(0.035, 0.045, 0.085), smoothstep(0.22, 0.92, dens));
	// Silver-cream edge glow on clouds near the eclipsed Sun so approaching gaps pop visually!
	float sun_proximity = exp(-r * 0.19);
	cloud_tot += vec3(0.32, 0.34, 0.42) * sun_proximity * (0.45 + 0.55 * (1.0 - dens)) * darkness;
	cloud_tot += vec3(0.12, 0.13, 0.17) * max(cloud_rim, 0.0) * darkness;

	vec3 cloud_col = mix(cloud_day, cloud_tot, darkness);
	float cloud_alpha = smoothstep(0.16, 0.88, dens) * mix(0.86, 0.82, darkness);
	// Preserve a soft diffuse glow of the Sun even behind thick clouds.
	col = mix(col, cloud_col + thick_halo * 0.45, cloud_alpha);

	// 3rd Contact: Baily's Beads & blinding Diamond Ring!
	if (beads + diamond > 0.001) {
		vec2 edge = vec2(-0.98, -0.18);
		float ea = atan(edge.y, edge.x);
		for (int b = 0; b < 4; b++) {
			float ba = ea + (float(b) - 1.5) * 0.18;
			vec2 bp = vec2(cos(ba), sin(ba));
			float fl = 0.65 + 0.35 * sin(TIME * (11.0 + float(b) * 3.1));
			col += beads * fl * vec3(2.5, 2.35, 1.95) * exp(-dot(lp - bp, lp - bp) * 140.0);
		}
		float dd = length(lp - edge);
		float spikes = pow(abs(cos(atan(lp.y - edge.y, lp.x - edge.x) * 2.0)), 14.0) * exp(-dd * 1.15);
		col += diamond * vec3(2.8, 2.6, 2.15) * (exp(-dd * dd * 38.0) + exp(-dd * 1.35) * 0.65 + spikes * 1.1);
	}

	// Subtle brass-warm aperture framing vignette when shutter is open.
	float edge_vig = smoothstep(0.65, 1.15, length((UV - 0.5) * vec2(1.1, 1.35)));
	col = mix(col, col * 0.55, edge_vig * 0.65);
	col += vec3(0.16, 0.11, 0.04) * exposing_glow * edge_vig * 0.55;

	// Very subtle fine archival print grain (no stripes!).
	float grain = (hash21(floor(px * 0.5)) - 0.5) * 0.018;
	col = clamp(col + grain, 0.0, 1.0);

	COLOR = vec4(col, 1.0);
}
