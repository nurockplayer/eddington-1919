@tool
extends RefCounted

# Both profiles run from the low end to the high end. UV2 is sized in metres
# so the cast texture and metal wear have a common scale across the machine.
static func turned(parent: Node3D, label: String, at: Vector3, profile: Array[Vector2],
		finish: Material, segments: int = 64, relief: float = 0.0, touch: float = 0.35,
		lead: float = 0.0, arc: float = TAU) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := profile[0].x
	var end := start
	var strip_radius := 0.0
	for point in profile:
		start = minf(start, point.x)
		end = maxf(end, point.x)
		strip_radius = maxf(strip_radius, point.y)
	var length := end - start
	for row in profile.size():
		var point := profile[row]
		var v := (point.x - start) / length
		var before := profile[maxi(row - 1, 0)]
		var after := profile[mini(row + 1, profile.size() - 1)]
		var tangent := (point - before).normalized() + (after - point).normalized()
		var bevel_wear := 1.0 - absf(tangent.normalized().x) if point.y > 0.0 else 0.0
		for column in segments + 1:
			var u := float(column) / segments
			# The scale datum at u = .55 faces the seated camera at 55 degrees.
			var angle := deg_to_rad(55.0) + arc * (0.55 - u)
			var radial := Vector3(0.0, cos(angle), sin(angle))
			var crest := 0.0
			if lead > 0.0:
				crest = 0.5 + 0.5 * cos(TAU * (point.x / lead + u))

			var vertex := Vector3(point.x, 0.0, 0.0) + radial * (point.y + relief * crest)
			# Light the fine thread with the shaft normals to avoid a specular stripe on every crest.
			var normal := (Vector3(-tangent.y, 0.0, 0.0) + radial * tangent.x).normalized()
			_vertex(surface, vertex, normal, Vector2(u, v),
					Vector2(u * TAU * strip_radius, point.x), Color(bevel_wear, touch + crest * 0.25, 1.0))
	_index(surface, profile.size(), segments)
	return _instance(surface, parent, label, at, finish)


static func cast(parent: Node3D, label: String, at: Vector3, size: Vector3, bevel: float,
		finish: Material, foot_flare: float = 0.0, touch: float = 0.25, face_uv := false, top_taper := 0.0) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := Vector2(size.x, size.z) * 0.5
	var corner := minf(bevel * 2.7, minf(half.x, half.y))
	var shoulder := half - Vector2.ONE * corner
	var heights: Array[float] = [0.0, 0.0, 0.29 * bevel, bevel, size.y - bevel,
			size.y - 0.29 * bevel, size.y, size.y]
	var insets: Array[float] = [bevel, bevel, 0.29 * bevel, 0.0, 0.0, 0.29 * bevel, bevel, bevel]
	var slopes: Array[float] = [-90.0, -90.0, -45.0, 0.0, 0.0, 45.0, 90.0, 90.0]
	const SEGMENTS := 20
	for row in heights.size():
		var y: float = heights[row]
		var slope := deg_to_rad(slopes[row])
		for column in SEGMENTS + 1:
			var quadrant := floori(column / 5.0) % 4
			var theta := PI * (quadrant + float(column % 5) / 4.0) / 2.0
			var radial := Vector2(cos(theta), sin(theta))
			var centre := shoulder * Vector2.from_angle(PI * (quadrant + 0.5) / 2.0).sign()
			var point := centre + radial * (corner - insets[row])
			point.x += signf(centre.x) * lerpf(foot_flare, -top_taper, y / size.y)
			var cap := row == 0 or row == heights.size() - 1
			if cap:
				point = Vector2.ZERO
			var vertex := Vector3(point.x, y - size.y * 0.5, point.y)
			var normal := Vector3(radial.x * cos(slope), sin(slope), radial.y * cos(slope))
			var u := float(column) / SEGMENTS
			# Keep the entire cap planar, right up to its bevel.
			var wear_uv := point if row <= 1 or row >= heights.size() - 2 else Vector2(u * 2.0 * (size.x + size.z), y)
			var edge := 0.0 if cap or row == 3 or row == 4 else 0.85
			var uv := point / Vector2(size.x, size.z) + Vector2(0.5, 0.5) if face_uv else wear_uv
			_vertex(surface, vertex, normal, uv, wear_uv, Color(edge, touch, 0.0))
	_index(surface, heights.size(), SEGMENTS)
	var part := _instance(surface, parent, label, at, finish)
	if finish.resource_name in [&"LacqueredBrass", &"JapannedIron"]:
		part.set_instance_shader_parameter("wear_box", Vector4(half.x, size.y * 0.5, half.y, bevel))
	return part


