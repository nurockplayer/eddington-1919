shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_tint : source_color;
uniform vec4 recess_tint : source_color;
uniform vec4 worn_tint : source_color;
uniform float metallic_level;
uniform vec2 roughness_range;
uniform float roughness_strength;
uniform bool roughness_grip;
uniform float bench_reflection;
uniform bool smooth_finish;
uniform bool machined_brass;
uniform bool handled_brass;
uniform float iron_chip_height;
uniform vec4 iron_chips[7];
uniform float brass_highlight;
uniform float lobe_variance;
uniform bool draw_tube;
uniform float iron_highlight;
uniform bool rolled_edge;
uniform bool silver_reflection;
uniform bool silver_band;
uniform bool brass_bounce;
uniform bool index_plate;
uniform bool optical_glass;
uniform bool knurled;
uniform bool slotted;
uniform bool turning_marks;
uniform float black_fill;
uniform float detent_glint = 0.0;
uniform float interaction_glint = 0.0;
uniform sampler2D wear_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_scan : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D peel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D engraving : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D knurl_map : filter_linear_mipmap_anisotropic, repeat_enable;

instance uniform vec4 wear_box;
instance uniform vec4 wear_turn = vec4(-1.0);
instance uniform vec4 wear_screw_a;
instance uniform vec4 wear_screw_b;

varying vec3 part_position;
varying vec3 part_normal;
varying vec3 turn_axis;

void vertex() {
	part_position = VERTEX;
	part_normal = NORMAL;
	turn_axis = normalize(MODEL_MATRIX[0].xyz);
}

float wear_pixels(float offset) {
	return offset / max(length(vec2(dFdx(offset), dFdy(offset))), 0.00009);
}

float rim_wear(float offset) {
	return 1.0 - smoothstep(0.46, 1.18, abs(wear_pixels(offset)));
}

float screw_tarnish(vec4 screw) {
	if (machined_brass) {
		vec2 point = part_position.xz;
		vec2 offset = point - screw.xz;
		float radius = length(offset);
		vec2 radial = offset / max(radius, screw.w * 0.5 + 0.00001);
		float meters_per_pixel = length(vec2(dot(radial, dFdx(point)), dot(radial, dFdy(point))));
		float gap = (radius - screw.w) / max(meters_per_pixel, 0.00009);
		return step(0.0001, screw.w) * smoothstep(0.5, 0.95, part_normal.y)
			* (1.0 - smoothstep(0.5, 5.6, gap));
	}
	float gap = wear_pixels(length(part_position - screw.xyz) - screw.w);
	return step(0.0001, screw.w) * smoothstep(-0.8, 0.45, gap) * (1.0 - smoothstep(4.0, 5.6, gap));
}

float iron_chip(vec4 mark, float height, float phase) {
	float extent = length(mark.zw);
	vec2 axis = mark.zw / extent;
	vec2 offset = part_position.xz - mark.xy;
	float along = dot(offset, axis) / extent;
	float across = dot(offset, vec2(-axis.y, axis.x));
	float fray = sin(along * 7.0 + phase) + 0.4 * sin(along * 16.0 - phase);
	float width = 1.19 + 0.21 * fray - 0.48 * abs(along);
	return (1.0 - smoothstep(0.78, 1.0, abs(along)))
		* (1.0 - smoothstep(0.0010, 0.0023, abs(across)))
		* (1.0 - smoothstep(0.28, width, abs(height - 0.24 * fray)));
}

