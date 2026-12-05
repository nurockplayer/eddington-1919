extends SceneTree

const MODEL := "res://v3/assets/models/orrery_a.glb"
const MOVING_PARTS := ["crank", "gear", "mercury_arm", "perihelion_ring"]


func _initialize() -> void:
	call_deferred("_check_model")


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _check_model() -> void:
	var packed := load(MODEL) as PackedScene
	if packed == null:
		_fail("Could not load " + MODEL)
		return

	var model := packed.instantiate() as Node3D
	root.add_child(model)
	for part: String in MOVING_PARTS:
		if not model.find_child(part, true, false) is Node3D:
			_fail("Missing moving node: " + part)
			return

	var bounds := AABB()
	var triangles := 0
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_bounds: AABB = instance.global_transform * instance.get_aabb()
		bounds = mesh_bounds if triangles == 0 else bounds.merge(mesh_bounds)
		triangles += instance.mesh.get_faces().size() / 3

	var width := maxf(bounds.size.x, bounds.size.z)
	if width < 0.3 or width > 0.8:
		_fail("Expected a 0.3–0.8 m tabletop model, got %.3f m" % width)
		return
	if triangles == 0 or triangles > 300000:
		_fail("Triangle count outside budget: %d" % triangles)
		return

	print("PASS: 4 moving nodes, %.3f m across, %d triangles" % [width, triangles])
	quit()
