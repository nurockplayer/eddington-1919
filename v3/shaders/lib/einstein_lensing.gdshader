shader_type spatial;
render_mode unshaded, fog_disabled;

uniform float limb_deflection_arcsec : hint_range(0.0, 1.75, 0.001) = 1.75;
uniform float solar_radius_arcsec : hint_range(900.0, 1000.0, 0.1) = 948.0;
// Angular dimensions of the mesh UV field, with celestial north up and east left.
uniform vec2 field_size_arcsec = vec2(10200.0, 8400.0);
uniform sampler2D star_field : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform bool photographic_negative = false;

float distance_angle(float angle, float center) {
	return atan(sin(angle - center), cos(angle - center));
}

float wing(float angle, float center, float width) {
	float offset = distance_angle(angle, center) / width;
	return exp(-offset * offset);
}

void fragment() {
	vec2 centered_uv = UV - vec2(0.5);
	vec2 angle_arcsec = centered_uv * field_size_arcsec;
	float distance_squared = dot(angle_arcsec, angle_arcsec);
	float r = sqrt(distance_squared) / solar_radius_arcsec;
	float height = max(r - 1.0, 0.0);
	float position_angle = atan(-angle_arcsec.x, -angle_arcsec.y + 0.00001);
	float outside = smoothstep(1.0 - fwidth(r) * 0.5, 1.0 + fwidth(r) * 0.5, r);

	// Inverse lens mapping: observed position minus the outward apparent deflection.
	// The occulted interior has no sampled star image, so bound the denominator there.
	vec2 shift = limb_deflection_arcsec * solar_radius_arcsec * angle_arcsec /
		max(distance_squared, solar_radius_arcsec * solar_radius_arcsec);
	float starlight = texture(star_field, UV - shift / field_size_arcsec).r * outside;

	// 1919 position angles: 73° / 253° wings, north polar fan and the 112° prominence.
	float east_wing = wing(position_angle + height * 0.11, radians(73.0), 0.26);
	float west_wing = wing(position_angle - height * 0.16, radians(253.0), 0.37);
	float north = distance_angle(position_angle, radians(343.0));
	float plumes = wing(position_angle, radians(343.0), 0.34) *
		pow(0.5 + 0.5 * cos(north * 81.0 + north * height * 18.0), 3.0);
	float south = wing(position_angle, radians(164.0), 0.24);
	float filaments = 0.82 + 0.10 * sin(39.0 * position_angle + 3.0 * height) +
		0.08 * sin(71.0 * position_angle - 8.0 * height);
	float corona = outside * (0.16 * exp(-height * 11.0) +
		filaments * (0.27 * east_wing * exp(-height * 2.9) +
		0.21 * west_wing * exp(-height * 3.7) +
		0.19 * plumes * exp(-height * 8.0) + 0.095 * south * exp(-height * 5.4)));
	float arc = distance_angle(position_angle, radians(112.0));
	float prominence_top = 0.105 * exp(-pow(abs(arc) / 0.087, 2.0));
	float prominence = outside * exp(-pow(abs(height - prominence_top) / 0.021, 2.0)) *
		exp(-pow(abs(arc) / 0.091, 2.0));

	vec3 pearl = mix(vec3(0.73, 0.82, 0.91), vec3(0.94, 0.87, 0.78), exp(-height * 7.0));
	if (photographic_negative) {
		vec3 emulsion = vec3(0.59, 0.565, 0.522);
		ALBEDO = mix(vec3(0.64, 0.616, 0.577), emulsion, outside) -
			pearl * corona * 0.85 - vec3(starlight * 0.48 + prominence * 0.19);
	} else {
		vec3 sky = vec3(0.014, 0.020, 0.039);
		ALBEDO = mix(vec3(0.003, 0.004, 0.009), sky, outside) +
			pearl * corona + vec3(starlight * 0.48) + vec3(0.31, 0.084, 0.054) * prominence;
	}
}