void fragment() {
	vec2 grain_uv = UV2 * 8.0;
	float grain = smooth_finish || silver_band || index_plate ? 0.5 : texture(wear_map, grain_uv).r;
	float polish = clamp(COLOR.g * 0.74 + grain * 0.26, 0.0, 1.0);
	vec3 metal = base_tint.rgb * mix(0.94, 1.06, grain);
	float fill = max(black_fill, 1.0 - texture(engraving, UV).r);
	vec3 micro = texture(peel_normal, grain_uv).rgb;
	float relief = smooth_finish || silver_band || index_plate ? 0.0 : 0.13;
	float rubbed_knurl = 0.0;
	if (knurled) {
		// Each repeat is 2.2 mm across and contains two 1.1 mm diamond rows.
		vec4 knurl = texture(knurl_map, UV2 * (0.12 / 0.0022));
		float grip_face = 1.0 - smoothstep(0.23, 0.82, abs(part_normal.x));
		micro = mix(micro, knurl.rgb, grip_face);
		relief = mix(relief, 0.84, grip_face);
		metal *= mix(1.0, mix(0.48, 1.22, knurl.a), grip_face);
		polish = mix(polish, 1.0, knurl.a * grip_face * 0.50);
		rubbed_knurl = smoothstep(0.65, 0.96, knurl.a) * grip_face;
	}
	if (slotted && part_normal.x > 0.95 && part_position.x > 0.0011) {
		float edge = max(fwidth(part_position.z), 0.00002);
		fill = max(fill, 1.0 - smoothstep(0.00031 - edge, 0.00031 + edge, abs(part_position.z)));
	}
	if (turning_marks) {
		float axis = abs(part_normal.x) > 0.65 ? length(part_position.yz) : part_position.x;
		float grooves = axis * 4600.0;
		float visible = 1.0 - smoothstep(0.15, 0.5, fwidth(grooves));
		polish = clamp(polish + 0.18 * visible * sin(grooves * TAU), 0.0, 1.0);
	}
	if (optical_glass) {
		float glass_wear = texture(wear_map, UV2).r;
		metal = mix(recess_tint.rgb, base_tint.rgb, smoothstep(0.15, 0.67, glass_wear + COLOR.g * 0.32));
		metal = mix(metal, worn_tint.rgb, COLOR.g * smoothstep(0.43, 0.80, glass_wear));
		relief = 0.0;
	}

	ALBEDO = mix(metal, vec3(0.0097, 0.0091, 0.0080), fill);
	METALLIC = metallic_level * (1.0 - fill);
	vec3 shading_normal = normalize(NORMAL);
	vec3 dx = dFdx(shading_normal);
	vec3 dy = dFdy(shading_normal);
	vec2 bump_x = dFdx(micro.xy) * relief;
	vec2 bump_y = dFdy(micro.xy) * relief;
	float normal_variance = min(0.34 * (dot(dx, dx) + dot(dy, dy))
		+ 1.6 * (dot(bump_x, bump_x) + dot(bump_y, bump_y)), 0.23);
	float roughness = mix(mix(roughness_range.y, roughness_range.x, polish), 0.72, fill);
	float scan_roughness = 0.0;
	if (roughness_strength > 0.0) {
		vec2 scan_uv = vec2(dot(part_position, vec3(2.24, 0.0, 0.78)),
			dot(part_position, vec3(-0.54, 1.9, 2.1))) + vec2(0.50, 0.33);
		if (metallic_level > 0.5) {
			scan_uv = vec2(dot(part_position, vec3(3.4, 0.0, 1.65)),
				dot(part_position, vec3(0.0, 3.0, -1.2))) + vec2(0.46, 0.51);
		}
		if (roughness_grip) {
			scan_uv = UV * vec2(0.84, 0.76) + vec2(0.08, 0.12);
		}
		float scan = texture(roughness_scan, scan_uv).r;
		scan_roughness = 0.16 * roughness_strength * smoothstep(0.025, 0.32, scan);
		roughness = min(1.0, roughness + (1.0 - fill) * scan_roughness);
	}
	roughness *= 1.0 - 0.22 * interaction_glint;
	ROUGHNESS = sqrt(sqrt(pow(roughness, 4.0) + normal_variance + lobe_variance));
	NORMAL_MAP = micro;
	NORMAL_MAP_DEPTH = relief;

	vec3 world_normal = mat3(INV_VIEW_MATRIX) * shading_normal;
	vec3 world_view = mat3(INV_VIEW_MATRIX) * VIEW;
	vec3 half_vector = normalize(world_view + vec3(-0.69, 0.62, -0.37));
	float facing = max(dot(world_normal, vec3(-0.31, 0.67, 0.67)), 0.0);
	vec3 reflection_tint = mix(metal * vec3(1.0, 0.83, 0.64), base_tint.rgb,
		0.90 * (1.0 - step(0.2, metallic_level)));
	vec3 reflected = reflection_tint * bench_reflection * (0.14 + 0.57 * facing);
	// The turning direction keeps the reflected strip broad on oblique cylinders.
	float end_on = smoothstep(0.64, 0.91, abs(dot(turn_axis, world_view)))
		* COLOR.b * (1.0 - smoothstep(0.35, 0.75, abs(part_normal.x)));
	vec3 band_direction = normalize(mix(half_vector, world_view, 0.69 * end_on));
	vec3 brass_axis = band_direction - turn_axis * dot(band_direction, turn_axis) * (COLOR.b * 0.85);
	if (draw_tube) {
		// On the oblique draw-tube, reflect the bench fill along the visible wall.
		vec3 fill_direction = world_view + 0.10 * half_vector;
		brass_axis = fill_direction - turn_axis * dot(fill_direction, turn_axis);
	}
	// Broaden the hand-shaped reflection lobes as the scan roughens the finish.
	float spread = 1.0 + 6.0 * scan_roughness;
	float brass_spread = roughness_grip ? spread : 1.0;
	float brass_band = pow(max(dot(world_normal, normalize(brass_axis)), 0.0), 16.0 / brass_spread) / brass_spread;
	reflected += brass_highlight * brass_band * vec3(0.68, 0.44, 0.21) * (0.54 + polish * 0.46);
	float iron_band = pow(max(dot(world_normal, normalize(vec3(-0.22, 0.48, 0.85))), 0.0), 18.0);
	if (rolled_edge) {
		iron_band = pow(1.0 - abs(world_normal.y - 0.48) * 0.66, 8.0 / spread) / spread;
	}
	reflected += iron_highlight * iron_band * mix(0.14, 0.25, grain) * vec3(1.0, 0.95, 0.87);
	if (silver_reflection) {
		reflected = metal * vec3(0.75, 0.78, 0.84) * mix(0.89, 1.0, facing);
	}
	if (machined_brass) {
		vec3 face = abs(normalize(part_normal));
		float edge = 1.0 - max(face.y, max(face.x, face.z));
		float lit = max(dot(world_normal, normalize(vec3(-0.32, 0.72, 0.60))), 0.0);
		reflected = metal * vec3(1.0, 0.69, 0.56) * (0.27 + 0.19 * lit + edge * 0.75);
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
	}
	float cut_floor = 0.0;
	if (silver_band) {
		// The turning axis stretches the lamp reflection along the cylindrical wall.
		vec3 lamp_reflection = world_view + 0.66 * vec3(-0.69, 0.62, -0.37);
		vec3 radial = normalize(lamp_reflection - turn_axis * dot(turn_axis, lamp_reflection));
		float stripe = pow(max(dot(world_normal, radial), 0.0), 65.0);
		float grooves = part_position.x * 1350.0;
		float resolved = 1.0 - smoothstep(0.36, 0.65, fwidth(grooves));
		float grain_relief = 1.0 + 0.10 * resolved * sin(TAU * grooves);
		float shoulder = smoothstep(0.18, 0.49, abs(part_normal.x));
		float end_face = smoothstep(0.78, 0.96, abs(part_normal.x));
		float lip = max(0.0, 1.0 - texture(engraving, UV - vec2(0.00085, -0.003)).r - fill);
		reflected = metal * vec3(0.75, 0.78, 0.84)
			* (0.46 + 0.44 * max(world_normal.y, 0.0) + 4.30 * stripe * grain_relief);
		reflected += (0.39 * shoulder + 0.36 * lip) * (0.38 + 0.62 * max(world_normal.y, 0.0));
		reflected *= 1.0 - 0.87 * end_face;
		if (brass_bounce) {
			reflected *= mix(vec3(1.0), vec3(1.14, 1.035, 0.83), smoothstep(0.90, 0.985, UV.y));
		}
		ALBEDO *= 0.025;
		cut_floor = 0.014 * fill;
	}
	if (index_plate) {
		reflected *= 0.76;
		ALBEDO *= 0.025;
		cut_floor = 0.014 * fill;
	}

	vec3 inset = wear_box.xyz - abs(part_position);
	float bevel_size = wear_box.w;
	float box_rim = 0.0;
	if (bevel_size > 0.0) {
		box_rim = rim_wear(inset.y - 0.34 * bevel_size)
			* (1.0 - smoothstep(bevel_size, 1.35 * bevel_size, min(inset.x, inset.z)));
	}
	if (handled_brass && fill < 1.0) {
		float recess = max(screw_tarnish(wear_screw_a), screw_tarnish(wear_screw_b));
		float rubbed = box_rim;
		if (bevel_size > 0.0) {
			float corner = rim_wear(inset.x - inset.z)
				* (1.0 - smoothstep(bevel_size, 1.4 * bevel_size, max(inset.x, inset.z)));
			rubbed = max(rubbed, corner);
			// The lever arm seats against the pivot here.
			float joint = wear_pixels(part_position.y - wear_turn.x);
			recess = max(recess, smoothstep(-1.5, 0.0, joint) * (1.0 - smoothstep(3.1, 5.5, joint)));
		} else {
			float side = 1.0 - smoothstep(0.24, 0.86, abs(part_normal.x));
			vec2 joint = vec2(wear_pixels(part_position.x - wear_turn.x),
				wear_pixels(part_position.x - wear_turn.y));
			float seam = min(abs(joint.x), abs(joint.y));
			recess = max(recess, side * (1.0 - smoothstep(1.2, 2.8, seam)));
			rubbed = side * max(rim_wear(part_position.x - wear_turn.z),
				rim_wear(part_position.x - wear_turn.w));
		}

		// Broad, overlapping patina patches in the metal's own coordinates.
		float tone = 0.56 * sin(dot(part_position, vec3(123.0, 71.0, -92.0)))
			+ 0.29 * sin(dot(part_position, vec3(-221.0, 168.0, 237.0)) + 1.4)
			+ 0.15 * sin(dot(part_position, vec3(97.0, -354.0, 145.0)) - 2.7);
		float luma = dot(reflected, vec3(0.213, 0.715, 0.072));
		float open = (1.0 - recess) * (1.0 - smoothstep(0.18, 0.48, luma));
		vec3 polish_tint = vec3(1.0, 0.79, 0.50);
		vec3 patina = mix(reflected, vec3(luma), machined_brass ? 0.52 : 0.34) * (machined_brass ? 0.30 : 0.28);
		reflected = mix(reflected, patina, recess * (machined_brass ? 1.0 : 0.95 + 0.05 * tone));
		reflected = max(vec3(0.0), reflected * (1.0 + open * 0.16 * tone)
			+ polish_tint * open * (0.080 * rubbed + 0.011 * rubbed_knurl + 0.006 * tone));
		ALBEDO *= (1.0 - 0.60 * recess) * (1.0 + 0.16 * open * rubbed);
		if (!machined_brass) {
			ROUGHNESS = mix(ROUGHNESS, 0.65, recess * 0.50);
		}
	}
	if (iron_chip_height > 0.0) {
		float height = wear_pixels(part_position.y - iron_chip_height);
		float chip = 0.0;
		for (int i = 0; i < 7; i++) {
			chip = max(chip, iron_chip(iron_chips[i], height, float(i) * 4.1));
		}
		ALBEDO = mix(ALBEDO, vec3(0.095), chip);
		METALLIC = mix(METALLIC, 0.72, chip);
		ROUGHNESS = mix(ROUGHNESS, 0.57, chip);
		reflected = mix(reflected, vec3(0.103, 0.101, 0.098), chip);
	}
	float bevel = 0.36 + 0.64 * (1.0 - abs(dot(NORMAL, VIEW)));
	EMISSION = reflected * (1.0 - fill) + vec3(cut_floor) + detent_glint * polish * vec3(0.12, 0.06, 0.019)
		+ interaction_glint * bevel * polish * vec3(0.28, 0.13, 0.040);
}
