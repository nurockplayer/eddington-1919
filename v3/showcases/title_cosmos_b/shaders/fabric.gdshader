shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float clock;
uniform float well_depth = 7.65;
uniform float well_scale = 2.8;
varying float depth;

void vertex() {
	float r = length(VERTEX.xz);
	float wave = 0.065 * sin(3.6 * r - 1.8 * clock) * smoothstep(0.0, 0.9, r);
	VERTEX.y = -0.45 - well_depth / (1.0 + pow(r / well_scale, 1.8)) + wave;
	depth = 1.0 / (1.0 + pow(r / well_scale, 1.8));
}

float thread(float coordinate, float width) {
	float distance_to_thread = abs(fract(coordinate - 0.5) - 0.5);
	float aa = max(fwidth(coordinate) * 0.68, 0.006);
	return (1.0 - smoothstep(width - aa, width + aa, distance_to_thread))
		* (1.0 - smoothstep(0.34, 0.86, aa));
}

void fragment() {
	float radius = UV.x;
	float radial = radius * 27.0;
	float sector = UV.y * 104.0;
	float parallels = thread(radial, 0.045);
	float warp = thread(sector + radius * 3.5, 0.033);
	float weft = thread(sector - radius * 13.0, 0.018);
	float weave = 0.5 + 0.5 * cos(PI * floor(radial) + PI * floor(sector));
	float wave = pow(0.5 + 0.5 * cos(radius * 36.0 - clock * 1.8), 8.0);
	float rim = exp(-90.0 * abs(radius - 0.977));
	float mouth = exp(-34.0 * abs(radius - 0.115));
	float radial_fade = smoothstep(0.027, 0.12, radius);
	vec3 brass = vec3(0.82, 0.35, 0.105);
	vec3 indigo = vec3(0.20, 0.29, 0.75);
	vec3 tint = mix(mix(indigo, brass, 0.7), indigo, depth * 0.77);
	vec3 lit = 0.22 * tint + brass * (1.25 * parallels + 0.62 * warp) * (0.8 + 0.35 * weave);
	lit += indigo * weft * 0.92 + vec3(1.2, 0.49, 0.14) * rim * 0.88;
	lit += (brass * wave * 1.35 + indigo * mouth) * max(parallels, warp);
	ALBEDO = lit;
	ALPHA = clamp(0.06 + radial_fade * (0.77 * parallels + 0.64 * warp + 0.36 * weft + 0.67 * rim), 0.0, 0.9);
}
