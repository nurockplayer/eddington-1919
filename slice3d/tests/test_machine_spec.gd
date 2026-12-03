extends SceneTree

const COMPARATOR := preload("res://slice3d/scenes/comparator.tscn")
const FINISHES := {
	&"JapannedIron": [Color8(28, 28, 27), Vector2(0.30, 0.45)],
	&"LacqueredBrass": [Color8(190, 150, 85), Vector2(0.30, 0.55)],
	&"SilveredScale": [Color8(208, 206, 196), Vector2(0.50, 0.65)],
	&"BrightSteel": [Color8(150, 152, 155), Vector2(0.25, 0.40)],
}
const DRUM_RINGS := ["TurnCounter", "Vernier", "Drum/ScaleBand", "Drum/DiamondGrip", "Drum/EndCap"]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var machine := COMPARATOR.instantiate() as Node3D
	root.add_child(machine)
	for label in ("Plinth Web Deck Foot Way Pedestal Column Head Objective Tube FieldStop Lens "
			+ "Slide ScrewNut CrossSlide PlateWay CatchingEdge Screw ScrewThread Bearing "
			+ "BearingFoot TurnCounter Vernier ScaleBand DiamondGrip EndCap DetentBlock Pivot Arm ThumbRest").split(" "):
		_check(machine.find_child(label, true, false) != null, label + " exists")
	for label in ["Plinth", "Web", "Deck", "Foot", "Pedestal", "Column", "Head", "ThumbRest"]:
		var part := machine.find_child(label, true, false)
		if part != null:
			var meshes := part.find_children("*", "MeshInstance3D", true, false)
			if part is MeshInstance3D:
				meshes.push_front(part)
			_check(not meshes.is_empty(), label + " has geometry")
			for mesh in meshes:
				_check(not mesh.mesh is BoxMesh, str(mesh.name) + " is formed without BoxMesh")

	for label in ["Objective", "Tube", "ThumbRest", "Screw", "ScrewThread"]:
		_check_round(machine.find_child(label, true, false), 32)

	var previous_end := -INF
	var axis := machine.get_node("Drum") as Node3D
	for path in DRUM_RINGS:
		var ring := machine.get_node_or_null(path) as MeshInstance3D
		_check_round(ring, 64)
		if ring == null:
			continue
		_check(ring.global_basis.x.normalized().is_equal_approx(axis.global_basis.x.normalized())
				and Vector2(ring.global_position.y, ring.global_position.z).is_equal_approx(
					Vector2(axis.global_position.y, axis.global_position.z)),
				path + " is coaxial with the drum")
		var bounds := ring.get_aabb()
		var start := ring.global_position.x + bounds.position.x
		_check(start - previous_end <= 0.0005001 or previous_end == -INF, path + " meets its neighbour")
		previous_end = ring.global_position.x + bounds.end.x

	var screws := 0
	var grip := machine.get_node("Drum/DiamondGrip") as MeshInstance3D
	var grip_finish := grip.material_override as ShaderMaterial
	grip_finish.set_shader_parameter("interaction_glint", 1.0)
	for mesh: MeshInstance3D in machine.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh is ArrayMesh:
			_check_mesh_coordinates(mesh)
		_check_finish(mesh)
		var finish := mesh.material_override as ShaderMaterial
		if mesh != grip and finish.shader == grip_finish.shader:
			_check(finish.get_shader_parameter("interaction_glint") != 1.0,
					str(mesh.name) + " stays unlit when the drum glints")
		if finish != null and finish.get_shader_parameter("slotted"):
			_check(finish.resource_name == &"BrightSteel", str(mesh.name) + " is steel")
			_check_round(mesh, 32)
			screws += 1
	_check(screws >= 12, "at least 12 slotted screw heads (found %d)" % screws)
	var catch := machine.find_child("CatchingEdge", true, false)
	_check(catch != null and catch.get_child_count() == 4, "CatchingEdge holds exactly four clips")
	if catch != null and catch.get_child_count() == 4:
		for clip in catch.get_children():
			_check(clip is MeshInstance3D and clip.material_override.resource_name == &"LacqueredBrass",
					str(clip.name) + " is a sheet-brass clip")
	var screw := machine.get_node("Drum/Screw") as MeshInstance3D
	_check(screw.material_override.resource_name == &"BrightSteel", "micrometer screw is bright steel")
	machine.free()
	print("machine spec suite: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_mesh_coordinates(part: MeshInstance3D) -> void:
	var arrays := part.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var finite_uvs := not uvs.is_empty()
	for uv in uvs:
		finite_uvs = finite_uvs and uv.is_finite()
	var finite_tangents := not tangents.is_empty()
	for component in tangents:
		finite_tangents = finite_tangents and is_finite(component)
	_check(finite_uvs, str(part.name) + " has finite UVs")
	_check(finite_tangents, str(part.name) + " has finite tangents")


func _check_finish(part: MeshInstance3D) -> void:
	var finish := part.material_override as ShaderMaterial
	if finish != null and finish.resource_name == &"OpticalGlass":
		return
	if not _check(finish != null and FINISHES.has(finish.resource_name),
			str(part.name) + " uses one of the four finishes or glass"):
		return
	var spec: Array = FINISHES[finish.resource_name]
	var target: Color = spec[0]
	var actual: Color = finish.get_shader_parameter("base_tint")
	var delta := Vector3(actual.r - target.r, actual.g - target.g, actual.b - target.b).abs()
	_check(delta[delta.max_axis_index()] <= 12.0 / 255.0, str(part.name) + " meets sRGB albedo")
	var range_spec: Vector2 = spec[1]
	var roughness: Vector2 = finish.get_shader_parameter("roughness_range")
	_check(roughness.x >= range_spec.x and roughness.y <= range_spec.y and roughness.x <= roughness.y,
			str(part.name) + " meets roughness range")
	if finish.resource_name in [&"LacqueredBrass", &"BrightSteel"]:
		_check(finish.get_shader_parameter("metallic_level") == 1.0, str(part.name) + " is metallic")


func _check_round(part: MeshInstance3D, minimum: int) -> void:
	if not _check(part != null and part.mesh != null, "turned part has a mesh"):
		return
	var vertices: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rings := {}
	var segments := 0
	for vertex in vertices:
		var point := Vector2(vertex.y, vertex.z)
		if point.length_squared() > 0.000001:
			var ring: Dictionary = rings.get_or_add(snappedf(vertex.x, 0.000001), {})
			ring[point.snapped(Vector2.ONE * 0.000001)] = true
			segments = maxi(segments, ring.size())
	_check(segments >= minimum, "%s has %d radial segments, needs %d" % [part.name, segments, minimum])


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
	return condition
