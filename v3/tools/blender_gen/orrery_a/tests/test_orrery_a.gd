extends SceneTree

const MODEL := "res://v3/assets/models/orrery_a.glb"
const SCENE := preload("res://v3/tools/blender_gen/orrery_a/orrery_a.tscn")
const MOVING_PARTS := ["crank", "gear", "mercury_arm", "perihelion_ring"]


func _initialize() -> void:
	call_deferred("_check_model")


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _check_model() -> void:
	if not _check_deck_albedo():
		return

	var model := SCENE.instantiate() as Node3D
	root.add_child(model)
	var dial := model.get_node("Silvered degree dial") as MeshInstance3D
	if not dial.get_surface_override_material(1) is ShaderMaterial:
		_fail("Missing the dial's distance-fade material")
		return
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


func _check_deck_albedo() -> bool:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(MODEL, state) != OK:
		_fail("Could not read the orrery GLB")
		return false
	var gltf := state.get_json()
	for source: Dictionary in gltf["images"]:
		if source["name"] != "Polished dark hardwood-albedo":
			continue
		var view: Dictionary = gltf["bufferViews"][source["bufferView"]]
		var offset: int = view["byteOffset"]
		var image := Image.new()
		if image.load_png_from_buffer(state.get_buffers()[view["buffer"]].slice(
				offset, offset + int(view["byteLength"]))) != OK:
			_fail("Could not decode the hardwood albedo")
			return false
		image.convert(Image.FORMAT_RGB8)
		var pixels := image.get_data()
		var total := Vector3.ZERO
		var red_min := 255
		var red_max := 0
		for i in range(0, pixels.size(), 3):
			total += Vector3(pixels[i], pixels[i + 1], pixels[i + 2])
			red_min = mini(red_min, pixels[i])
			red_max = maxi(red_max, pixels[i])
		var mean := total / (pixels.size() / 3.0)
		var spread := maxf(mean.x - red_min, red_max - mean.x)
		# These are pre-tonemap sRGB texels. The stage still has its own RGB bounds.
		if mean.x < 58.0 or mean.x > 64.0 or mean.x - mean.z < 15.0 \
				or mean.x - mean.z > 21.0 or spread > 9.0:
			_fail("Hardwood albedo mean %s, red spread %.1f" % [mean, spread])
			return false
		print("PASS: hardwood albedo mean %s, red spread %.1f" % [mean, spread])
		return true
	_fail("Missing hardwood albedo in the orrery GLB")
	return false
