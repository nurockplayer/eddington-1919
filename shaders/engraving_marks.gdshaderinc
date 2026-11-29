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

// One family of parallel lines. u: line coordinate. g: |du| per pixel.
// cover: share of ink wanted, 0..1. px: spacing in pixels. max_lod: cap on
// log2(spacing) for periodic coordinates (99.0 for none).
float hatch(float u, float g, float cover, float px, float max_lod) {
	float lod = min(log2(max(g, 0.0000001) * px), max_lod + 0.999);
	float s0 = exp2(floor(lod));
	float f = lod - floor(lod);
	float w_odd = 1.0 - smoothstep(0.15, 0.85, f);   // every second line tapers out toward the next octave
	float v = u / (2.0 * s0);
	float aa = 0.6 * g / (2.0 * s0);
	float h_even = 0.5 * cover / (1.0 + w_odd);
	float h_odd = h_even * w_odd;
	float d_even = abs(fract(v + 0.5) - 0.5);
	float d_odd = abs(fract(v) - 0.5);
	return max(line_cov(d_even, h_even, aa), line_cov(d_odd, h_odd, aa));
}
// |d(dot(P, a))| per pixel on the surface through the view-space point z * q
// (q.z = -1) with view-space normal n. k: view units per pixel at depth 1.
float grad_px(vec3 a_v, vec3 n_v, vec3 q, float z, float k) {
	float nq = dot(n_v, q);
	nq = (nq < 0.0 ? -1.0 : 1.0) * max(abs(nq), 0.06);
	float aq = dot(a_v, q);
	vec2 d = vec2(a_v.x - aq * n_v.x / nq, a_v.y - aq * n_v.y / nq);
	return z * k * length(d);
}

vec3 view_pos(sampler2D depth, vec2 uv, mat4 inv_proj) {
	float raw = texture(depth, uv).r;
	if (raw < 0.00001) {
		// Sky: a point far along the ray, so differences against it read as an edge.
		vec4 far4 = inv_proj * vec4(uv * 2.0 - 1.0, 0.5, 1.0);
		return normalize(far4.xyz / far4.w) * 4000.0;
	}
	vec4 p = inv_proj * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return p.xyz / p.w;
}

// Surface-anchored octave ruling. Bring in halfway cuts before a projected
// interval reaches 7.2 px at 1080p, then carry them forward as the next octave.
float engraving_rule(float coordinate, float gradient, float scale, float width, float density) {
	float g = max(gradient, 0.0000001);
	float period = exp2(ceil(log2(g * 3.6 * scale)));
	float pitch = period / g;
	float phase = fract(coordinate / period);
	float even = line_cov(min(phase, 1.0 - phase) * pitch, 0.5 * width, 0.5);
	float odd = line_cov(abs(phase - 0.5) * pitch, 0.5 * width, 0.5);
	float between = smoothstep(mix(6.35, 5.9, density) * scale, 7.2 * scale, pitch);
	return max(even, odd * between);
}

// Oblique cuts trace the surface relief of the garment.
const vec3 CLOTH_ACROSS = vec3(0.46, 0.89, 0.0);
const vec3 CLOTH_CROSS = vec3(-0.89, 0.46, 0.0);
