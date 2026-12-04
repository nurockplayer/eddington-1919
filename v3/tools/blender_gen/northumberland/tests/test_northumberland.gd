extends SceneTree

const MODEL := "res://v3/assets/models/northumberland.glb"


func _initialize() -> void:
	var scene := load(MODEL) as PackedScene
	if scene == null:
		fail("cannot load " + MODEL)
		return

	var instrument := scene.instantiate() as Node3D
	for pivot_name in ["polar_axis", "dec_axis", "eyepiece_focus"]:
		var pivot := instrument.find_child(pivot_name, true, false) as Node3D
		if pivot == null or pivot.find_children("*", "MeshInstance3D", true, false).is_empty():
			instrument.free()
			fail("missing pivot or mesh children for " + pivot_name)
			return

	var breech := instrument.find_child("Breech, declination arc and slow-motion controls",
		true, false) as MeshInstance3D
	if not index_reaches_graduation(breech.mesh):
		instrument.free()
		fail("declination index tip misses the silvered scale's graduations")
		return

	var lower := Vector3.INF
	var upper := -Vector3.INF
	var triangles := 0
	for child in instrument.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		var transform := instance.transform
		var parent := instance.get_parent() as Node3D
		while parent != instrument:
			transform = parent.transform * transform
			parent = parent.get_parent() as Node3D
		for surface in instance.mesh.get_surface_count():
			var arrays := instance.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			# A tilted truss's local box includes empty corners several metres from its vertices.
			for vertex in vertices:
				var point := transform * vertex
				lower = lower.min(point)
				upper = upper.max(point)
			@warning_ignore("integer_division")
			triangles += (indices.size() if not indices.is_empty() else vertices.size()) / 3
	instrument.free()

	var size := upper - lower
	var length_m := maxf(size.x, maxf(size.y, size.z))
	if length_m < 5.5 or length_m > 8.0:
		fail("overall length %.3f m is outside 5.5–8.0 m" % length_m)
		return
	if triangles <= 0 or triangles > 400_000:
		fail("triangle count %d is outside 1–400000" % triangles)
		return
	print("PASS Northumberland: 3 mesh pivots, %.3f m overall, %d triangles" % [length_m, triangles])
	quit()


func index_reaches_graduation(breech: Mesh) -> bool:
	var index_tip := Vector3.INF
	var graduations := PackedVector3Array()
	for surface in breech.get_surface_count():
		var material_name := breech.surface_get_material(surface).resource_name
		var arrays := breech.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if material_name == "Dark fill in engravings":
			graduations = vertices
		elif material_name == "Blued and turned steel":
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			# The steel index is an isosceles triangle with an 8 mm base and an 18 mm height.
			for i in range(0, indices.size(), 3):
				for j in range(3):
					var tip := vertices[indices[i + j]]
					var a := vertices[indices[i + (j + 1) % 3]]
					var b := vertices[indices[i + (j + 2) % 3]]
					if is_equal_approx(a.distance_to(b), 0.008) \
							and is_equal_approx(tip.distance_to(a), Vector2(0.004, 0.018).length()) \
							and is_equal_approx(tip.distance_to(b), tip.distance_to(a)):
						index_tip = tip

	# Both parts share one mesh and therefore keep this contact as the mount pivots.
	for graduation in graduations:
		if index_tip.distance_to(graduation) <= 0.0005:
			return true
	return false


func fail(message: String) -> void:
	push_error("Northumberland: " + message)
	quit(1)
