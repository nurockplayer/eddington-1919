shader_type sky;
render_mode disable_fog;

uniform bool cosmic = false;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i), hash21(i+vec2(1.0,0.0)), w.x),
			mix(hash21(i+vec2(0.0,1.0)), hash21(i+1.0), w.x), w.y);
}

float cloud(vec2 p) {
	return 0.53*noise2(p) + 0.26*noise2(p*2.17) + 0.13*noise2(p*4.67)
		 + 0.06*noise2(p*9.41) + 0.025*noise2(p*21.31);
}

vec3 stars(vec2 uv, vec2 grid, float threshold) {
	vec2 p = uv * grid;
	vec2 i = floor(p);
	float seed = hash21(i);
	vec2 center = vec2(hash21(i+26.1), hash21(i-37.8)) * 0.52 + 0.24;
	float d = length(fract(p) - center);
	float disk = exp(-d*d*620.0);
	float glare = exp(-d*13.0);
	float shine = smoothstep(threshold, 1.0, seed);
	return mix(vec3(0.44, 0.68, 1.0), vec3(1.0, 0.65, 0.41), hash21(i+4.3))
		 * shine * (2.9*disk + 0.14*glare);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec2 uv = vec2(atan(dir.x, -dir.z) * 0.15915494 + 0.5, asin(dir.y) * 0.31830989 + 0.5);
	float haze = exp(-max(dir.y, 0.0) * 2.8);
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(vec3(0.027, 0.048, 0.088), vec3(0.22, 0.27, 0.36), haze);
	} else if (!cosmic) {
		float billows = cloud(uv * vec2(28.0, 13.0) + vec2(8.0, 18.0));
		float drift = smoothstep(0.19, 0.82, billows) * 0.78;
		COLOR = mix(vec3(0.021, 0.037, 0.078), vec3(0.19, 0.245, 0.38), drift);
		COLOR += vec3(0.17, 0.107, 0.067) * haze * (0.58 + 0.34 * drift);
	} else {
		vec3 target = normalize(vec3(0.055, 0.748, -0.661));
		vec3 u = normalize(cross(vec3(0.0,1.0,0.0), target));
		vec3 v = cross(target, u);
		vec2 p = vec2(dot(dir,u), dot(dir,v)) / max(dot(dir,target), 0.08);
		p = mat2(vec2(0.93,0.37),vec2(-0.37,0.93))*p;
		vec2 ellipse = p / vec2(1.06, 0.84);
		float angle = atan(ellipse.y, ellipse.x);
		float radius = length(ellipse);
		float shape = 0.205 + 0.009*sin(2.0*angle + 0.9) + 0.006*cos(3.0*angle - 0.8);
		float dist = radius - shape;
		float blue = exp(-abs(dist + 0.013) * 52.0);
		float hot = exp(-abs(dist) * 148.0);
		float wire = exp(-abs(dist - 0.006*cos(angle*6.0)) * 340.0);
		vec2 along = vec2(cos(angle),sin(angle));
		float split = cloud(along*12.2 + vec2(dist*130.0,10.0));
		float arcs = 0.19 + 0.81 * pow(0.5 + 0.5*cos(angle*2.0-0.6), 3.0);
		float trails = cloud(p*vec2(10.0,22.0)+vec2(2.0,7.0));
		float nebula = pow(trails,3.5) * exp(-1.7*abs(p.y-0.4*p.x));
		vec3 ring = vec3(0.12,0.34,1.1) * blue * split;
		ring += hot * vec3(2.8,1.16,0.45) * arcs * (0.4 + split);
		ring += wire * vec3(2.3,1.86,1.44) * arcs * split;
		float galaxy = exp(-length(p*vec2(1.1,3.1)) * 81.0);
		COLOR = vec3(0.006,0.008,0.024) + (vec3(0.23,0.09,0.38) + vec3(0.05,0.16,0.23)*trails) * nebula;
		COLOR += stars(uv, vec2(850.0,425.0), 0.66) + stars(uv, vec2(350.0,175.0), 0.93);
		COLOR += (ring + galaxy*vec3(0.93,0.57,0.30)) * smoothstep(0.0,0.5,dot(dir,target));
	}
}
