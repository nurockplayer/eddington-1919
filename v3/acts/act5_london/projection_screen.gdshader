shader_type spatial;
render_mode specular_disabled;

uniform sampler2D negative : source_color, filter_linear_mipmap, repeat_disable;
uniform float aperture = 0.0;
uniform vec3 optical_origin;
uniform vec3 optical_axis;
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 thread = UV * vec2(660.0, 550.0);
	float weave_detail = 1.0 - clamp(max(fwidth(thread.x), fwidth(thread.y)), 0.0, 1.0);
	float weave = 1.0 + 0.065 * weave_detail * sin(TAU * thread.x) * sin(TAU * thread.y);
	ALBEDO = vec3(0.41, 0.40, 0.36) * weave;
	ROUGHNESS = 1.0;

	vec2 plate_uv = (UV - 0.5) / vec2(0.91, 0.82) + 0.5;
	vec2 border = min(plate_uv, 1.0 - plate_uv);
	float gate = smoothstep(0.0, 0.016, min(border.x, border.y));
	vec3 ray = normalize(world_point - optical_origin);
	float cosine = clamp(dot(ray, optical_axis), 0.0, 1.0);
	// Natural lens falloff (cos^4), plus the finite condenser's field stop.
	float field = 1.0 - 0.24 * smoothstep(0.12, 0.69, length(plate_uv - 0.5));
	float exposure = aperture * gate * pow(cosine, 4.0) * field;
	float transmission = texture(negative, plate_uv).r;
	EMISSION = vec3(0.58, 0.76, 0.95) * transmission * exposure * 2.0 * weave;
}
