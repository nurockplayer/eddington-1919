shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform sampler2D negative : filter_linear_mipmap, repeat_disable;
uniform float projection : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 plate_uv = mix(vec2(0.5), UV, 3868.0 / 4096.0);
	float density = pow((texture(negative, plate_uv).r + 0.055) / 1.055, 2.4);
	// Linear light, calibrated against the encoded field of the Act 4 negative.
	vec3 plate = density * vec3(0.412, 0.451, 0.503);
	vec3 blank_field = vec3(0.62, 0.67, 0.74);
	ALBEDO = mix(blank_field, plate, projection);
}
