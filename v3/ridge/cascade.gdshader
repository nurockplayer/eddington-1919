shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform float seconds;
varying vec3 local;

void vertex(){
	local = VERTEX;
	float sweep = 1.6 * VERTEX.x + 3.1 * VERTEX.y + seconds * 7.0;
	VERTEX.y += 0.046*sin(sweep + VERTEX.z*4.0);
	VERTEX.x += 0.052*cos(sweep + VERTEX.z*7.0);
}
void fragment(){
	vec2 stream = vec2(local.z*0.72, (local.x+local.y)*0.23 + seconds*0.85);
	float lace = texture(noise_map,stream).g;
	float bubbles = texture(noise_map,stream*vec2(2.7,1.5)+vec2(0.41,seconds*0.3)).r;
	float aeration = 1.0-smoothstep(0.0,0.98,abs(local.x+1.45));
	float crest = smoothstep(0.41,0.75,lace+0.52*bubbles+0.15*aeration);
	vec3 dark = vec3(0.018,0.114,0.122);
	vec3 sea = vec3(0.122,0.36,0.39);
	vec3 foam = vec3(0.79,0.92,0.96);
	ALBEDO = mix(mix(dark,sea,lace),foam,crest);
	NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL)+vec3((bubbles-0.35)*0.61,0.2,(lace-0.3)*0.57));
	ROUGHNESS = 0.21 + 0.5*crest;
	SPECULAR = 0.54;
}
