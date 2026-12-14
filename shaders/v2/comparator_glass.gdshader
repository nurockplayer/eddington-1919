shader_type canvas_item;

uniform bool aperture = true;
uniform vec2 star_uv = vec2(0.5);
uniform float crop = 0.24;

void fragment() {
	vec2 offset = UV - vec2(0.5);
	vec2 sample_uv = aperture ? star_uv + offset * crop : UV;
	vec3 plate = texture(TEXTURE, sample_uv).rgb;
	float grey = dot(plate, vec3(0.2126, 0.7152, 0.0722));
	float edge = length(offset);
	float alpha = aperture ? 1.0 - smoothstep(0.495 - fwidth(edge), 0.495, edge) : 1.0;
	COLOR = vec4(vec3(grey), alpha);
}
