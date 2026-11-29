float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Coverage of one line of half-width h at distance d from its centre, for a
// pixel footprint aa (all in line-coordinate units). Hairlines fade, never alias.
float line_cov(float d, float h, float aa) {
	return clamp((h - d) / (2.0 * aa) + 0.5, 0.0, 1.0) * clamp(h / aa, 0.0, 1.0);
}
