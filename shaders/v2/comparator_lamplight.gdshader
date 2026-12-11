shader_type canvas_item;

void fragment() {
	vec3 ink = texture(TEXTURE, UV).rgb;
	// Lift the shoulder of the printed strokes in the pool of the lamp.
	// The dark cuts remain, and the paper reserve keeps its original tone.
	float tone = dot(ink, vec3(0.2126, 0.7152, 0.0722));
	float lamp = 1.0 - smoothstep(0.08, 0.64, length((UV - vec2(0.29, 0.34)) * vec2(1.0, 0.68)));
	float shoulder = smoothstep(0.14, 0.58, tone) * (1.0 - smoothstep(0.58, 0.93, tone));
	COLOR = vec4(ink + shoulder * lamp * vec3(0.14, 0.11, 0.07), 1.0);
}
