shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 tint : source_color = vec3(0.40, 0.59, 0.91);
uniform float density = 0.105;
uniform float streak = 7.0;

varying float along;

void vertex() {
	along = UV.y;
}

void fragment() {
	float facing = smoothstep(0.04, 0.76, abs(dot(normalize(NORMAL), normalize(VIEW))));
	float ends = smoothstep(0.0, 0.12, along) * (1.0 - smoothstep(0.62, 1.0, along));
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float contact = smoothstep(0.0, 0.42, VERTEX.z - scene_point.z / scene_point.w);
	float bands = 0.82 + 0.18 * sin(UV.x * 6.2831853 * streak + along * 5.0 + TIME * 0.22);
	ALBEDO = tint;
	ALPHA = density * facing * ends * contact * bands;
}
