shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float seconds;
uniform bool river = false;
varying vec2 flow;
varying float froth;
varying float vertical;
varying vec2 ribbon;

void vertex() {
	// UV.y measures flight time, so a broken crest accelerates as it falls.
	// UV.x stays with a filament from the lip to the impact.
	flow = UV;
	ribbon = COLOR.ba;
	froth = COLOR.r;
	vertical = COLOR.g;
	if (river) {
		flow = vec2(VERTEX.x*0.26, -VERTEX.z*0.29);
		froth = 0.0;
		vertical = 0.0;
	} else {
		float wave = sin(4.3*UV.x + 2.4*UV.y - 3.1*seconds);
		float curl = sin(14.7*UV.x + 13.0*UV.y - 12.0*seconds);
		VERTEX.x += (0.038*wave + 0.024*curl)*vertical;
		VERTEX.y += (0.024*wave + 0.015*curl)*(1.0-vertical);
		VERTEX.z += 0.031*wave + 0.017*curl;
	}
}
void fragment() {
	float t = seconds * (river ? 0.29 : 1.0);
	vec2 run = vec2(flow.x,flow.y-t);
	float braid = texture(weather,run*vec2(0.53,0.69)).r;
	float strand = texture(weather,run*vec2(1.7,0.64)+vec2(0.16*braid,-0.11*t)).r;
	float flicker = texture(weather,run*vec2(4.7,1.91)+vec2(0.34*strand,0.17*t)).r;
	float air = 0.53*braid + 0.34*strand + 0.27*flicker;
	// Aeration grows downstream. Keep the throat solid and break the
	// outer filaments into moving streaks instead of straight white lines.
	float edge = abs(2.0*ribbon.x-1.0);
	float tear = smoothstep(0.06,0.76,ribbon.y)*vertical;
	float turbulence = texture(weather,run*vec2(3.8,3.1)+vec2(0.13*braid,t*0.29)).r;
	if (air+0.33*turbulence < tear*(0.31+0.45*edge)) {
		discard;
	}
	float bubbles = smoothstep(0.54,0.87,air+0.24*froth+0.19*(turbulence-0.5));
	if (river) { bubbles *= 0.17; }
	vec3 clear = mix(vec3(0.012,0.083,0.085),vec3(0.11,0.36,0.34),braid);
	vec3 foam = mix(vec3(0.29,0.55,0.6),vec3(0.86,0.97,0.98),flicker);
	ALBEDO = mix(clear,foam,bubbles);
	EMISSION = foam*(0.047+0.14*bubbles+0.09*froth);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(n + vec3(0.72*(strand-0.5),0.53*(braid-0.37),0.85*(flicker-0.5)));
	ROUGHNESS = mix(0.19,0.55,bubbles);
	SPECULAR = 0.43;
}
