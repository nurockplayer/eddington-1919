shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float seconds;
void vertex(){
	float gust = sin(seconds*1.49+VERTEX.z*0.39+VERTEX.x*0.31);
	float ripple = sin(VERTEX.y*4.0+seconds*3.2+VERTEX.x*2.8);
	VERTEX.x += gust*0.065+0.025*ripple;
	VERTEX.z += gust*0.062;
}
void fragment(){
	vec3 colour = texture(leaf, UV).rgb * COLOR.rgb;
	ALBEDO = colour;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = colour*0.37;
	ROUGHNESS = 0.41;
	SPECULAR = 0.3;
}
