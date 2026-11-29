shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, fog_disabled;

// Object-anchored ruling; ground and path share world coordinates.
uniform int swatch = 0;
uniform vec3 stock : source_color = vec3(0.937255, 0.901961, 0.823529);
uniform vec3 paper : source_color = vec3(0.937255, 0.901961, 0.823529);
uniform vec3 ink : source_color = vec3(0.133333, 0.109804, 0.094118);
uniform bool earth = false;
uniform bool trodden = false;
uniform vec3 daylight_stock : source_color = vec3(0.937255, 0.901961, 0.823529);
uniform float daylight_pitch = 0.0;
instance uniform float sundy_daylight = 0.0;

varying vec3 origin;
varying vec3 axis;
varying vec3 to_middle;
varying vec3 to_light;

void vertex() {
	origin = earth ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX;
	axis = NORMAL;
}

float line_mark(float phase, float along, float duty, float pixel) {
	float line_id = floor(phase + 0.5);
	float seed = fract(sin(line_id * 127.1) * 43758.5453);
	phase += 0.025 * sin(along * 0.17 + seed * 6.283185);
	float from_centre = abs(fract(phase + 0.5) - 0.5);
	return 1.0 - smoothstep(duty * 0.5 - pixel * 0.5, duty * 0.5 + pixel * 0.5, from_centre);
}

float stroke(float phase, float along, float duty, float viewport_height) {
	float pixel = max(length(vec2(dFdx(phase), dFdy(phase))), 0.0001);
	float pitch_px = 1080.0 / (pixel * viewport_height);
	// Blend anchored powers of two: visible near-camera pitches stay 6–16 px.
	float level = max(0.0, floor(log2(max(pitch_px / 8.0, 1.0))));
	float frequency = exp2(level);
	float blend = smoothstep(12.0, 16.0, pitch_px / frequency);
	float line = mix(line_mark(phase * frequency, along * frequency, duty, pixel * frequency),
		line_mark(phase * frequency * 2.0, along * frequency * 2.0, duty, pixel * frequency * 2.0), blend);
	float resolved = smoothstep(4.0, 6.0, pitch_px);
	return mix(duty, line, resolved);
}

float ground_seed(vec2 cell) {
	return fract(52.9829189 * fract(dot(cell, vec2(0.06711056, 0.00583715))));
}

float stock_line(float phase, float along, float duty) {
	float pixel = max(fwidth(phase), 0.001);
	return mix(line_mark(phase, along, duty, pixel), duty, smoothstep(0.25, 0.85, pixel));
}

