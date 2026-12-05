shader_type canvas_item;
render_mode unshaded;
#include "hyades.gdshaderinc"

uniform float astigmatism : hint_range(0.0, 1.0) = 0.0;

float response(vec2 delta, vec2 sigma) {
	vec2 focus = delta / sigma;
	return exp(-dot(focus, focus));
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 plate = (UV - vec2(0.5, 0.48)) * vec2(aspect, 1.0) * 2.58;
	float r = length(plate);
	vec2 sky = plate * vec2(4.35, -4.35);
	float outer = 1.0 - smoothstep(0.99, 1.0, r);
	vec3 color = vec3(0.018, 0.035, 0.065) * pow(max(0.0, 1.0 - r), 0.68);
	for (int i = 0; i < 10; i++) {
		vec2 delta = sky - HYADES[i];
		// Tangential and sagittal foci split as the flat coelostat distorts.
		float angle = atan(HYADES[i].y, HYADES[i].x) * 0.38 + 0.50;
		mat2 axes = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		vec2 axis = delta * axes;
		float width = mix(0.017, 0.052, astigmatism);
		float lengthwise = mix(0.017, 0.21 + length(HYADES[i]) * 0.035, astigmatism);
		float core = response(axis, vec2(lengthwise, width));
		float skirt = response(axis, vec2(lengthwise * 1.55, width * 1.8)) * 0.21;
		float second_focus = response(axis - vec2(0.0, 0.036), vec2(width * 1.1, lengthwise * 0.44));
		vec3 tint = i == 0 ? vec3(1.0, 0.72, 0.43) : vec3(0.74, 0.86, 1.0);
		color += tint * (core * mix(1.0, 0.46, astigmatism) + skirt + second_focus * 0.10 * astigmatism) * MAGNITUDE[i];
	}
	float glass = exp(-abs(r - 0.943) * 72.0);
	float rim = exp(-abs(r - 1.028) * 210.0) + exp(-abs(r - 1.066) * 280.0) * 0.42;
	float angle = atan(plate.y, plate.x);
	float ticks = smoothstep(0.996, 1.0, cos(angle * 72.0)) * smoothstep(1.026, 1.034, r)
		* (1.0 - smoothstep(1.055, 1.061, r));
	vec3 brass = vec3(0.44, 0.30, 0.15) * (0.62 + 0.38 * sin(angle + 1.2));
	COLOR = vec4(vec3(0.008, 0.010, 0.017) + (color + glass * vec3(0.014, 0.027, 0.046)) * outer
		+ brass * (rim * 0.54 + ticks * 0.65), 1.0);
}
