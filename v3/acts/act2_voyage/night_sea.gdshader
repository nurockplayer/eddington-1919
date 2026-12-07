shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;

uniform float wave_time = 0.0;
uniform vec3 moon_direction;
uniform vec3 moon_sunward;
uniform float moon_radius;
uniform float moon_lit_fraction;
uniform vec4 stars[38]; // World direction and Johnson V magnitude.
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float wave_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 corners = fract(sin(dot(cell, vec2(127.1, 311.7)) + vec4(0.0, 127.1, 311.7, 438.8)) * 43758.5453);
	return mix(mix(corners.x, corners.y, f.x), mix(corners.z, corners.w, f.x), f.y);
}

vec2 swell(vec2 p, vec2 direction, float rate, float speed, float slope) {
	vec2 across = vec2(direction.y, -direction.x);
	float phase = dot(p, direction) * rate - wave_time * speed;
	phase += 1.45 * sin(dot(p, across) * 0.085 + phase * 0.063);
	float envelope = 0.73 + 0.27 * sin(dot(p, across) * 0.23 - phase * 0.14);
	return direction * slope * envelope * (cos(phase) + 0.18 * cos(phase * 2.0));
}

void fragment() {
	vec3 ray = normalize(world_point - CAMERA_POSITION_WORLD);
	float pixel = max(length(dFdx(ray)), length(dFdy(ray)));
	float altitude = max(ray.y, 0.0);
	vec3 sky = mix(vec3(0.018, 0.026, 0.048), vec3(0.005, 0.011, 0.030),
	               smoothstep(0.0, 0.32, altitude));

	if (ray.y > 0.0) {
		for (int i = 0; i < stars.length(); i++) {
			vec4 star = stars[i];
			vec3 offset = (ray - star.xyz) / pixel;
			float profile = max(1.0 - dot(offset, offset) * 0.52, 0.0);
			sky += vec3(0.17, 0.18, 0.19) * pow(0.42, star.w) * profile * profile;
		}
	}

	vec3 offset = ray - moon_direction;
	float moon_offset = length(offset);
	float disk = 1.0 - smoothstep(moon_radius - pixel * 0.5, moon_radius + pixel * 0.5, moon_offset);
	vec2 face = vec2(dot(offset, moon_sunward), dot(offset, cross(moon_direction, moon_sunward))) / moon_radius;
	float depth = sqrt(max(1.0 - dot(face, face), 0.0));
	float phase_cosine = 2.0 * moon_lit_fraction - 1.0;
	float sun_incidence = face.x * sqrt(1.0 - phase_cosine * phase_cosine) + depth * phase_cosine;
	float lit = smoothstep(0.0, pixel / moon_radius, sun_incidence);
	// Add only the lit surface. The dark half is the same sky as its surroundings.
	sky = mix(sky, vec3(0.63, 0.68, 0.75) * mix(0.53, 1.0, max(sun_incidence, 0.0)), disk * lit);

	vec3 color = sky;
	if (ray.y < 0.001) {
		float distance_out = min((CAMERA_POSITION_WORLD.y + 2.7) / max(-ray.y, 0.0004), 4500.0);
		vec2 p = CAMERA_POSITION_WORLD.xz + ray.xz * distance_out;
		vec2 warp = vec2(wave_noise(p * 0.14), wave_noise(p * 0.19 + 37.0)) - 0.5;
		vec2 warped = p + warp * vec2(4.1, 4.8);
		vec2 slopes = swell(warped, vec2(0.46, -0.89), 0.56, 1.78, 0.155)
		            + swell(warped, vec2(0.18, -0.98), 1.36, 2.53, 0.095);
		slopes += swell(warped, vec2(0.69, -0.72), 3.81, 4.24, 0.039)
		        * (1.0 - smoothstep(23.0, 90.0, distance_out));
		slopes *= 1.0 - smoothstep(85.0, 265.0, distance_out);
		vec3 normal = normalize(vec3(-slopes.x, 1.0, -slopes.y));
		vec3 reflected = reflect(ray, normal);
		float fresnel = pow(1.0 - clamp(dot(-ray, normal), 0.0, 1.0), 5.0);
		vec3 water = mix(vec3(0.0024, 0.0052, 0.011), vec3(0.012, 0.021, 0.039), fresnel);
		water *= mix(0.54, 1.22, smoothstep(-0.24, 0.34, reflected.y));
		float alignment = max(dot(reflected, moon_direction), 0.0);
		float glint = (0.065 * pow(alignment, 102.0) + 0.080 * pow(alignment, 380.0));
		glint *= mix(0.32, 1.0, wave_noise(p * vec2(0.41, 0.22)));
		water += vec3(0.43, 0.57, 0.79) * glint * (1.0 - smoothstep(88.0, 285.0, distance_out));
		water = mix(water, vec3(0.008, 0.014, 0.029), smoothstep(110.0, 1200.0, distance_out));
		color = mix(water, sky, smoothstep(-0.001, 0.001, ray.y));
	}
	ALBEDO = color;
}
