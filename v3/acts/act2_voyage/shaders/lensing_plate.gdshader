shader_type spatial;
render_mode unshaded;

// x/y are the published 50-arcminute standard coordinates, z is photographic magnitude.
uniform vec3 stars[13];
uniform vec2 sun = vec2(0.553, -0.246);
uniform float solar_radius = 0.314;
uniform float scaled_deflection = 0.0;
uniform float lens_center_x = -0.018;
const float METERS_PER_UNIT = 0.098;
const float APERTURE_METERS = 0.161;
const float GLASS_HEIGHT_METERS = 0.008;
varying vec2 plate_point;
varying flat vec3 eye_in_plate;

void vertex() {
	plate_point = VERTEX.xz;
	eye_in_plate = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float disk(float r, float size, float blur) {
	return 1.0 - smoothstep(size - blur, size + blur, r);
}

void fragment() {
	// North up, east left, as in the 1920 diagram.
	vec2 chart = -plate_point / METERS_PER_UNIT;
	vec2 ray_hit = plate_point + (eye_in_plate.xz - plate_point)
		* (GLASS_HEIGHT_METERS / eye_in_plate.y);
	float aperture = length(ray_hit - vec2(lens_center_x, 0.0));
	float viewed_through_glass = 1.0 - smoothstep(APERTURE_METERS - 0.002, APERTURE_METERS, aperture);
	float distance_to_sun = length(chart - sun);
	float blur = max(0.003, length(fwidth(chart)) * 0.44);
	float field_grid = max(disk(abs(fract(chart.x * 2.0 + 0.5) - 0.5), 0.007, blur),
		disk(abs(fract(chart.y * 2.0 + 0.5) - 0.5), 0.007, blur));
	float marks = field_grid * 0.20;
	marks = max(marks, disk(abs(distance_to_sun - solar_radius), 0.010, blur) * 0.54);
	marks = max(marks, disk(abs(distance_to_sun - 2.0 * solar_radius), 0.005, blur) * 0.24);
	marks = max(marks, disk(distance_to_sun, 0.020, blur) * 0.55);
	for (int i = 0; i < 13; i++) {
		vec2 reference = stars[i].xy;
		vec2 radial = reference - sun;
		// Shift outward by alpha * r_sun / r. This vector has magnitude proportional to 1/r.
		vec2 apparent = reference + radial * (scaled_deflection / dot(radial, radial));
		float ink_radius = mix(0.024, 0.012, (stars[i].z - 4.5) / 3.5);
		float star = mix(disk(distance(chart, reference), ink_radius, blur),
			disk(distance(chart, apparent), ink_radius, blur), viewed_through_glass);
		float baseline = disk(abs(distance(chart, reference) - 0.030), 0.004, blur);
		marks = max(marks, max(star, baseline * 0.53));
	}
	float backlight = 1.0 - 0.29 * smoothstep(0.24, 2.3, length(chart));
	ALBEDO = mix(vec3(0.32, 0.29, 0.235) * backlight, vec3(0.038, 0.030, 0.022), marks);
}
