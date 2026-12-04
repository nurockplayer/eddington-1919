extends SceneTree

const RIG_PATH := "res://v3/assets/models/principe_rig_b.glb"

var failures := 0


func _initialize() -> void:
	var scene := load(RIG_PATH) as PackedScene
	if scene == null:
		printerr("Failed to load ", RIG_PATH)
		quit(1)
		return

	var rig := scene.instantiate() as Node3D
	for name in ["mirror_cell", "drive_weight", "dark_slide", "plate_carrier", "exposure_screen", "metronome_arm"]:
		expect(rig.find_child(name, true, false) is Node3D, "Missing moving node %s" % name)

	var mirror := rig.find_child("mirror_glass", true, false) as MeshInstance3D
	if mirror != null:
		var diameter := mirror.get_aabb().size
		expect(close(diameter.x, 0.4064, 0.0127) and close(diameter.z, 0.4064, 0.0127),
			"Mirror in-plane dimensions %s exceed 16 inch tolerance" % str(diameter))
	else:
		expect(false, "Missing mirror glass mesh")

	var carrier := rig.find_child("plate_carrier", true, false) as MeshInstance3D
	if carrier != null:
		var plate_size := carrier.get_aabb().size
		expect(close(plate_size.y, 0.16, 0.005) and close(plate_size.z, 0.16, 0.005),
			"Carrier in-plane dimensions %s exceed 16 cm tolerance" % str(plate_size))
	else:
		expect(false, "Missing carrier mesh")

	var triangles := 0
	for child in rig.find_children("*", "MeshInstance3D", true, false):
		var mesh := (child as MeshInstance3D).mesh
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			@warning_ignore("integer_division")
			triangles += (indices.size() if not indices.is_empty() else vertices.size()) / 3
	expect(triangles > 0 and triangles <= 400_000, "Triangle count %d outside budget" % triangles)
	if failures == 0:
		print("PASS: six moving nodes, 16-inch mirror, 16 cm carrier, %d triangles" % triangles)
	rig.free()
	quit(int(failures != 0))


func close(actual: float, expected: float, tolerance: float) -> bool:
	return absf(actual - expected) <= tolerance


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
