// Positions are composed around the eclipsed Sun, in apparent solar radii.
// The down-right warm star is Aldebaran, in the foreground of the Hyades.
const vec2 HYADES[10] = {
	vec2(2.71, -2.38), vec2(0.68, -1.35), vec2(-1.54, -1.69),
	vec2(-2.27, -0.63), vec2(1.43, -2.02), vec2(-2.86, -2.81),
	vec2(2.07, -1.77), vec2(-1.64, 1.59), vec2(3.46, -0.25),
	vec2(-0.49, -2.78)
};
const float MAGNITUDE[10] = {1.0, 0.74, 0.54, 0.48, 0.57, 0.43, 0.34, 0.48, 0.31, 0.29};

float sobral_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}
