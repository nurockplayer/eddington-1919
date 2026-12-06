shader_type canvas_item;

void fragment() {
	vec2 uv = UV;
	float radius = length((uv - vec2(0.5)) * vec2(1.33, 1.03));
	float vignette = smoothstep(0.385, 0.82, radius) * 0.75;
	float bar = 1.0 - step(0.083, min(uv.y, 1.0 - uv.y));
	COLOR = vec4(vec3(0.012, 0.011, 0.013), max(bar * 0.97, vignette));
}
