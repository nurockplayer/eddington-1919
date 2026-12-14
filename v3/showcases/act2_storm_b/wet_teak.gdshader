shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D packed_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float storm_time = 0.0;
varying vec3 plank_position;

void vertex() {
	plank_position = VERTEX;
}

void fragment() {
	vec2 p = plank_position.xz;
	float standing_water = smoothstep(0.38, 1.05,
		sin(p.x * 1.18 + sin(p.y * 4.91)) * 0.53
		+ sin(p.y * 4.31 + p.x * 0.37) * 0.53
		+ cos(p.x * 5.0 - p.y * 16.0) * 0.17);
	vec2 cells = p * vec2(4.5, 6.1);
	vec2 ripple_center = vec2(0.27, 0.56)
		+ 0.22 * sin(floor(cells) * vec2(67.01, 31.93) + floor(cells).yx * 11.9);
	float d = length(fract(cells) - ripple_center);
	float ripple = sin(d * 57.0 - storm_time * 14.0) * exp(-d * 8.0) * standing_water;
	ALBEDO = texture(grain, UV).rgb * mix(1.08, 0.73, standing_water);
	NORMAL_MAP = texture(normal_grain, UV).rgb + vec3(ripple * .075, ripple * .12, 0.0);
	NORMAL_MAP_DEPTH = mix(0.81, 0.23, standing_water);
	ROUGHNESS = mix(texture(packed_roughness, UV).g + 0.060, 0.078 + abs(ripple) * 0.07, standing_water);
	SPECULAR = mix(0.45, 0.65, standing_water);
}
