shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D plate : source_color, filter_linear, repeat_disable;
uniform float lamp = 1.0;

void fragment() {
	vec3 image = texture(plate, UV).rgb;
	vec2 d = (UV - 0.5) * 2.0;
	float vignette = 1.0 - 0.23 * dot(d, d);
	float weave = 1.0 - 0.042 * sin(UV.x * 1710.0) * cos(UV.y * 980.0);
	float flicker = 0.985 + 0.015 * sin(TIME * 9.0 + sin(TIME * 13.0));
	ALBEDO = image * vignette * weave * flicker * lamp * 1.2;
}
