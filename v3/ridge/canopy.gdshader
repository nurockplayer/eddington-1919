shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float seconds;
varying float lightness;
void vertex() {
	// Alpha stores flexibility, with the petiole pinned to the branch.
	vec3 site = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	float gust = sin(seconds*1.27 + site.z*0.42 + site.x*0.31);
	float ripple = sin(site.y*3.1 + seconds*3.2 + site.x*2.8);
	float flex = COLOR.a;
	VERTEX += flex * vec3(0.068*gust + 0.016*ripple,0.029*ripple,0.039*gust);
	lightness = 0.84 + 0.18*flex + 0.14*sin(dot(site,vec3(0.76,1.2,0.51)));
}
void fragment() {
	vec3 texel = texture(leaf,UV).rgb;
	vec3 colour = texel*COLOR.rgb*lightness;
	// The undersides pick up blue light from the open bay. Thin margins
	// transmit warm light under the canopy.
	ALBEDO = colour*vec3(1.22,1.03,1.12);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = colour*vec3(0.9,0.67,0.27);
	ROUGHNESS = 0.51 + 0.19*texel.g;
	SPECULAR = 0.19;
}
