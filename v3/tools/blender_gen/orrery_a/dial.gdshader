shader_type spatial;
render_mode cull_disabled;

uniform sampler2D engraving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cut_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cut_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 plain_silver : source_color = vec4(0.856, 0.845, 0.822, 1.0);

varying flat float projected_diameter;

void vertex() {
	// The 0.510 m dial face is horizontal and centred above the mesh origin.
	vec4 face_center = MODELVIEW_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0);
	projected_diameter = 0.510 * length(MODELVIEW_MATRIX[0].xyz)
			* abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y / (-2.0 * face_center.z);
}

void fragment() {
	float detail = smoothstep(550.0, 700.0, projected_diameter);
	ALBEDO = mix(plain_silver.rgb, texture(engraving, UV).rgb, detail) * vec3(0.43, 0.61, 1.16);
	METALLIC = 0.94;
	ROUGHNESS = mix(0.32, texture(cut_roughness, UV).g, detail);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(cut_normal, UV).rgb, detail);
}
