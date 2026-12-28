extends RefCounted

const JANUARY := preload("january_sky.tres")
const FEBRUARY := preload("february_sky.tres")
const MOON := Vector2(59.8, 198.9)
const RADIUS := 120.0
const HYADES_V := [20205, 20455, 20648, 20885, 20889, 20894]


static func direction(alt_az: Vector2) -> Vector3:
	var azimuth := deg_to_rad(alt_az.y)
	var altitude := deg_to_rad(alt_az.x)
	return Vector3(sin(azimuth) * cos(altitude), sin(altitude), -cos(azimuth) * cos(altitude))


static func environment(moonlit: bool) -> Environment:
	var catalog := FEBRUARY if moonlit else JANUARY
	var material := ShaderMaterial.new()
	material.shader = preload("night.gdshader")
	material.set_shader_parameter("galactic_pole", direction(catalog.get_meta("galactic_pole")))
	material.set_shader_parameter("moon", direction(MOON))
	material.set_shader_parameter("moonlit", moonlit)
	var sky := Sky.new()
	sky.sky_material = material
	var result := Environment.new()
	result.sky = sky
	result.background_mode = Environment.BG_SKY
	# The ambient term represents weak scattering of the same light admitted by the slit.
	result.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	result.ambient_light_color = Color(0.48, 0.63, 0.85)
	result.ambient_light_sky_contribution = 0.0
	result.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	return result


static func star_field(moonlit: bool) -> MeshInstance3D:
	var catalog := FEBRUARY if moonlit else JANUARY
	var rows: PackedFloat32Array = catalog.get_meta("stars")
	var ids := PackedInt32Array()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for offset in range(0, rows.size(), 5):
		var id := int(rows[offset])
		var magnitude := rows[offset + 3]
		if magnitude > 6.5:
			continue
		ids.append(id)
		var ray := direction(Vector2(rows[offset + 1], rows[offset + 2]))
		var center := ray * RADIUS
		var temperature := clampf((rows[offset + 4] + 0.2) / 1.9, 0.0, 1.0)
		var tint := Color(0.84, 0.92, 1).lerp(Color(1, 0.90, 0.78), temperature)
		var peak := clampf(0.16 * pow(2.8, 5.0 - magnitude), 0.0, 3.5)
		var core := lerpf(3.5, 1.75, smoothstep(3.6, 4.0, magnitude))
		core = lerpf(core, 1.0, smoothstep(5.0, 6.5, magnitude))
		if id in HYADES_V:
			peak = lerpf(3.1, 1.55, clampf(inverse_lerp(3.4, 4.3, magnitude), 0.0, 1.0))
		if id == 21421:
			tint = Color(1, 0.31, 0.115)
			core = 6.0
			peak = 5.5
		var points := [center, center, center, center]
		if moonlit:
			var size := clampf(0.086 - magnitude * 0.009, 0.025, 0.09)
			var extent := RADIUS * tan(deg_to_rad(size))
			var right := ray.cross(Vector3.UP).normalized() * extent
			var up := right.normalized().cross(ray) * extent
			var intensity := clampf(pow(10.0, -0.24 * magnitude), 0.015, 1.0)
			tint = Color(0.70, 0.82, 1.0).lerp(Color(1.0, 0.66, 0.40), temperature)
			tint *= intensity * (0.36 + 0.64 * smoothstep(0.04, 0.6, intensity))
			points = [center - right - up, center + right - up, center + right + up, center - right + up]
		var uvs := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
		for index in [0, 1, 2, 0, 2, 3]:
			surface.set_color(tint)
			surface.set_uv2(Vector2(core, peak))
			surface.set_uv(uvs[index])
			surface.add_vertex(points[index])
	var material := ShaderMaterial.new()
	material.shader = preload("star.gdshader")
	material.set_shader_parameter("moonlit", moonlit)
	var field := MeshInstance3D.new()
	field.name = "StarField"
	field.mesh = surface.commit()
	field.material_override = material
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.set_meta("hip_ids", ids)
	return field
