shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, fog_disabled;

uniform float seconds;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(91.3, 217.7))) * 43758.5453);
}

float point_sources(vec2 at) {
	vec2 cell = floor(at);
	vec2 local = fract(at) - vec2(hash(cell + 2.4), hash(cell + 9.7)) * .84 - .08;
	return exp(-dot(local, local) * 96.0) * pow(hash(cell), 9.0);
}

void fragment() {
	vec2 p = (UV - .5) * 2.0;
	float r = length(p);
	float phi = atan(p.y, p.x);
	float critical = .286;
	float edge = max(r - critical, 0.0);
	vec2 lensed = p * (1.0 - (critical * critical) / max(r * r, .0001));
	float stars = point_sources(lensed * 105.0 + vec2(17.3, 53.7));

	float beam = .54 + .46 * pow(.5 + .5 * cos(phi - 1.20 + seconds * .42), 2.3);
	float strand = .66 + .22 * sin(phi * 22.0 - seconds * 3.1) + .12 * cos(phi * 47.0 + seconds);
	float photon_ring = exp(-abs(r - critical - .011) * 133.0) * 2.15;
	float displaced = .032 + .049 * pow(sin(phi - .43), 2.0);
	float arcs = exp(-abs(edge - displaced) * 94.0) * (.40 + .42 * cos(phi * 2.0 + .44));
	float halo = exp(-edge * 22.0) * .33;
	float disc = smoothstep(critical - .002, critical + .002, r);
	float intensity = (photon_ring + arcs * strand + halo) * beam;
	vec3 hot = mix(vec3(1.8, .52, .11), vec3(.73, 1.34, 2.38), smoothstep(-.75, .82, sin(phi + .1)));
	float strike = 1.0 + 1.8 * exp(-seconds * 2.4);
	ALBEDO = mix(vec3(.001, .0015, .003), hot * intensity * strike + stars * vec3(.77, .89, 1.3), disc);
	ALPHA = mix(1.0, clamp(intensity * 2.2 + stars, 0.0, 1.0), disc) * (1.0 - smoothstep(.79, .99, r));
}
