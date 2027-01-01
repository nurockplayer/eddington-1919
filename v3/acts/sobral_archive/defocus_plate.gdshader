shader_type spatial;
render_mode unshaded, cull_disabled;

uniform bool astrograph = false;
uniform bool july = false;

// Relative positions (50 arcminute units) and photographic magnitudes,
// adapted from Table I of Dyson, Eddington & Davidson (1920), stars 2–13.
// No. 1 was lost in the corona. The field and displacements are illustrative.
const vec3 FIELD[12] = {
	vec3(1.079, -0.328, 5.8), vec3(0.348, 0.360, 5.5),
	vec3(0.334, 0.472, 4.5), vec3(-0.160, -1.107, 6.0),
	vec3(0.587, 1.099, 4.5), vec3(-0.707, -0.864, 7.0),
	vec3(-0.727, -1.040, 7.0), vec3(-0.483, -1.303, 7.0),
	vec3(0.860, 1.321, 5.5), vec3(-0.261, -0.160, 5.5),
	vec3(-1.311, -0.918, 5.5), vec3(0.089, 1.007, 8.0)
};

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 plate = UV - 0.5;
	float radius = length(plate);
	if (radius > 0.479) {
		discard;
	}

	float density = 0.0;
	for (int i = 0; i < 12; i++) {
		// Four-inch field: report §16, stars 2, 3, 4, 5, 6, 10 and 11.
		if (astrograph || i <= 4 || i == 8 || i == 9) {
			vec2 star = FIELD[i].xy;
			float strength = 1.0 - 0.115 * (FIELD[i].z - 4.5);
			if (!july) {
				// Exaggerated outward displacement for the blink comparison.
				star += star * (0.056 / max(dot(star, star), 0.27));
			}
			vec2 crop_center = astrograph ? vec2(0.0) : vec2(0.32, 0.10);
			vec2 offset = plate - (star - crop_center) * vec2(0.213, -0.213);
			if (astrograph && !july) {
				// A shared tilted axis and varying ellipticity model astigmatism.
				vec2 ellipse = mat2(vec2(0.866, 0.5), vec2(-0.5, 0.866)) * offset;
				ellipse /= vec2(0.018 + 0.005 * strength, 0.008 + 0.003 * strength);
				density += (0.68 * strength + 0.2) * exp(-dot(ellipse, ellipse));
			} else {
				vec2 core = offset / max(0.0038 + 0.0027 * strength, length(fwidth(plate)));
				density += strength * exp(-dot(core, core));
			}
		}
	}

	float edge = smoothstep(0.34, 0.48, radius);
	float emulsion = (grain(floor(UV * 430.0)) - 0.5) * 0.036;
	float transmission = clamp(0.87 + emulsion - 0.45 * edge - density, 0.08, 0.90);
	float field_stop = 1.0 - smoothstep(0.465, 0.479, radius);
	ALBEDO = mix(vec3(0.055, 0.071, 0.073), vec3(0.80, 0.89, 0.86) * transmission, field_stop);
}
