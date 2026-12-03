shader_type canvas_item;

void light() {
	// Lift the stock and the raised woodgrain without bleaching the engraved cuts.
	float tone = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec2 margin = min(UV, 1.0 - UV);
	float edge = smoothstep(0.0, 0.12, min(margin.x, margin.y));
	float relief = max(0.0, dot(LIGHT_DIRECTION, NORMAL));
	float receiver = smoothstep(0.21, 0.76, tone) * edge;
	LIGHT = vec4(COLOR.rgb * LIGHT_COLOR.rgb * LIGHT_ENERGY * relief * receiver, LIGHT_COLOR.a);
}
