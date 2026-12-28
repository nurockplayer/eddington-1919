shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

void fragment() {
	float facing = max(dot(normalize(NORMAL), VIEW), 0.0);
	float fresnel = pow(1.0 - facing, 4.0);
	// The envelope transmits the filament and catches the warm shade lining
	// along its curve, with a darker rim where it reflects the shade's opening.
	vec3 reflected = reflect(-VIEW, normalize(NORMAL));
	float shade = smoothstep(-0.25, 0.65, reflected.y);
	ALBEDO = mix(vec3(0.14, 0.10, 0.065), vec3(0.92, 0.76, 0.53), shade);
	ALPHA = 0.07 + 0.55 * fresnel;
}
