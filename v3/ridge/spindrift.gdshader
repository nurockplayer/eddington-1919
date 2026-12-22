shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float seconds;
varying float fade;
varying float salt;
varying float haze;

void vertex() {
	// The same four vertices stay together throughout a droplet's flight.
	salt = COLOR.r;
	bool veil = COLOR.b>0.3 && COLOR.b<0.7;
	haze = step(0.3,COLOR.b);
	float age = fract(seconds*mix(1.35+salt,0.44+0.19*salt,haze) + COLOR.g);
	float radius = mix(0.008+0.025*salt,(0.27+0.57*salt)*(0.4+age),haze);
	vec3 center = VERTEX + vec3(-age*(0.34+0.81*salt),
		mix(4.0*age*(1.0-age)*(0.24+0.78*salt),age*1.16,haze),
		age*(COLOR.g-0.5)*1.29);
	if (veil) {
		age = fract(seconds*(0.83+salt*0.55)+COLOR.g);
		center = VERTEX + vec3(-0.32*age,-1.9*age,(COLOR.g-0.5)*age*0.69);
		radius = (0.09+0.14*salt)*(1.0+age);
	}
	vec4 view = MODELVIEW_MATRIX * vec4(center,1.0);
	vec2 offset = (UV*2.0-1.0)*radius;
	offset.y *= veil ? 2.14 : mix(1.95,0.94,haze);
	view.xy += offset;
	POSITION = PROJECTION_MATRIX * view;
	fade = smoothstep(0.0,0.17,age)*(1.0-smoothstep(0.46,1.0,age));
}
void fragment() {
	float r = length(UV*2.0-1.0);
	float vapor = texture(weather,UV*0.44+vec2(salt,seconds*0.089)).r;
	float soft = 1.0-smoothstep(0.04,1.0,r);
	ALBEDO = mix(vec3(1.08,1.24,1.25),vec3(0.65,0.92,0.94),haze);
	ALPHA = fade*soft*mix(0.91,0.37*vapor,haze);
}
