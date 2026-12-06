#include "res://v3/acts/act3_principe/horizon_openings.gdshaderinc"

uniform sampler2D horizon_strip : source_color, filter_linear, repeat_disable;
uniform float horizon_strip_opacity;

vec3 totality_bank(vec3 sight, vec3 sky_fill) {
	float weight = 1.0 - smoothstep(0.018, 0.080, abs(sight.y));
	return mix(sky_fill, vec3(0.0051, 0.0057, 0.00775), weight);
}

vec3 paint_horizon(vec3 bank, vec3 sight, float edge_width) {
	// The apparent sea horizon is depressed below horizontal from the bluff.
	float height = asin(sight.y) + 0.010;
	if (height < 0.0 || height > radians(3.8)) {
		return bank;
	}
	float u = horizon_strip_u(horizon_azimuth(sight));
	vec4 paint = texture(horizon_strip, vec2(u, 1.0 - height / radians(3.8)));
	// The strip is graded for the settled totality exposure of 4.2.
	float coverage = smoothstep(0.0, edge_width, height);
	return mix(bank, paint.rgb / 4.2, paint.a * coverage * horizon_strip_opacity);
}
