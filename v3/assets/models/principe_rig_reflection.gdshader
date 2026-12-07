shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D reflection : filter_linear, repeat_disable;
varying vec2 glass_uv;

void vertex() {
	glass_uv = vec2(VERTEX.x, -VERTEX.z) / 0.4064 + vec2(0.5);
}

void fragment() {
	ALBEDO = texture(reflection, glass_uv).rgb * vec3(0.94, 0.95, 0.97);
}
