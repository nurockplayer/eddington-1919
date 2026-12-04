shader_type spatial;

uniform vec4 finish : source_color = vec4(0.27, 0.145, 0.078, 1.0);
uniform bool end_grain = false;
instance uniform vec3 half_size;
varying vec3 wood_position;
varying vec3 face_normal;

void vertex() {
	wood_position = VERTEX;
	face_normal = abs(NORMAL);
}

float fibre(float cycles) {
	return sin(TAU * cycles) * (1.0 - smoothstep(0.28, 0.58, fwidth(cycles)));
}

void fragment() {
	vec3 p = wood_position;
	vec3 edge = half_size - abs(p) + face_normal;
	float distance_to_edge = min(edge.x, min(edge.y, edge.z));
	float along = half_size.z > half_size.x || face_normal.x > 0.5 ? p.z : p.x;
	float across = face_normal.y > 0.5 ? p.x + p.z - along : p.y;
	float rings = across * 280.0 + 0.41 * sin(58.0 * along + 50.0 * across)
		+ 0.17 * sin(203.0 * along - 72.0 * across);
	if (end_grain) {
		rings = length(p.xy + vec2(0.014, 0.008)) * 490.0;
	}
	float grain = 0.16 * fibre(rings) + 0.065 * fibre(1.87 * rings + 0.39);
	float worn = (1.0 - smoothstep(0.0006, 0.0022, distance_to_edge)) * (end_grain ? 0.0 : 0.31);
	ALBEDO = finish.rgb * (1.0 + grain + worn);
	ROUGHNESS = (end_grain ? 0.72 : 0.61) - 0.16 * worn;
}
