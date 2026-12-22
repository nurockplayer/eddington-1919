shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;

uniform sampler2D star_field : filter_linear, repeat_disable;
uniform vec2 eclipse_center = vec2(0.68, 0.5);
uniform float limb_radius = 0.12;
uniform float eclipse_gain = 1.0;
uniform float clock_seconds = 0.0;
uniform float dive_flash = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x),
		mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

float turbulence(vec2 p) {
	float value = 0.0;
	float weight = 0.52;
	for (int octave = 0; octave < 4; octave++) {
		value += noise2(p) * weight;
		p = mat2(vec2(1.59, 1.17), vec2(-1.17, 1.59)) * p + 7.3;
		weight *= 0.51;
	}
	return value;
}

vec3 deep_sky(vec2 p) {
	float warp = turbulence(p * 4.2 + vec2(2.5, 5.4));
	float fold = p.y - 0.30 * p.x + (warp - 0.5) * 0.30 + 0.16;
	float cloud = turbulence(p * 8.0 + vec2(warp * 2.7, 0.0));
	float rift = turbulence(p * 17.0 - vec2(7.0, 5.0));
	float band = exp(-abs(fold) * 5.1) * smoothstep(0.27, 0.83, cloud)
		* mix(0.28, 1.0, smoothstep(0.25, 0.67, rift));
	float amber = smoothstep(0.00, 0.67, p.x + warp * 0.12);
	float vignette = 1.0 - 0.68 * smoothstep(0.38, 1.26, length(p));
	vec3 nebula = mix(vec3(0.021, 0.051, 0.086), vec3(0.085, 0.036, 0.014), amber);
	return (vec3(0.0036, 0.0060, 0.0120) + nebula * band * 1.8) * vignette;
}

vec3 corona(vec2 unit_ray, float altitude) {
	float phi = atan(unit_ray.y, unit_ray.x);
	float flow = clock_seconds * 0.09;
	float radial = max(altitude, 0.0);
	float magnetic = turbulence(unit_ray * 3.8 + vec2(flow, 1.7));
	float streamer = pow(0.5 + 0.5 * sin(phi * 7.0 + magnetic * 4.0), 3.0);
	float extent = 0.13 + 0.39 * streamer + 0.23 * magnetic;
	vec3 light = vec3(0.0);
	// Integrate six emitting layers through a shearing magnetic field.
	for (int layer = 0; layer < 6; layer++) {
		float z = (float(layer) + 0.5) / 6.0 - 0.5;
		float bend = radial * (0.22 + z * 0.17) * sin(phi * 3.0 + z * 2.3);
		vec2 ray = vec2(cos(phi + bend), sin(phi + bend));
		float strands = turbulence(ray * (15.0 + 11.0 * z) + vec2(z * 9.0, flow - radial * 2.3));
		float filament = pow(strands * 1.29, 3.9);
		float density = exp(-radial / extent) * exp(-z * z * 6.0) * filament;
		vec3 plasma = mix(vec3(1.0, 0.35, 0.095), vec3(1.0, 0.88, 0.72),
			exp(-radial * 3.9) * (0.6 + magnetic * 0.4));
		light += plasma * density * (0.36 + streamer * 0.34);
	}
	float limb = exp(-radial * 45.0) * (0.85 + 0.47 * magnetic);
	float foot = exp(-pow(9.0 * (1.0 - dot(unit_ray, vec2(-0.82, 0.57))), 2.0));
	foot += 0.75 * exp(-pow(14.0 * (1.0 - dot(unit_ray, vec2(0.90, -0.43))), 2.0));
	float loop_height = (0.052 + 0.021 * sin(phi * 29.0 + flow * 3.0)) * foot;
	float loops = exp(-pow((radial - loop_height) * 98.0, 2.0)) * foot * 0.36;
	return light + vec3(1.9, 1.48, 1.03) * limb + vec3(1.4, 0.37, 0.11) * loops;
}

void vertex() {
	// A reverse-Z background quad leaves the foreground instrument in the depth buffer.
	POSITION = vec4(VERTEX.xy, 0.000001, 1.0);
}

void fragment() {
	vec2 aspect = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 theta = (SCREEN_UV - eclipse_center) * aspect;
	float distance_to_center = length(theta);
	float r = distance_to_center / limb_radius;
	// Thin point-mass lens: beta = theta - theta_E² * theta / |theta|².
	float einstein = limb_radius * 1.13;
	vec2 source_uv = SCREEN_UV - theta / aspect * (einstein * einstein / max(dot(theta, theta), 0.000001));
	vec2 sky_point = (source_uv - vec2(0.5)) * aspect;
	vec3 starlight = texture(star_field, source_uv).rgb;
	float in_frame = step(0.0, source_uv.x) * step(source_uv.x, 1.0)
		* step(0.0, source_uv.y) * step(source_uv.y, 1.0);
	vec3 sky = deep_sky(sky_point) + starlight * in_frame;
	float edge = max(fwidth(r), 0.001);
	float outside = smoothstep(1.0 - edge, 1.0 + edge, r);
	vec3 eclipse = mix(vec3(0.0006, 0.0008, 0.0015), sky, outside);
	if (r > 1.0 - edge && r < 4.1) {
		vec2 ray = theta / max(distance_to_center, 0.00001);
		vec3 plasma = corona(ray, r - 1.0);
		plasma *= 1.0 - smoothstep(2.35, 4.1, r);
		eclipse += outside * plasma;
	}
	float veiling_glare = exp(-distance_to_center * distance_to_center * 15.0);
	vec3 color = mix(deep_sky((SCREEN_UV - 0.5) * aspect)
		+ texture(star_field, SCREEN_UV).rgb, eclipse, eclipse_gain);
	ALBEDO = color + dive_flash * mix(vec3(0.82, 0.63, 0.42), vec3(2.2, 1.9, 1.45), veiling_glare);
}
