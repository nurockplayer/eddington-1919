extends SceneTree

const HERE := "res://v3/showcases/act2_storm_b/"
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_verify")


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", description)


func _triangles(node: Node) -> int:
	var count := 0
	var model := node as MeshInstance3D
	if model != null:
		for surface in model.mesh.get_surface_count():
			var arrays := model.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				count += vertices.size() / 3
			else:
				count += indices.size() / 3
	for child in node.get_children():
		count += _triangles(child)
	return count


func _press(deck: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = key
	deck._input(event)


func _verify() -> void:
	if not ResourceLoader.exists(HERE + "storm_deck.gd"):
		_expect(false, "the storm-deck scene script exists")
		_finish()
		return

	var deck: Node3D = load(HERE + "storm_deck.gd").new()
	root.add_child(deck)
	var total := 0
	for file in ["promenade", "binnacle", "compass_rose", "cargo"]:
		var packed := load(HERE + "assets/" + file + ".glb") as PackedScene
		var model := packed.instantiate()
		var triangles := _triangles(model)
		_expect(triangles > 0, file + " contains geometry")
		print(file, ": ", triangles, " triangles")
		total += triangles
		model.free()
	_expect(total > 15000, "Blender hero assets exceed 15,000 triangles")
	print("Hero assets: ", total, " triangles")

	var sea := deck.get_node("Atlantic") as MeshInstance3D
	var water := sea.material_override as ShaderMaterial
	_expect(water.shader.code.contains("gerstner("), "Atlantic uses Gerstner displacement")
	deck.advance(1.0)
	_expect(float(water.get_shader_parameter("storm_time")) > 0.0, "the sea shader advances with time")
	_expect(deck.get_node("Rain") is GPUParticles3D and deck.get_node("Spray") is GPUParticles3D,
		"rain and crest spray use GPU emitters")

	var ship := deck.get_node("Ship") as Node3D
	var gimbal := ship.get_node("BinnacleGimbal") as Node3D
	_expect(not ship.rotation.is_zero_approx(), "the promenade rolls in the storm")
	_expect(gimbal.global_basis.y.angle_to(Vector3.UP) < 0.005,
		"the gimbaled rose stays level as the ship rolls")
	var roll := ship.rotation.length()
	_press(deck, KEY_M)
	deck.advance(0.0)
	_expect(ship.rotation.length() < roll * 0.25, "M dampens deck roll")

	_press(deck, KEY_T)
	_expect(float(water.get_shader_parameter("lightning")) > 0.5
		and (deck.get_node("Lightning") as Node3D).visible, "T triggers the visible flash and sea reflection")
	deck.advance(1.5)
	_expect(not (deck.get_node("Lightning") as Node3D).visible, "the lightning expires")

	var sight := deck.get_node("HUD/Sextant") as Control
	_expect(not sight.visible, "the sextant starts stowed")
	_press(deck, KEY_C)
	_expect(sight.visible, "C raises the sextant")
	_press(deck, KEY_C)
	_expect(not sight.visible, "C stows the sextant")

	var camera := ship.get_node("Camera") as Camera3D
	var views: Array[Transform3D] = []
	for key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]:
		_press(deck, key)
		views.append(camera.transform)
	_expect(views.size() == 5 and deck.SHOTS.size() == 5, "five numbered camera presets")
	var unique := true
	for index in views.size():
		for previous in index:
			unique = unique and not views[index].is_equal_approx(views[previous])
	_expect(unique, "the five keys frame distinct views")

	deck.free()
	_verify_capture_collision()
	_finish()


func _verify_capture_collision() -> void:
	var directory := ProjectSettings.globalize_path(HERE + ".capture-test-%d" % OS.get_process_id())
	var create_error := DirAccess.make_dir_absolute(directory)
	if create_error != OK:
		_expect(false, "create capture test directory: " + error_string(create_error))
		return
	var retouched := directory.path_join("05_crates.png")
	var image := Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	image.fill(Color.AQUAMARINE)
	_expect(image.save_png(retouched) == OK, "write the retouched PNG fixture")
	var original := FileAccess.get_file_as_bytes(retouched)

	var output: Array = []
	var status := OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", HERE + "act2_storm_b_showcase.gd", "--", "--capture-dir", directory,
	], output, true)
	_expect(status == 1 and String(output[0]).contains("Capture output already exists: " + retouched),
		"capture rejects an occupied filename before starting the renderer")
	var files := DirAccess.get_files_at(directory)
	_expect(files.size() == 1 and FileAccess.get_file_as_bytes(retouched) == original,
		"the retouched PNG keeps its bytes and no earlier capture is written")
	for file in files:
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)


func _finish() -> void:
	print("Act 2 storm deck: ", checks - failures, "/", checks, " checks passed, ", failures, " failed")
	quit(0 if failures == 0 else 1)
