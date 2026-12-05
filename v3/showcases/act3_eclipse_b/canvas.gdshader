shader_type spatial;
render_mode cull_disabled;

uniform sampler2D canvas_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D canvas_normal : hint_normal, filter_linear_mipmap_anisotropic;

void vertex() {
	float free_edge = sin(UV.x * PI) * sin(UV.y * PI);
	float gust = sin(TIME * 3.9 - UV.x * 8.3 + UV.y * 6.2);
	float snap = sin(TIME * 8.1 + UV.x * 16.0 + UV.y * 13.7);
	VERTEX.y += free_edge * (gust * 0.082 + snap * 0.024);
}

void fragment() {
	ALBEDO = texture(canvas_color, UV).rgb;
	NORMAL_MAP = texture(canvas_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.37;
	ROUGHNESS = 0.77;
	BACKLIGHT = vec3(0.33, 0.24, 0.14);
}