void fragment() {
	// Tag this opaque print in the existing normal/roughness buffer (17/127).
	// The compositor uses its colour directly, adding the edge and paper grain.
	ROUGHNESS = 17.0 / 127.0;
	ALBEDO = vec3(1.0);
	vec3 n = normalize(axis);
	vec3 stock_colour = mix(stock, daylight_stock, sundy_daylight);
	bool packed_earth = trodden;
	if (trodden && UV.x < 0.99) {
		float edge = ground_seed(floor(origin.xz * vec2(12.3, 9.7)));
		packed_earth = edge <= UV.x * UV.x;
		if (!packed_earth) {
			stock_colour = paper;
		}
	}
	vec3 lit = stock_colour;
	vec3 middle = stock_colour;
	vec3 shadow = stock_colour;
	if (packed_earth) {
		// Stipple breaks the shoulder into the surrounding paper. The marks
		// stay on the ground as the camera moves, even in the shelter shadow.
		vec2 print_cell = vec2(dot(origin.xz, vec2(0.74, -0.67)) * 9.4,
			dot(origin.xz, vec2(0.67, 0.74)) * 3.8);
		float seed = ground_seed(floor(print_cell));
		vec2 centre = vec2(mix(0.19, 0.81, seed), mix(0.24, 0.76, fract(seed * 73.19)));
		vec2 offset = fract(print_cell) - centre;
		offset.x += offset.y * (seed - 0.49) * 0.52;
		float footprint = max(length(dFdx(origin.xz)), length(dFdy(origin.xz))) * 8.1;
		float resolved = 1.0 - smoothstep(0.30, 1.1, footprint);
		vec2 radius = vec2(mix(0.055, 0.20, seed),
			mix(0.035, 0.34, fract(seed * 9.75)));
		float shape = length(offset / radius);
		float mark = (1.0 - smoothstep(0.65, 1.14, shape)) * resolved;
		float packed = 0.43 + 0.26 * sin(origin.x * 2.8 + origin.z * 2.1)
			* sin(origin.z * 4.7 - origin.x * 1.2);
		vec3 clay = mix(stock_colour, paper, packed);
		lit = mix(clay, ink, mark * (0.18 + seed * 0.32));
		middle = mix(clay, ink, 0.10 + mark * 0.53);
		shadow = mix(clay, ink, 0.48 + mark * 0.31);
	} else if (swatch == 3 || swatch == 4) {
		float facing = abs(dot(normalize(NORMAL), VIEW));
		float rim = 1.0 - smoothstep(0.14, swatch == 4 ? 0.55 : 0.31, facing);
		float highlight = smoothstep(0.92, 0.99, facing);
		vec3 sheen = swatch == 4 ? stock_colour : paper;
		shadow = mix(ink, sheen, rim);
		middle = shadow;
		lit = mix(shadow, sheen, highlight);
	} else if (swatch >= 6 && (swatch != 10 || n.y < -0.7)) {
		float grain;
		float seams = 0.0;
		float cross_grain;
		if (swatch == 6) {
			float side = abs(n.x) > abs(n.z) ? origin.z : origin.x;
			float across = abs(n.y) > 0.7 ? origin.z : origin.y;
			float along = abs(n.y) > 0.7 ? origin.x : side;
			float bend = 0.18 * sin(along * 7.0 + across * 20.0);
			grain = stock_line(across / 0.019 + bend, along * 43.0, 0.19);
			cross_grain = stock_line(across / 0.012 - bend, along * 61.0, 0.13);
			if (abs(n.y) > 0.7) {
				seams = stock_line(across / 0.15 + 0.5, along * 8.0, 0.055);
			} else {
				stock_colour = mix(stock_colour, ink, 0.22);
				seams = stock_line((origin.y - 0.019) / 0.09, along * 8.0, 0.06);
			}
		} else if (swatch == 10) {
			// The canvas spans front (+Z) to rear (−Z); rule along its slope.
			stock_colour = mix(stock_colour, ink, 0.30 * smoothstep(-3.5, 3.5, -origin.z));
			grain = stock_line(origin.x / 0.09, origin.z * 10.0, 0.20);
			cross_grain = stock_line(origin.x / 0.045 + 0.5, origin.z * 14.0, 0.14);
			seams = stock_line(origin.x / 0.43, origin.z * 8.0, 0.035);
		} else {
			float phase;
			if (swatch == 7) {
				float side = abs(n.x) > abs(n.z) ? origin.z : origin.x;
				phase = side / 0.012;
			} else {
				vec2 radial = origin.xz;
				if (swatch == 8) {
					// The four posts share a single mesh at the shelter origin.
					radial -= sign(radial) * vec2(2.3, 3.15);
				}
				float angle = atan(radial.y, radial.x);
				phase = angle * (swatch == 8 ? 3.819719 : 5.092958);
				if (swatch == 9) {
					float height = origin.y / 0.155 + 0.17 * sin(origin.y * 8.0);
					seams = stock_line(height + 0.12 * sin(angle * 3.0 + height),
						0.0, 0.16);
				}
			}
			float bend = 0.13 * sin(origin.y * 8.0 + sin(phase * 1.570796));
			grain = stock_line(phase + bend, origin.y * 28.0, 0.16);
			cross_grain = stock_line(phase * 2.0 + 0.5 - bend, origin.y * 34.0, 0.12);
		}
		lit = mix(stock_colour, ink, 0.42 * grain + 0.41 * seams);
		middle = mix(stock_colour, ink, 0.14 + 0.47 * grain + 0.34 * seams);
		shadow = mix(stock_colour, ink, 0.33 + 0.29 * grain + 0.18 * cross_grain + 0.17 * seams);
	} else {
		vec2 across_along;
		float pitch;
		if (earth) {
			across_along = vec2(dot(origin.xz, vec2(0.94, 0.342)), origin.z);
			pitch = 0.20;
		} else if (swatch == 2 || swatch == 10) {
			across_along = origin.xz;
			pitch = 0.13;
		} else {
			float side = abs(n.x) > abs(n.z) ? origin.z : origin.x;
			across_along = abs(n.y) > 0.7 ? origin.zx : vec2(origin.y, side);
			pitch = swatch == 1 ? 0.026 : 0.045;
		}
		float daylight_ruling = daylight_pitch > 0.0 ? sundy_daylight : 0.0;
		pitch = mix(pitch, daylight_pitch, daylight_ruling);
		float across = across_along.x / pitch;
		float along = across_along.y / pitch;
		float first = stroke(across, along, 0.12, VIEWPORT_SIZE.y);
		float extra = 0.0;
		if (swatch == 1) {
			extra = stroke(across * 0.94 + along * 0.342, along, 0.10, VIEWPORT_SIZE.y);
		}
		middle = mix(stock_colour, ink, 0.08 + 0.67 * first);
		shadow = mix(middle, ink, 0.52 + 0.22 * extra);
		float lit_ruling = mix(swatch == 1 ? 0.18 : 0.0, 0.32, daylight_ruling);
		if (swatch == 5) {
			lit_ruling = 0.34;
		}
		lit = mix(stock_colour, ink, lit_ruling * first);
		if (swatch == 5) {
			float facing = abs(dot(normalize(NORMAL), VIEW));
			float glint = 1.0 - step(0.055, abs(facing - 0.64));
			lit = mix(lit, mix(stock_colour, paper, 0.24), glint);
		}
	}
	EMISSION = shadow;
	to_middle = middle - shadow;
	to_light = lit - middle;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float key = ATTENUATION * max(0.0, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += to_middle * smoothstep(0.01, 0.16, key)
			+ to_light * smoothstep(0.18, 0.44, key);
	}
}