static func cast_profile(parent: Node3D, label: String, profile: Array[Vector4],
		finish: Material) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 36
	const CORNER := 0.012
	for section in profile:
		var half_size := Vector2(section.y, section.z)
		var slope := deg_to_rad(section.w)
		for column in STEPS + 1:
			var quadrant := floori(column / 9.0) % 4
			var angle := PI * (quadrant + float(column % 9) / 8.0) / 2.0
			var radial := Vector2.from_angle(angle)
			var signs := Vector2.from_angle(PI * (quadrant + 0.5) / 2.0).sign()
			var point := (half_size - Vector2.ONE * CORNER) * signs + radial * CORNER
			if half_size == Vector2.ZERO:
				point = Vector2.ZERO
			var vertex := Vector3(point.x, section.x, point.y)
			var normal := Vector3(radial.x * cos(slope), sin(slope), radial.y * cos(slope))
			var uv := Vector2(float(column) / STEPS * 1.1, section.x)
			var edge := 0.72 if absf(section.w) >= 40 and absf(section.w) < 90 else 0.0
			_vertex(surface, vertex, normal, uv, uv, Color(edge, 0.18, 0))
	_index(surface, profile.size(), STEPS)
	return _instance(surface, parent, label, Vector3.ZERO, finish)


static func swan(parent: Node3D, finish: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS := 40
	const ROWS := 30
	const FOOT := Vector3(0.100, 0.062, -0.080)
	const LOWER := Vector3(0.157, 0.135, -0.088)
	const UPPER := Vector3(0.102, 0.185, -0.064)
	const HEAD := Vector3(0.074, 0.193, -0.051)
	for row in ROWS + 1:
		var t := float(row) / ROWS
		var centre := FOOT.bezier_interpolate(LOWER, UPPER, HEAD, t)
		var axis := FOOT.bezier_derivative(LOWER, UPPER, HEAD, t).normalized()
		var side := axis.cross(Vector3.BACK).normalized()
		var depth := side.cross(axis)
		var width := lerpf(0.0306, 0.0153, t)
		var thickness := width * 0.63
		for column in SEGMENTS + 1:
			var u := float(column) / SEGMENTS
			var angle := TAU * u
			var roundness := Vector2.from_angle(angle)
			# Raise the front shoulder of the outside curve to leave a cast rib.
			var rib_axis := angle - 0.46
			var falloff := maxf(cos(rib_axis), 0.0)
			var rib := 0.95 * thickness * roundness.y * roundness.y * pow(falloff, 28.0)
			var rib_slope := 0.95 * thickness * pow(falloff, 27.0) * roundness.y * (
					2.0 * roundness.x * falloff - 28.0 * roundness.y * sin(rib_axis))
			var tangent := -side * (roundness.y * width) + depth * (roundness.x * thickness + rib_slope)
			var normal := axis.cross(tangent).normalized()
			var point := centre + side * (roundness.x * width) + depth * (roundness.y * thickness + rib)
			var uv := Vector2(u * 0.12, t * 0.16)
			_vertex(surface, point, normal, uv, uv, Color(0, 0.26, 0))
	_index(surface, ROWS + 1, SEGMENTS)
	var arm := _instance(surface, parent, "Column", Vector3.ZERO, finish)
	arm.set_instance_shader_parameter("iron_rib", true)


static func _vertex(surface: SurfaceTool, point: Vector3, normal: Vector3,
		uv: Vector2, wear_uv: Vector2, wear: Color) -> void:
	surface.set_color(wear)
	surface.set_normal(normal)
	surface.set_uv(uv)
	surface.set_uv2(wear_uv / 0.12)
	surface.add_vertex(point)


static func _index(surface: SurfaceTool, rows: int, segments: int) -> void:
	var stride := segments + 1
	for row in rows - 1:
		for column in segments:
			var p := row * stride + column
			for index in [p, p + 1, p + stride, p + 1, p + stride + 1, p + stride]:
				surface.add_index(index)


static func _instance(surface: SurfaceTool, parent: Node3D, label: String,
		at: Vector3, finish: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	surface.generate_tangents()
	part.mesh = surface.commit()
	part.material_override = finish
	part.position = at
	parent.add_child(part, true)
	return part
