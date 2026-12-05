extends "act3_eclipse_showcase.gd"

const DIR := "res://v3/showcases/act3_eclipse_a/"
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_configure_viewport()
	_check(screen.audio_listener_enable_3d, "the showcase camera mixes positional audio")
	_test_capture_receipt()
	stage = Stage.new()
	_check(stage != null, "showcase stage loads")
	screen.add_child(stage)
	stage.set_process(false)

	var assets := DirAccess.get_files_at(DIR + "assets")
	var model_count := 0
	var asset_bytes := 0
	for filename in assets:
		if filename.ends_with(".glb"):
			model_count += 1
			var path := DIR + "assets/" + filename
			var file := FileAccess.open(path, FileAccess.READ)
			asset_bytes += file.get_length()
			var model: Node3D = stage.models[stage.MODEL_NAMES.find(filename.get_basename())]

			_check(_triangles(model) > 15000, filename + " exceeds 15,000 triangles")
	_check(model_count == 4 and asset_bytes <= 35000000, "four models fit the 35 MB asset budget")

	# The Metal capture checks shader compilation. Headless only loads the resources.
	var shader_modes := {"eclipse_sky": Shader.MODE_SKY, "atlantic": Shader.MODE_SPATIAL, "rain": Shader.MODE_CANVAS_ITEM}
	for shader_name in shader_modes:
		var shader := load(DIR + shader_name + ".gdshader") as Shader
		_check(shader != null and shader.get_mode() == shader_modes[shader_name] and not shader.code.is_empty(),
			shader_name + " headless resource loads with the expected shader mode")

	stage.seek(0.0)
	_check(is_zero_approx(stage.phase) and not stage.clear_window(), "sequence starts in storm")
	stage.seek(14.0)
	_check(stage.contact > 0.8 and not stage.clear_window(), "contact flashes before totality")
	stage.seek(32.0)
	_check(stage.totality > 0.99 and stage.clear_window(), "totality opens a clear window")
	stage.seek(60.0)
	_check(is_equal_approx(stage.phase, 1.0) and stage.totality < 0.01, "sequence ends after third contact")

	stage.select_preset(0)
	stage.toggle_plate()
	var plate: Node3D = stage.plate
	var start := plate.position
	stage.advance(0.05)
	var mid := plate.position
	stage.advance(1.0)
	_check(start.distance_to(mid) > 0.01 and mid.distance_to(plate.position) > 0.01,
		"plate travels with damped motion")
	stage.toggle_shutter()
	_check(stage.shutter_open, "C opens the shutter")
	stage.toggle_shutter()
	_check(not stage.shutter_open and stage.exposures == 0, "cloud prevents an exposure")
	stage.select_preset(2)
	stage.toggle_shutter()
	stage.toggle_shutter()
	_check(stage.exposures == 1 and stage.flash > 0.0, "clear window exposes the inserted plate")
	stage.toggle_plate()
	stage.advance(1.0)
	_check(plate.position.is_equal_approx(start), "plate withdraws to its starting point")
	stage.toggle_shutter()
	stage.toggle_shutter()
	_check(stage.exposures == 1, "withdrawn plate cannot be exposed")

	var poses: Array[Transform3D] = []
	for index in range(5):
		stage.select_preset(index)
		var camera: Camera3D = stage.camera
		_check(camera.current and camera.transform not in poses, "distinct current camera %d" % (index + 1))
		poses.append(camera.transform)
	stage.select_preset(3)
	_check(stage.lensing, "preset four opens the overlay")
	stage.toggle_lensing()
	_check(not stage.lensing, "overlay toggles independently")

	stage.queue_free()
	await process_frame
	print("Act 3 showcase: %d/%d checks passed" % [checks - failures, checks])
	quit(int(failures != 0))


func _test_capture_receipt() -> void:
	var directory := DirAccess.create_temp("act3-capture-test")
	var manual := directory.get_current_dir()
	var attempt := manual.path_join("attempt")
	assert(directory.make_dir("attempt") == OK)
	var parent_index := manual.path_join("index.md")
	var hand_written := FileAccess.open(parent_index, FileAccess.WRITE)
	hand_written.store_string("Existing index")
	hand_written.close()
	var attempt_index := attempt.path_join("index.md")
	var capture_dir := _capture_directory(attempt, manual)
	_check(_capture_directory("", manual) == manual, "standalone capture honors the requested directory")
	_check(capture_dir == attempt, "helper capture uses its attempt directory despite a CLI override")
	_check(_write_capture_receipt(capture_dir, "New receipt") == OK, "capture writes a receipt")
	_check(FileAccess.file_exists(attempt_index) and FileAccess.get_file_as_string(attempt_index) == "New receipt",
		"receipt stays in the capture directory")
	_check(FileAccess.get_file_as_string(parent_index) == "Existing index", "capture preserves the parent index")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: " + description)


func _triangles(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		count = node.mesh.get_faces().size() / 3
	for child in node.get_children():
		count += _triangles(child)
	return count
