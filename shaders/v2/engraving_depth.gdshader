shader_type canvas_item;

uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform vec2 pointer_shift;
uniform float motion_time;
uniform bool eclipse;

void vertex() {
	float depth = textureLod(depth_map, UV, 0.0).r;
	VERTEX += pointer_shift * mix(-0.3, 0.9, depth);
}

void fragment() {
	if (eclipse) {
		vec2 ray = (UV - vec2(0.5233, 0.186)) * vec2(1.0, 0.5625);
		float radius = length(ray);
		float corona = smoothstep(0.020, 0.028, radius) * (1.0 - smoothstep(0.031, 0.075, radius));
		float ink = smoothstep(0.34, 0.76, COLOR.r);
		float shimmer = sin(motion_time * 1.55 + atan(ray.y, ray.x) * 3.0);
		COLOR.rgb *= 1.0 + corona * ink * shimmer * 0.21;

		// A low cloud crossing the open sky. Its ragged margins follow the engraved diagonals.
		vec2 wind = UV - vec2(0.716 + 0.054 * sin(motion_time * 0.24), 0.33);
		wind.y += wind.x * 0.41 + 0.009 * sin(wind.x * 47.0);
		float wisp = 1.0 - smoothstep(0.10, 1.0, length(wind / vec2(0.127, 0.042)));
		float hatching = 0.78 + 0.22 * cos((UV.x + UV.y * 0.85) * 980.0);
		float sky = 1.0 - smoothstep(0.0, 0.27, texture(depth_map, UV).r);
		COLOR.rgb *= 1.0 - wisp * hatching * sky * 0.27;
	} else {
		// The green channel is glass uncovered by mullions, lamps and furniture.
		float glass = texture(depth_map, UV).g;
		float column = (UV.x + UV.y * 0.14) * 88.0;
		float seed = fract(sin(floor(column) * 41.73) * 10743.0);
		float fall = fract(UV.y * 9.0 - motion_time * (2.9 + seed * 2.1) + seed);
		float streak = (1.0 - smoothstep(0.04, 0.11, abs(fract(column) - 0.5)))
			* smoothstep(0.0, 0.17, fall) * (1.0 - smoothstep(0.21, 0.44, fall));
		COLOR.rgb = mix(COLOR.rgb, vec3(0.65, 0.70, 0.73), glass * streak * 0.38);
	}
}
