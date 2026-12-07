shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform sampler2D negative : filter_linear_mipmap, repeat_disable;
uniform float projection : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float density = pow((texture(negative, UV).r + 0.055) / 1.055, 2.4);
	// Linear light, calibrated against the encoded field of the Act 4 negative.
	vec3 plate = density * vec3(0.412, 0.451, 0.503);
	ALBEDO = mix(vec3(0.00045, 0.00049, 0.00057), plate, projection);
}
