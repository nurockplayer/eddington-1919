shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled;

uniform vec3 aperture;
uniform vec3 gate;
uniform vec2 half_gate = vec2(2.63, 1.36);
uniform float strength = 1.0;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 world_face;

void vertex() {
	world_face = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void clip_plane(float origin, float velocity, inout float first, inout float last) {
	if (abs(velocity) < 0.00001) {
		if (origin > 0.0) { last = -1.0; }
	} else if (velocity < 0.0) {
		first = max(first, -origin / velocity);
	} else {
		last = min(last, -origin / velocity);
	}
}

void fragment() {
	vec3 ray = normalize(world_face - CAMERA_POSITION_WORLD);
	vec3 local_eye = CAMERA_POSITION_WORLD - aperture;
	vec3 axis = gate - aperture;
	float t0 = local_eye.z / axis.z;
	float dt = ray.z / axis.z;
	vec2 o = local_eye.xy - t0 * axis.xy;
	vec2 v = ray.xy - dt * axis.xy;
	vec2 a = vec2(0.145, 0.130);
	vec2 b = half_gate - a;
	float first = 0.0;
	float last = 80.0;
	clip_plane(-t0, -dt, first, last);
	clip_plane(t0 - 1.0, dt, first, last);
	clip_plane(o.x - a.x - t0 * b.x, v.x - dt * b.x, first, last);
	clip_plane(-o.x - a.x - t0 * b.x, -v.x - dt * b.x, first, last);
	clip_plane(o.y - a.y - t0 * b.y, v.y - dt * b.y, first, last);
	clip_plane(-o.y - a.y - t0 * b.y, -v.y - dt * b.y, first, last);

	float depth = texture(scene_depth, SCREEN_UV).r;
	if (depth > 0.00001) {
		vec4 occluder = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
		last = min(last, length(occluder.xyz / occluder.w));
	}
	if (first >= last) { discard; }

	float density = 0.0;
	for (int i = 0; i < 8; i++) {
		float d = mix(first, last, (float(i) + 0.5) / 8.0);
		float t = t0 + d * dt;
		vec2 q = (o + d * v) / (a + t * b);
		float edge = 1.0 - max(abs(q.x), abs(q.y));
		float ribs = 0.85 + 0.10 * sin(q.x * 23.0 + q.y * 19.0 + t * 3.0)
			+ 0.05 * sin(q.y * 57.0 - q.x * 23.0 + TIME * 0.83);
		density += smoothstep(0.0, 0.28, edge) * ribs / (0.72 + t * 2.6);
	}
	float fresnel = pow(1.0 - abs(dot(ray, normalize(axis))), 2.0);
	ALBEDO = vec3(1.0, 0.79, 0.49);
	ALPHA = (1.0 - exp(-density * 0.024 * (last - first))) * (0.42 + 0.5 * fresnel) * strength;
}
