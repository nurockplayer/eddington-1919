shader_type spatial;
render_mode blend_mix, depth_draw_never;

uniform sampler2D negative : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	// The clear field transmits the buff paper. Only the star densities and
	// reflection off the glass surface obscure it.
	float exposure = texture(negative, UV).r;
	float stars = 1.0 - smoothstep(0.41, 0.821, exposure);
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 5.0);
	ALBEDO = mix(vec3(0.15, 0.19, 0.16), vec3(0.009, 0.011, 0.009), stars);
	ROUGHNESS = 0.16;
	SPECULAR = 0.52;
	ALPHA = mix(0.09 + 0.27 * fresnel, 0.95, stars);
}
