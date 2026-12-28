shader_type spatial;
render_mode cull_disabled;

uniform bool engraved_face = true;
uniform sampler2D engraving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cut_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cut_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

const vec3 LUMINANCE = vec3(0.2126, 0.7152, 0.0722);
const float SILVER = 0.69;

varying flat float projected_diameter;
varying flat vec3 dial_up;

void vertex() {
	// The 0.510 m dial face is horizontal and centred above the mesh origin.
	vec4 face_center = MODELVIEW_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0);
	projected_diameter = 0.510 * length(MODELVIEW_MATRIX[0].xyz)
			* abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y / (-2.0 * face_center.z);
	dial_up = normalize(MODELVIEW_NORMAL_MATRIX * vec3(0.0, 1.0, 0.0));
}

void fragment() {
	ALBEDO = vec3(SILVER);
	METALLIC = 0.94;
	ROUGHNESS = 0.32;
	if (engraved_face) {
		float detail = smoothstep(550.0, 700.0, projected_diameter);
		float cut = dot(texture(engraving, UV).rgb, LUMINANCE);
		ALBEDO = vec3(mix(SILVER, cut, detail));
		ROUGHNESS = mix(ROUGHNESS, texture(cut_roughness, UV).g, detail);
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(cut_normal, UV).rgb, detail);
	} else {
		// Continue the bevel's reflected ceiling light onto the turned edge.
		NORMAL = normalize(mix(NORMAL, dial_up, 0.67));
	}
}

void light() {
	// Keep the lamp's intensity and a little of its warmth on the silver.
	vec3 radiance = 0.65 * mix(vec3(dot(LIGHT_COLOR, LUMINANCE)), LIGHT_COLOR, 0.10)
			* ATTENUATION / PI;
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += nl * radiance;
	if (!LIGHT_IS_DIRECTIONAL) {
		vec3 half_vector = normalize(LIGHT + VIEW);
		float nh = clamp(dot(NORMAL, half_vector), 0.0, 1.0);
		float nv = max(dot(NORMAL, VIEW), 0.001);
		float alpha = pow(ROUGHNESS + 0.02, 2.0);
		float alpha_squared = alpha * alpha;
		float ggx = alpha_squared / pow(1.0 + (alpha_squared - 1.0) * nh * nh, 2.0);
		float visibility = 0.5 / mix(2.0 * nl * nv, nl + nv, alpha);
		vec3 fresnel = mix(ALBEDO * METALLIC, vec3(1.0),
				pow(1.0 - clamp(dot(LIGHT, half_vector), 0.0, 1.0), 5.0));
		SPECULAR_LIGHT += nl * ggx * visibility * fresnel * radiance * SPECULAR_AMOUNT;
	}
}
