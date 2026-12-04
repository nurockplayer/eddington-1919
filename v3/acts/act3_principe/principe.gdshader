shader_type sky;

uniform vec3 sky_zenith;
uniform vec3 sky_horizon;
uniform float daylight;
uniform float clock_s;
uniform float cloud_state;
uniform bool totality;
uniform float ray_intensity;
uniform float diamond;
uniform vec3 sun_direction;
uniform vec3 celestial_east;
uniform vec3 celestial_north;
uniform float sun_radius;
uniform float moon_radius;
uniform vec2 moon_offset;
uniform vec4 coronal_axes;
uniform float prominence_pa;
uniform vec4 stars[13];

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(cell), hash2(cell + vec2(1.0, 0.0)), f.x),
		mix(hash2(cell + vec2(0.0, 1.0)), hash2(cell + vec2(1.0)), f.x), f.y);
}

float cloud_noise(vec2 p) {
	float body = noise2(p);
	float folds = noise2(mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 8.1);
	return 0.58 * body + 0.27 * folds + 0.10 * noise2(p * 4.3) + 0.05 * noise2(p * 9.7);
}

float angle_from(float pa, float axis) {
	return atan(sin(pa - axis), cos(pa - axis));
}

float wing(float pa, float axis, float width) {
	float a = angle_from(pa, axis) / width;
	return exp(-a * a);
}

vec3 corona(vec2 point, float r) {
	float a = atan(point.x, point.y);
	float height = max(0.0, r - 1.0);
	float east = wing(a, coronal_axes.x + 0.12 * height, 0.31) * exp(-height * 0.83);
	float west = wing(a, coronal_axes.y - 0.10 * height, 0.45) * exp(-height * 0.67);
	float striation = 0.65 + 0.20 * cos(a * 29.0 + height * 2.0) + 0.15 * cos(a * 57.0);
	float north = wing(a, coronal_axes.z, 0.48) * exp(-height * 3.9)
		* pow(0.5 + 0.5 * cos(a * 54.0 - height), 3.0);
	float south = wing(a, coronal_axes.w, 0.31) * exp(-height * 1.9);
	float outer = (0.54 * east + 0.62 * west) * striation + north * 0.30 + south * 0.23;
	float inner = 2.8 * exp(-height * 18.0) + 0.17 * exp(-height * 3.0);
	float rim = 1.0 - smoothstep(3.8, 5.4, r);
	float u = angle_from(a, prominence_pa) / 0.31;
	float arch = max(0.0, 1.0 - u * u);
	float crest = 1.02 + 0.23 * arch;
	float thread = exp(-abs(r - crest) * 55.0) + 0.5 * exp(-abs(r - crest + 0.065 * arch) * 45.0);
	vec3 prominence = vec3(0.94, 0.13, 0.25) * thread * smoothstep(0.0, 0.4, arch);
	return vec3(0.82, 0.90, 1.0) * (inner + outer) * rim + prominence;
}

float shaft(float across, float down, float divergence, float start, float size) {
	float center = start + down * divergence;
	float spread = size + 0.025 * down;
	float x = (across - center) / spread;
	return exp(-x * x);
}

vec3 solar_shafts(vec3 dir, float transmission) {
	vec3 vertical = normalize(vec3(0.0, 1.0, 0.0) - sun_direction * sun_direction.y);
	vec3 horizontal = cross(sun_direction, vertical);
	float down = -dot(dir, vertical);
	float across = dot(dir, horizontal);
	float fan = 0.68 * shaft(across, down, -0.31, -0.004, 0.006)
		+ shaft(across, down, 0.055, 0.003, 0.008)
		+ 0.57 * shaft(across, down, 0.38, 0.008, 0.006);
	float extent = smoothstep(0.0, 0.023, down) * smoothstep(0.0, 0.07, dir.y);
	return vec3(0.59, 0.73, 0.91) * ray_intensity * transmission * fan * extent;
}

