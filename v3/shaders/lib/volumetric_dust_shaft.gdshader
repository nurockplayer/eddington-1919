shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, fog_disabled;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
// World-space centers of the aperture and the receiving surface. Enclose both
// radii in an outward-facing, opaque-depth-free BoxMesh proxy.
uniform vec3 source_position = vec3(0.0, 2.0, 0.0);
uniform vec3 stop_position = vec3(0.0, 0.0, 0.0);
uniform float source_radius : hint_range(0.02, 0.65, 0.01) = 0.08;
uniform float stop_radius : hint_range(0.08, 1.2, 0.01) = 0.63;
uniform vec4 light_color : source_color = vec4(1.0, 0.72, 0.44, 1.0);
uniform float scattering : hint_range(0.0, 0.2, 0.001) = 0.055;
uniform float animation_seconds = 0.0;
uniform float frozen_seconds = 0.0;
uniform bool reduced_motion = false;

vec3 view_point(vec2 screen_uv, float depth, mat4 inverse_projection) {
	// Forward+ uses reverse Z with NDC in [0, 1] for depth.
	vec4 p = inverse_projection * vec4(screen_uv * 2.0 - 1.0, depth, 1.0);
	return p.xyz / p.w;
}

void fragment() {
	vec3 near_view = view_point(SCREEN_UV, 1.0, INV_PROJECTION_MATRIX);
	vec3 end_view = view_point(SCREEN_UV, texture(scene_depth, SCREEN_UV).r, INV_PROJECTION_MATRIX);
	vec3 ray_origin = (INV_VIEW_MATRIX * vec4(near_view, 1.0)).xyz;
	vec3 ray_span = (INV_VIEW_MATRIX * vec4(end_view - near_view, 0.0)).xyz;
	float depth_distance = length(ray_span);
	vec3 ray = ray_span / max(depth_distance, 0.0001);
	float ray_pixel = length(dFdx(ray));
	float origin_pixel = length(dFdx(ray_origin));

	vec3 length_vector = stop_position - source_position;
	float shaft_length = length(length_vector);
	vec3 axis = length_vector / shaft_length;
	vec3 center = (source_position + stop_position) * 0.5;
	float radius = max(source_radius, stop_radius);
	vec3 center_ray = center - ray_origin;
	float midpoint = dot(center_ray, ray);
	float span_squared = shaft_length * shaft_length * 0.25 + radius * radius -
		dot(center_ray, center_ray) + midpoint * midpoint;
	float half_span = sqrt(max(span_squared, 0.0));
	float entry = max(0.0, midpoint - half_span);
	float exit_at = min(depth_distance, midpoint + half_span);
	float stride = max(0.0, exit_at - entry) / 16.0;
	float density = 0.0;
	for (int i = 0; i < 16; i++) {
		float along = entry + (float(i) + 0.5) * stride;
		vec3 p = ray_origin + ray * along - source_position;
		float fraction = dot(p, axis) / shaft_length;
		float tube_radius = mix(source_radius, stop_radius, clamp(fraction, 0.0, 1.0));
		float radial = length(p - axis * (fraction * shaft_length)) / tube_radius;
		float boundary = (1.0 - smoothstep(0.53, 1.0, radial)) *
			smoothstep(0.0, 0.045, fraction) * (1.0 - smoothstep(0.965, 1.0, fraction));
		density += boundary * mix(1.0, 0.32, clamp(fraction, 0.0, 1.0)) *
			smoothstep(0.0, 0.12, depth_distance - along);
	}

	// Twenty sparse motes projected at 1–2 px, kept within the lit volume and depth tested.
	vec3 reference = abs(axis.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 tangent = normalize(cross(axis, reference));
	vec3 bitangent = cross(axis, tangent);
	float clock = reduced_motion ? frozen_seconds : animation_seconds;
	float motes = 0.0;
	// The projected sphere also limits this work when the proxy extends beyond the shaft.
	if (stride > 0.0) {
		for (int i = 0; i < 20; i++) {
			float seed = float(i) + 0.5;
			float axial = fract(seed * 0.61803399 + clock * (0.011 + fract(seed * 0.13) * 0.010));
			float orbit = seed * 2.39996 + clock * 0.14;
			float spread = sqrt(fract(seed * 0.70710678)) * 0.86 *
				mix(source_radius, stop_radius, axial);
			vec3 mote = source_position + length_vector * axial +
				(tangent * cos(orbit) + bitangent * sin(orbit)) * spread - ray_origin;
			float projection = dot(mote, ray);
			float pixel = max(origin_pixel, max(projection, 0.0) * ray_pixel);
			float separation = length(mote - ray * projection);
			float dot_shape = 1.0 - smoothstep(pixel * 0.18, pixel * 0.94, separation);
			motes += dot_shape * smoothstep(0.0, 0.035, projection) *
				smoothstep(0.0, 0.075, depth_distance - projection) *
				smoothstep(0.0, 0.09, axial) * (1.0 - smoothstep(0.91, 1.0, axial));
		}
	}
	ALBEDO = light_color.rgb;
	ALPHA = clamp(scattering * (density * stride + motes * 3.4), 0.0, 0.17);
}
