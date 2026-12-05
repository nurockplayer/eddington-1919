extends SceneTree

const BASE := "res://v3/showcases/act4_darkroom_a/"
const MODELS := ["darkroom", "comparator", "developer_tray", "telegraph"]
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", description)


func _key(showcase: Node3D, code: int, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	showcase._input(event)


func _triangles(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		for face_surface: int in range(node.mesh.get_surface_count()):
			var arrays: Array = node.mesh.surface_get_arrays(face_surface)
			var indices: Variant = arrays[Mesh.ARRAY_INDEX]
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			count += floori(float(vertices.size() if indices == null else indices.size()) / 3.0)
	for child: Node in node.get_children():
		if child.owner != null:
			count += _triangles(child)
	return count


func _capture_symlink(showcase: Node3D) -> void:
	var scratch := DirAccess.create_temp("act4-capture-test")
	var archive := scratch.get_current_dir().path_join("archive.png")
	var relative_output := "review/01-red-room.png"
	var output := scratch.get_current_dir().path_join(relative_output)
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.BLUE)
	var ready := image.save_png(archive) == OK and scratch.make_dir("review") == OK \
		and scratch.create_link(archive, relative_output) == OK
	if not ready:
		_check(false, "capture regression fixture creates a link to the archived PNG")
		return
	var archived_bytes := FileAccess.get_file_as_bytes(archive)
	image.fill(Color.RED)
	var result: Error = showcase._save_capture(image, output)
	_check(FileAccess.get_file_as_bytes(archive) == archived_bytes, "capture preserves the linked archive")
	var saved := Image.load_from_file(output)
	_check(result == OK and not scratch.is_link(relative_output) and saved.get_pixel(0, 0) == Color.RED,
		"capture writes a PNG inside the requested directory")


func _run() -> void:
	var scene_path := BASE + "act4_darkroom_showcase.tscn"
	_check(ResourceLoader.exists(scene_path), "the Act 4 scene can be loaded")
	if failures != 0:
		quit(1)
		return
	var showcase: Node3D = (load(scene_path) as PackedScene).instantiate()
	root.add_child(showcase)
	showcase.set_process(false)

	var bytes := 0
	for model: String in MODELS:
		var path := BASE + "assets/" + model + ".glb"
		var triangles := _triangles(showcase.get_node("Models/" + model))
		bytes += FileAccess.get_size(path)
		_check(triangles > 15000, model + " has more than 15,000 imported triangles")
		print("%s: %d triangles" % [model, triangles])
	_check(bytes > 0 and bytes <= 35000000, "GLBs fit the 35 MB binary budget")
	print("GLBs: %d bytes" % bytes)

	var surface: ShaderMaterial = showcase.bath.material_override
	var emulsion: ShaderMaterial = showcase.developing_plate.material_override
	var raised: float = showcase.developing_plate.position.y
	_check(surface.shader.resource_path.ends_with("developer.gdshader"), "developer uses the ripple shader")
	_check(emulsion.get_shader_parameter("reveal") == 0.0, "emulsion begins blank")
	_key(showcase, KEY_D)
	showcase._process(0.8)
	_check(showcase.developing_plate.position.y < raised, "D lowers the glass into the bath")
	_check(surface.get_shader_parameter("agitation") > 0.0, "immersion agitates the liquid")
	showcase._process(3.2)
	_check(is_equal_approx(emulsion.get_shader_parameter("reveal"), 0.5), "emulsion is half developed at four seconds")
	showcase._process(4.0)
	_check(emulsion.get_shader_parameter("reveal") == 1.0, "emulsion finishes at eight seconds")

	var stage: ShaderMaterial = showcase.stage.material_override
	_key(showcase, KEY_B)
	_check(stage.get_shader_parameter("comparison") == true, "B selects the Oxford plate")
	_key(showcase, KEY_B)
	_check(stage.get_shader_parameter("comparison") == false, "B returns to the eclipse plate")
	_check("1.61″ ± 0.30″" in showcase.detail.text, "nominal reading and uncertainty are displayed")
	_key(showcase, KEY_E)
	showcase._process(0.05)
	_check(showcase.drum.rotation.x > 0.0 and showcase.drum.rotation.x < showcase.drum_target,
		"the micrometer moves toward its target with damping")
	_check(stage.get_shader_parameter("offset") > 0.0, "micrometer displaces the optical plate")
	_key(showcase, KEY_LEFT)
	showcase._process(0.5)
	_check(absf(showcase.drum.rotation.x) < 0.01, "arrow keys also turn the micrometer")

	_key(showcase, KEY_SPACE)
	showcase._process(0.08)
	_check(showcase.lever.rotation.x > 0.04 and showcase.spark.light_energy > 0.0, "the key depresses and sparks")
	_key(showcase, KEY_SPACE, false)
	showcase._process(0.25)
	_check(absf(showcase.lever.rotation.x) < 0.01, "the key springs back")
	_check(showcase.tape_marks == "." and showcase.tape_feed > 0.0, "short tap prints a dot and advances the tape")
	var dot_feed: float = showcase.tape_feed
	_key(showcase, KEY_SPACE)
	showcase._process(0.32)
	_key(showcase, KEY_SPACE, false)
	_check(showcase.tape_marks == ".-" and showcase.tape_feed > dot_feed * 2.0, "hold prints a dash and feeds more ribbon")

	var positions: Array[Vector3] = []
	for index: int in range(5):
		_key(showcase, KEY_1 + index)
		showcase._process(2.0)
		if showcase.view == index:
			positions.append(showcase.camera.position)
	_check(positions.size() == 5 and positions.all(func(p: Vector3) -> bool: return positions.count(p) == 1),
		"keys 1–5 select five distinct camera positions")

	_capture_symlink(showcase)
	showcase.free()
	print("Act 4 darkroom: %d/%d checks passed" % [checks - failures, checks])
	quit(0 if failures == 0 else 1)
