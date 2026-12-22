shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
varying vec3 site;
varying vec3 slope;

void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	slope = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	// The strata continue through adjacent blocks. Blend projections at the
	// bevels so the same fracture keeps its scale on a 20 cm and a 10 m rock.
	vec3 face = normalize(slope);
	vec3 w = pow(abs(face),vec3(5.0));
	w /= max(0.001,dot(w,vec3(1.0)));
	vec2 patch_uv = vec2(site.z + 0.61*site.x,site.y-0.3*site.x);
	float field = texture(weather,patch_uv*0.083).r;
	vec3 bed = site*vec3(0.292,0.355,0.292);
	bed.y += 0.033*site.z + 0.042*site.x + 0.22*field;
	vec3 col = texture(stone,vec2(bed.z,-bed.y)).rgb*w.x
		+ texture(stone,bed.xz).rgb*w.y
		+ texture(stone,vec2(-bed.x,-bed.y)).rgb*w.z;
	float pit = texture(weather,patch_uv*0.74).r;
	float rain = texture(weather,patch_uv*vec2(0.36,0.054)).r;
	float damp = smoothstep(0.36,0.64,rain - 0.12*face.y);
	float moss = smoothstep(0.49,0.69,field + 0.18*face.y + 0.46*(pit-0.5));
	float grain = dot(col,vec3(0.27,0.58,0.15));
	vec3 loam = mix(vec3(0.022,0.061,0.014),vec3(0.21,0.28,0.044),smoothstep(0.32,0.78,pit));
	col = mix(col*mix(vec3(0.75,0.92,0.93),vec3(1.27,1.09,0.93),field),
		loam*(0.45+3.0*grain),0.84*moss);
	ALBEDO = col * (0.88+0.45*pit) * (1.0-0.28*damp) * COLOR.rgb;
	// Screen derivatives of the actual fracture pattern, in metres.
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 u = cross(dy,n);
	vec3 v = cross(n,dx);
	float det = dot(dx,u);
	float height = 0.032*grain + 0.009*pit;
	vec3 relief = dFdx(height)*u + dFdy(height)*v;
	NORMAL = normalize(n - sign(det)*relief/max(abs(det),0.0000001));
	ROUGHNESS = mix(mix(0.69,0.29,damp),0.89,moss);
	SPECULAR = mix(0.24,0.42,damp)*(1.0-0.54*moss);
}
