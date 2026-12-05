shader_type spatial;
render_mode cull_disabled;

uniform sampler2D limewash_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D limewash_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D limewash_roughness : filter_linear_mipmap_anisotropic;
uniform float band_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 courtyard_point;

void vertex() {
	courtyard_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wall = courtyard_point.xy;
	float wake = wall.y * 23.0 + wall.x * 7.2
		+ sin(wall.x * 2.1 - TIME * 3.0) * 1.8 + sin(wall.y * 7.1 + TIME * 2.1);
	float bands = pow(0.5 + 0.5 * sin(wake - TIME * 10.6), 2.8);
	float broken = 0.64 + 0.36 * sin(wall.x * 4.0 + TIME * 2.0 + sin(wall.y * 3.0));
	float shade = bands * broken * band_strength * 0.40;
	ALBEDO = texture(limewash_color, UV).rgb * (1.0 - shade);
	NORMAL_MAP = texture(limewash_normal, UV).rgb;
	ROUGHNESS = texture(limewash_roughness, UV).g;
}
