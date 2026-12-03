shader_type spatial;

uniform vec4 finish : source_color = vec4(0.14, 0.12, 0.105, 1.0);
uniform float metalness = 0.46;
uniform vec2 roughness_range = vec2(0.30, 0.45);
uniform vec3 striation = vec3(590.0, 1550.0, 680.0);
uniform float glow = 0.0;
uniform float interaction_glint = 0.0;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float marks = sin(dot(local_position, striation)
		+ 1.7 * sin(dot(local_position, vec3(-271.0, 900.0, 391.0))));
	float wear = 0.5 + 0.5 * marks;
	ALBEDO = finish.rgb * mix(0.72, 1.14, wear);
	METALLIC = metalness;
	ROUGHNESS = mix(roughness_range.y, roughness_range.x, wear);
	float bevel = 0.36 + 0.64 * (1.0 - abs(dot(NORMAL, VIEW)));
	ROUGHNESS *= 1.0 - 0.22 * interaction_glint;
	EMISSION = finish.rgb * glow + bevel * interaction_glint * vec3(0.31, 0.15, 0.045);
}
