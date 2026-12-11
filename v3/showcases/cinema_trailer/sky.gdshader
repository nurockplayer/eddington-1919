shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;

uniform int stage;
uniform float seconds;
uniform float lightning;
uniform float diamond;

varying vec3 world_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1)), f.x), f.y);
}

float cloud(vec2 p) {
	return noise2(p) * .56 + noise2(p * 2.03 + 17.3) * .29 + noise2(p * 4.15 + 7.2) * .15;
}

float star_field(vec2 uv) {
	vec2 grid = uv * 65.0;
	vec2 cell = floor(grid);
	float seed = hash(cell);
	vec2 offset = vec2(hash(cell + 61.5), hash(cell - 22.9)) * .64 + .18;
	float d = length(fract(grid) - offset);
	return exp(-d * d * 195.0) * pow(seed, 15.0) * .42;
}

float star(vec2 uv, vec2 center, float intensity) {
	float d = length(uv - center);
	return intensity * (exp(-d * d * 258000.0) + .12 * exp(-d * 86.0));
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ray = normalize(world_position - CAMERA_POSITION_WORLD);
	vec2 angles = vec2(atan(ray.x, -ray.z), asin(ray.y));
	vec3 col = mix(vec3(.009, .016, .026), vec3(.0015, .003, .011), smoothstep(-.12, .55, ray.y));
	if (stage == 1) {
		vec2 wind = vec2(seconds * .18, -seconds * .09);
		float clouds = cloud(vec2(angles.x * 6.4, angles.y * 14.0) + wind);
		float density = smoothstep(.25, .79, clouds);
		col = mix(vec3(.040, .095, .119), vec3(.004, .009, .018), density);
		col += vec3(.028, .086, .12) * exp(-abs(ray.y) * 15.0);
		float layers = cloud(angles * vec2(12, 22) + wind * 1.7);
		col += layers * vec3(.13, .28, .42) * lightning;

		float y = angles.y;
		float x = angles.x;
		float main_x = .13 + sin(y * 51.0) * .018 + sin(y * 107.0) * .010 - y * .48;
		float branch_x = main_x + (y - .018) * .81;
		float bolt = exp(-abs(x - main_x) * 690.0) * smoothstep(-.10, -.08, y);
		float branch = exp(-abs(x - branch_x) * 990.0) * smoothstep(-.065, -.044, y) * (1.0 - smoothstep(.014, .019, y));
		col += (bolt + branch * .48) * vec3(.72, 1.45, 2.8) * lightning;

		vec2 rain_grid = vec2(x + y * .25, y + seconds * 2.45) * vec2(172.0, 9.0);
		float rain_seed = hash(floor(rain_grid));
		float drop = smoothstep(.95, .997, rain_seed) * (1.0 - smoothstep(.026, .126, abs(fract(rain_grid.x) - .5)));
		col += drop * sin(fract(rain_grid.y) * 3.14159) * vec3(.026, .05, .078) * (.65 + lightning);
	} else if (stage == 2) {
		vec2 p = angles - vec2(.207, .165);
		float r = length(p);
		float a = atan(p.y, p.x);
		vec2 around = vec2(cos(a), sin(a));
		float moon = .082;
		float rim = smoothstep(moon - .0008, moon + .0013, r);
		float distance_from_limb = max(0.0, r - moon);
		float field = cloud(around * vec2(5.0, 7.0) + vec2(.1, .9));
		float fringe = cloud(around * (38.0 + r * 36.0) + around.yx * sin(r * 37.0));
		float plumes = pow(.4 + .75 * abs(cos(a * 1.16 - .7)), 2.0);
		float silk = exp(-distance_from_limb * (16.0 - 9.0 * field) / plumes) *
			(.15 + pow(field, 2.0) * 1.2) * (.52 + .94 * fringe);
		float photosphere = exp(-distance_from_limb * 137.0) * .92;
		float horizon = exp(-abs(ray.y + .039) * 14.0);
		col += vec3(.243, .102, .033) * horizon * (.74 + .26 * cloud(angles * vec2(11, 36)));
		col += vec3(.66, .80, 1.04) * star_field(angles);
		// A sparse V-shaped Hyades field with a warmer foreground Aldebaran.
		vec2 cluster = vec2(-.191, .201);
		col += vec3(.72, .82, 1.0) * (
			star(angles, cluster + vec2(-.057, .044), .69) +
			star(angles, cluster + vec2(-.027, .021), .42) +
			star(angles, cluster, .57) +
			star(angles, cluster + vec2(-.008, .039), .88) +
			star(angles, cluster + vec2(.027, .066), .42) +
			star(angles, cluster + vec2(.059, .095), .61));
		col += vec3(1.0, .58, .27) * star(angles, cluster + vec2(.091, .121), 1.28);
		col += silk * mix(vec3(.45, .66, .95), vec3(1.0, .88, .69), .25 + .5 * field);
		col += photosphere * vec3(1.52, 1.39, 1.27);
		vec2 flare = p - vec2(.061, .058);
		float spec = exp(-dot(flare, flare) * 5800.0) * 4.8 + exp(-length(flare) * 24.0) * .78;
		float streak = exp(-abs(flare.y + flare.x * .08) * 820.0 - abs(flare.x) * 9.6) * .82;
		col = mix(vec3(.0012, .0014, .0021), col, rim);
		col += (spec + streak) * diamond * vec3(1.0, .82, .57);
	} else if (stage == 5) {
		col += vec3(.34, .52, 1.0) * star_field(angles);
		col += cloud(angles * vec2(7, 22)) * vec3(.012, .023, .045) * exp(-abs(ray.y) * 5.0);
	} else {
		col += vec3(.028, .060, .105) * exp(-abs(ray.y) * 6.0);
	}
	ALBEDO = col;
}
