shader_type spatial;
render_mode cull_disabled;

uniform vec3 tint : source_color = vec3(0.29, 0.19, 0.13);
varying vec3 timber_position;

void vertex() {
	timber_position = VERTEX;
}

void fragment() {
	vec3 p = timber_position;
	float waviness = sin(p.y * 12.0 + p.z * 2.5) + 1.4 * sin(p.y * 4.0 - p.z * 7.0);
	float grain = sin(p.x * 430.0 + p.z * 38.0 + waviness);
	float growth = sin(p.x * 79.0 + p.z * 25.0 + waviness);
	ALBEDO = tint * COLOR.rgb * (0.88 + 0.07 * grain + 0.10 * growth);
	ROUGHNESS = 0.82;
}