void sky() {
	vec3 dir = EYEDIR;
	float altitude = max(dir.y, 0.0);
	float horizon = exp(-altitude * 24.0);
	vec3 sky_light = mix(sky_zenith, sky_horizon, horizon);
	COLOR = sky_light;

	if (!AT_CUBEMAP_PASS) {
		float towards_sun = dot(dir, sun_direction);
		float angular_distance = distance(dir, sun_direction);
		vec2 plane = dir.xz / max(altitude + 0.17, 0.17);
		vec2 p = plane * 3.6 + vec2(0.00029, -0.00057) * clock_s;
		float grain = cloud_noise(p);
		float ridge = cloud_noise(p + vec2(0.12, 0.18));
		float sun_break = smoothstep(-150.0, -118.0, clock_s);
		float rift_edge = angular_distance + (grain - 0.52) * 0.48;
		float rift = (1.0 - smoothstep(0.12 - 0.025 * cloud_state, 0.26 - 0.038 * cloud_state,
			rift_edge)) * sun_break;
		float threshold = 0.46 - 0.068 * cloud_state;
		float opacity = smoothstep(threshold - 0.12, threshold + 0.17, grain);
		opacity *= mix(0.63, 1.0, smoothstep(0.0, 0.13, altitude));
		float veil = (0.03 + 0.12 * grain) * cloud_state
			+ 0.66 * smoothstep(1.0, 2.0, cloud_state);
		opacity = mix(opacity, veil, rift);

		float cloud_relief = clamp(0.40 + 2.8 * (ridge - grain) + 0.43 * grain, 0.0, 1.0);
		vec3 storm = vec3(0.10, 0.14, 0.18) + vec3(0.31, 0.35, 0.39) * cloud_relief;
		vec3 night_cloud = vec3(0.0019, 0.0031, 0.0049) * (0.63 + 0.66 * cloud_relief);
		night_cloud += vec3(0.052, 0.014, 0.0025) * horizon * (0.5 + 0.5 * cloud_relief);
		float silver = rift * (1.0 - rift) * cloud_relief * smoothstep(0.25, 0.71, grain);
		night_cloud += vec3(0.012, 0.019, 0.031) * silver;
		vec3 clouds = mix(night_cloud, storm * daylight, float(!totality));

		if (totality && towards_sun > 0.973) {
			float pixel = max(length(dFdx(dir)), length(dFdy(dir)));
			for (int i = 0; i < 13; i++) {
				float d = length(stars[i].xyz - dir) / pixel;
				sky_light += vec3(0.75, 0.84, 1.0) * exp(-2.3 * d * d) * stars[i].w;
			}
		}
		if (towards_sun > 0.998) {
			vec2 point = vec2(dot(dir, celestial_east), dot(dir, celestial_north)) / sun_radius;
			float r = length(point);
			float moon_r = length(point - moon_offset);
			float aa = max(0.025, fwidth(r) * 0.65);
			float moon = 1.0 - smoothstep(moon_radius - aa, moon_radius + aa, moon_r);
			if (totality || diamond > 0.0) {
				sky_light += corona(point, r);
			}
			if (totality) {
				sky_light = mix(sky_light, vec3(0.0006, 0.0010, 0.0021), moon);
			} else {
				float sun_edge = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
				float fringe = min(sun_edge, smoothstep(moon_radius - aa, moon_radius + aa, moon_r));
				// Subtract the coincident edge coverage so a hairline crescent stays a crescent.
				float cut = max(0.0, min(fringe, (moon_r - r + 1.0 - moon_radius) / (2.0 * aa)));
				sky_light += vec3(0.96, 0.91, 0.80) * cut;
				sky_light = mix(sky_light, vec3(0.0010, 0.0014, 0.0022), moon);
				if (diamond > 0.0) {
					float bead = length(point + normalize(moon_offset));
					sky_light += vec3(1.0, 0.93, 0.79) * 8.2 * diamond
						* exp(-bead * bead / max(0.009, aa * aa * 1.8));
				}
			}
		}
		COLOR = mix(sky_light, clouds, opacity);
		if (ray_intensity > 0.0 && towards_sun > 0.66) {
			COLOR += solar_shafts(dir, 1.0 - veil);
		}
	}
}
