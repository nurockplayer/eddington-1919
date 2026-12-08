shader_type spatial;
render_mode unshaded;

uniform vec2 arc_xy;
varying vec2 reflector_xy;

void vertex() {
	reflector_xy = VERTEX.xy;
}

void fragment() {
	float distance_from_arc = length((reflector_xy - arc_xy) * vec2(9.2, 6.5));
	float heat = 1.0 - smoothstep(0.0, 1.0, distance_from_arc);
	ALBEDO = mix(vec3(0.49, 0.225, 0.07), vec3(0.82, 0.49, 0.23), heat);
}
