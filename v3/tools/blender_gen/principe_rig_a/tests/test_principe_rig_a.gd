extends SceneTree

const MODEL := "res://v3/assets/models/principe_rig_a.tscn"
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
		var moving_node := rig.find_child(part, true, false) as Node3D
		check(moving_node != null, "Missing moving node " + part)
		check(has_visible_mesh(moving_node), "Moving node has no visible mesh: " + part)

	var mirror := rig.find_child("mirror_surface", true, false) as MeshInstance3D
	var plate := rig.find_child("glass_plate", true, false) as MeshInstance3D
	if mirror != null:
		var size := mirror.get_aabb().size * mirror.global_basis.get_scale().abs()
		check(absf(size.x - 0.4064) <= 0.0127 and absf(size.z - 0.4064) <= 0.0127,
			"Mirror diameter must be 16 inches, measured %s m" % size)
		var axis := (mirror.get_parent() as Node3D).global_basis.y.normalized()
		var normal := mirror.global_basis.y.normalized()
		var north_pole := Vector3(0.368780, 0.029666, -0.929043)
		check(axis.dot(north_pole) > 0.999999 and absf(axis.dot(normal)) < 0.00001,
			"The in-plane clock axle must point at the north celestial pole")
		var sun := Vector3(-0.451274, 0.700909, -0.552339).normalized()
		var along_tube := Vector3(-0.999391, 0.034899, 0.0)
		check((-sun).bounce(normal).dot(along_tube) > 0.999999,
			"Mid-totality must reflect down the fixed tube")
		check(mirror.get_parent().find_child("polar_gear", false, false) is Node3D,
			"The drive wheel must share the mirror shaft")
		check(mirror.material_override is ShaderMaterial, "Godot must use the planar mirror")
		var viewer := Camera3D.new()
		root.add_child(viewer)
		viewer.position = Vector3(-0.420, 1.660, 0.620)
		viewer.look_at(mirror.global_position)
		viewer.make_current()
		rig.call("_process", 0.0)
		var reflected := rig.get("reflected_camera") as Camera3D
		var face := mirror.to_global(Vector3(0.0, 0.00025, 0.0))
		var eye := viewer.position - face
		check(reflected.global_position.is_equal_approx(face + eye.bounce(normal))
			and reflected.global_basis.z.is_equal_approx(-normal),
			"The mirror camera must reflect the seated eye across the glass")
		var corner := mirror.to_global(Vector3(0.2032, 0.00025, 0.2032))
		var viewport_width := reflected.get_viewport().get_visible_rect().size.x
		check(reflected.unproject_position(corner).distance_to(Vector2(viewport_width, 0.0)) < 0.01,
			"The reflected frustum must coincide with the glass bounds at the near plane")
		viewer.queue_free()
		var cell := mirror.get_parent() as Node3D
		var pinion := rig.find_child("drive_pinion", true, false) as Node3D
		var cell_at_midpoint := cell.quaternion
		var pinion_at_midpoint := pinion.quaternion
		rig.call("set_clock_elapsed", 302.0)
		var expected := 302.0 * TAU / (2.0 * 86164.0905)
		check(cell.quaternion.is_equal_approx(cell_at_midpoint * Quaternion(Vector3.UP, -expected)),
			"The clock must rotate the mirror about its in-plane axis at the coelostat rate")
		check(pinion.quaternion.is_equal_approx(
			pinion_at_midpoint * Quaternion(Vector3.UP, expected * 90.0 / 32.0)),
			"The pinion must turn opposite the mirror at the tooth-count ratio")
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
		print("PASS: six moving nodes, 16 in planar mirror and polar clock drive, 16 cm square plate, %d triangles" % triangles)
	quit(0 if failures == 0 else 1)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func has_visible_mesh(node: Node) -> bool:
	if node is MeshInstance3D and node.mesh != null and not node.get_aabb().size.is_zero_approx():
		return true
	for child in node.get_children():
		if has_visible_mesh(child):
			return true
	return false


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
