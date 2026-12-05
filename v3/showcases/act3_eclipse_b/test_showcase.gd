extends SceneTree

const BASE := "res://v3/showcases/act3_eclipse_b/"

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_capture_preserves_baseline()
	var stage_script := load(BASE + "stage.gd") as GDScript
	if stage_script == null:
		push_error("The eclipse stage could not be loaded.")
		quit(1)
		return

	var stage = stage_script.new()
	root.add_child(stage)
	stage.set_process(false)

	var triangles := 0
	var bytes := 0
	for name in ["instrument", "platform", "promontory"]:
		var path: String = BASE + "assets/" + name + ".glb"
		var asset: Node = stage.get_node(name)
		var count := _triangles(asset)
		var size := FileAccess.get_size(path)
		_expect(count > 15000, "%s has %d imported triangles" % [name, count])
		triangles += count
		bytes += size
	_expect(bytes > 0 and bytes <= 35000000, "GLBs total %d bytes" % bytes)

	var sky: ShaderMaterial = stage.sky
	_expect(sky.shader != null and sky.shader.code.contains("shader_type sky"), "storm eye uses a sky shader")
	stage.sample_time(0.0)
	var overcast: float = sky.get_shader_parameter("eye_open")
	_expect(overcast < 0.25, "approach begins under storm cover")
	stage.sample_time(18.0)
	_expect(sky.get_shader_parameter("beads") > 0.7, "Baily's beads precede totality")
	stage.sample_time(21.0)
	_expect(sky.get_shader_parameter("diamond") > 0.9, "diamond ring peaks at second contact")
	stage.sample_time(30.0)
	_expect(sky.get_shader_parameter("eye_open") > 0.9 and sky.get_shader_parameter("totality") > 0.95, "storm eye reveals the corona")
	_expect(sky.get_shader_parameter("beads") < 0.1 and sky.get_shader_parameter("diamond") < 0.1, "contact effects recede during totality")
	stage.sample_time(43.0)
	_expect(sky.get_shader_parameter("diamond") > 0.9, "diamond ring returns at third contact")
	stage.sample_time(60.0)
	_expect(sky.get_shader_parameter("totality") < 0.1, "corona recedes at the end")

	var deck := stage.get_node("platform/Deck") as MeshInstance3D
	var wet := deck.material_override as ShaderMaterial
	var wood := wet.get_shader_parameter("wood_color") as Texture2D
	var normal := wet.get_shader_parameter("wood_normal") as Texture2D
	_expect(wood.get_size() == Vector2(2048, 2048) and normal.get_size() == wood.get_size(), "deck uses baked 2K color and normal maps")
	_expect(wet.shader.code.contains("reflect(") and stage.environment.ssr_enabled, "wet deck combines directional reflections and SSR")
	_expect(wet.get_shader_parameter("sun_direction") == stage.sun_direction, "deck reflections track the eclipse")

	var cameras: Array[Transform3D] = []
	for i in range(5):
		_key(stage, KEY_1 + i)
		var pose: Transform3D = stage.camera.transform
		_expect(stage.preset == i and not cameras.has(pose), "camera preset %d has its own frame" % (i + 1))
		cameras.append(pose)
	_expect(is_equal_approx(stage.elapsed, 43.0), "fifth preset frames third contact")
	_key(stage, KEY_SPACE)
	stage.advance(22.0)
	_expect(stage.playing and is_equal_approx(stage.elapsed, 22.0), "Space starts the timed sequence")
	stage.advance(38.0)
	_expect(not stage.playing and is_equal_approx(stage.elapsed, 60.0), "sequence ends after 60 seconds")

	_key(stage, KEY_G)
	_expect(sky.get_shader_parameter("show_grid"), "G enables the light-bending grid")
	_key(stage, KEY_G)
	_expect(not sky.get_shader_parameter("show_grid"), "G hides the grid")

	var plate_rest: Vector3 = stage.plate.position
	var shutter_rest: Vector3 = stage.shutter.rotation
	_key(stage, KEY_C)
	_expect(stage.flash.light_energy == 0.0, "shutter waits for a plate")
	_key(stage, KEY_E)
	stage.advance(0.3)
	_expect(stage.plate_loaded and stage.plate.position.distance_to(plate_rest) > 0.20, "E moves the plate into the camera")
	_key(stage, KEY_C)
	stage.advance(0.07)
	_expect(stage.flash.light_energy > 0.0 and stage.shutter.rotation.distance_to(shutter_rest) > 0.3, "C actuates the shutter and fires the flash")
	stage.advance(0.6)
	_expect(stage.flash.light_energy == 0.0 and stage.shutter.rotation.distance_to(shutter_rest) < 0.03, "shutter and flash return to rest")
	_key(stage, KEY_E)
	stage.advance(0.4)
	_expect(not stage.plate_loaded and stage.plate.position.distance_to(plate_rest) < 0.02, "E withdraws the plate")

	print("Act 3 B: %d/%d checks passed, %d imported triangles, %d GLB bytes" % [checks - failures, checks, triangles, bytes])
	quit(1 if failures else 0)


func _verify_capture_preserves_baseline() -> void:
	var output := ProjectSettings.globalize_path(BASE.path_join(".capture-test-%d" % OS.get_process_id()))
	if DirAccess.make_dir_absolute(output) != OK:
		_expect(false, "can create isolated capture test directory")
		return

	var path := output.path_join("05-third-contact.png")
	var baseline := Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	baseline.fill(Color.CORAL)
	var saved := baseline.save_png(path)
	var original := FileAccess.get_file_as_bytes(path)
	var messages: Array = []
	var exit_code := OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", BASE + "act3_eclipse_b_showcase.gd", "--", "--capture-dir", output,
	], messages, true)
	_expect(exit_code == 1 and str(messages).contains("Capture would overwrite " + path),
		"capture rejects an existing fifth frame before requiring a window")
	_expect(saved == OK and FileAccess.get_file_as_bytes(path) == original
		and DirAccess.get_files_at(output).size() == 1, "capture preserves the baseline and writes no new frames")

	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(output)


func _key(stage: Node, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	stage._unhandled_key_input(event)


func _triangles(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		for index in range(node.mesh.get_surface_count()):
			var arrays: Array = node.mesh.surface_get_arrays(index)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			count += (indices.size() if not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	for child in node.get_children():
		count += _triangles(child)
	return count


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)
