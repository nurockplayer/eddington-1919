shader_type canvas_item;

uniform float motion_time;

void fragment() {
	float glass = texture(TEXTURE, UV).r;
	float column = (UV.x + UV.y * 0.14) * 88.0;
	float seed = fract(sin(floor(column) * 41.73) * 10743.0);
	float fall = fract(UV.y * 9.0 - motion_time * (2.9 + seed * 2.1) + seed);
	float streak = (1.0 - smoothstep(0.04, 0.11, abs(fract(column) - 0.5)))
		* smoothstep(0.0, 0.17, fall) * (1.0 - smoothstep(0.21, 0.44, fall));
	COLOR = vec4(0.65, 0.70, 0.73, glass * streak * 0.38);
}
