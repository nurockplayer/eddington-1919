extends SceneTree

const MODEL := "res://v3/assets/models/orrery_b.glb"
const AXLES := [&"crank", &"gear", &"mercury_arm", &"perihelion_ring"]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(MODEL) as PackedScene
	if packed == null:
		_fail("Could not load %s" % MODEL)
		return
	var orrery := packed.instantiate() as Node3D
	root.add_child(orrery)
	for axle in AXLES:
		if not orrery.find_child(axle, true, false) is Node3D:
			_fail("Missing axle node %s" % axle)
			return
	var bounds := AABB()
	var triangles := 0
	for child in orrery.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		var part_bounds := part.global_transform * part.get_aabb()
		bounds = part_bounds if triangles == 0 else bounds.merge(part_bounds)
		for surface in range(part.mesh.get_surface_count()):
			var arrays := part.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			triangles += int(float(indices.size() if not indices.is_empty() else vertices.size()) / 3.0)
	var span := maxf(bounds.size.x, bounds.size.z)
	if span < 0.3 or span > 0.8:
		_fail("Footprint span %.3f m lies outside 0.3–0.8 m" % span)
		return
	if triangles == 0 or triangles > 300000:
		_fail("Triangle count %d lies outside 1–300,000" % triangles)
		return
	print("PASS orrery_b: %d axle nodes, %.3f m span, %d triangles" % [AXLES.size(), span, triangles])
	quit(0)


func _fail(message: String) -> void:
	printerr("FAIL orrery_b: %s" % message)
	quit(1)
