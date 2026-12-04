extends SceneTree

const MODEL := "res://v3/assets/models/principe_rig_a.glb"
const MOVING_PARTS := [
	"mirror_cell", "drive_weight", "dark_slide", "plate_carrier", "exposure_screen", "metronome_arm",
]

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene := load(MODEL) as PackedScene
	if scene == null:
		push_error("Could not load the Príncipe rig: " + MODEL)
		quit(1)
		return
	var rig := scene.instantiate()
	root.add_child(rig)
	for part: String in MOVING_PARTS:
		check(rig.find_child(part, true, false) is Node3D, "Missing moving node " + part)

	var mirror := rig.find_child("mirror_surface", true, false) as MeshInstance3D
	var plate := rig.find_child("glass_plate", true, false) as MeshInstance3D
	if mirror != null:
		var size := mirror.get_aabb().size * mirror.global_basis.get_scale().abs()
		check(absf(size.x - 0.4064) <= 0.0127 and absf(size.z - 0.4064) <= 0.0127,
			"Mirror diameter must be 16 inches, measured %s m" % size)
	else:
		check(false, "Missing mirror surface")
	if plate != null:
		var size := plate.get_aabb().size * plate.global_basis.get_scale().abs()
		check(absf(size.x - 0.16) <= 0.005 and absf(size.z - 0.16) <= 0.005,
			"Glass plate in the carrier must be 16 cm square, measured %s m" % size)
	else:
		check(false, "Missing glass plate inside carrier")

	var triangles := triangle_count(rig)
	check(triangles > 0 and triangles <= 400000, "Triangle count outside budget: %d" % triangles)
	if failures == 0:
		print("PASS: six moving nodes, 16 in mirror, 16 cm square plate, %d triangles" % triangles)
	quit(0 if failures == 0 else 1)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func triangle_count(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
			var vertices := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			@warning_ignore("integer_division")
			count += (vertices.size() if indices.is_empty() else indices.size()) / 3
	for child in node.get_children():
		count += triangle_count(child)
	return count
