extends SceneTree

const BASE := "res://v3/showcases/epilogue_museum/"
const EXHIBITS := preload("res://v3/showcases/epilogue_museum/exhibits.gd")
const MODELS := ["hall", "globe", "newspaper", "medals", "plates"]

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_capture_collision()
	var bytes := 0
	for model: String in MODELS:
		var path := BASE + "assets/" + model + ".glb"
		var exhibit := EXHIBITS.instantiate(model)
		var triangles := _triangles(exhibit)
		_check(triangles > 15000, "%s imports with %d triangles" % [model, triangles])
		_check(_has_baked_finish(exhibit), "%s loads a complete 2K PBR finish" % model)
		bytes += FileAccess.open(path, FileAccess.READ).get_length()
		if model == "medals":
			_check(exhibit.find_children("Milestone*", "MeshInstance3D", true, false).size() == 12,
				"vitrine contains 12 medal meshes")
		exhibit.free()
	_check(bytes <= 35000000, "five GLBs occupy %d bytes" % bytes)

	var path := BASE + "museum.gd"
	_check(ResourceLoader.exists(path), "interactive gallery scene exists")
	if not ResourceLoader.exists(path):
		_finish()
		return
	var museum = load(path).new()
	root.add_child(museum)
	museum.set_process(false)

	_check(museum.markers.size() == 6, "six named stops are attached to the globe rotor")
	_check(museum.preset_index == 0, "gallery opens on the overview")
	var transforms: Array[Transform3D] = []
	for i in range(5):
		_key(museum, KEY_1 + i)
		museum._process(4.0)
		var transform: Transform3D = museum.camera.global_transform
		_check(museum.preset_index == i and not transforms.has(transform)
			and museum.lens.dof_blur_far_distance > museum.lens.dof_blur_near_distance,
			"camera %d has a distinct view and a focused depth interval" % (i + 1))
		transforms.append(transform)
	museum.select_preset(0, true)
	_key(museum, KEY_G)
	var start: Vector3 = museum.camera.position
	museum._process(.16)
	var mid: Vector3 = museum.camera.position
	museum._process(4.0)
	_check(start.distance_to(mid) > .05 and mid.distance_to(museum.camera.position) > .05,
		"camera glide passes through an intermediate pose")

	_check(museum.stop_index == 0, "globe starts at Cambridge")
	for step in range(1, 7):
		_key(museum, KEY_G)
		var index := step % 6
		_check(museum.stop_index == index
			and museum.markers[index].material_override == museum.active_marker
			and museum.markers[(index + 5) % 6].material_override == museum.idle_marker,
			"route step %d illuminates only its selected stop" % step)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	museum._input(down)
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(110, 0)
	museum._input(drag)
	_check(museum.stop_index == 1 and not is_zero_approx(museum.drag_yaw),
		"drag rotates the globe and advances the chronological stop")
	down.pressed = false
	museum._input(down)

	var titles: Array[String] = []
	for locale in ["zh_TW", "en", "ja", "zh_CN"]:
		var title: String = museum.hud.plaque_title.text
		_check(museum.locale == locale and not title.is_empty() and not titles.has(title)
			and not museum.hud.plaque_body.text.is_empty() and not museum.hud.route_stop.text.is_empty(),
			"%s has its own heading, inscription, and route label" % locale)
		titles.append(title)
		_key(museum, KEY_L)
	_check(museum.locale == "zh_TW", "locale cycle wraps")
	_key(museum, KEY_SPACE)
	var audio: PackedVector2Array = museum.score.make_audio_frames(4800)
	var peak := 0.0
	var stereo := 0.0
	for frame in audio:
		peak = maxf(peak, frame.length())
		stereo += absf(frame.x - frame.y)
	_check(museum.tour_running and museum.score.player.stream is AudioStreamGenerator
		and museum.score.frames_written > 0
		and audio.size() == 4800 and peak > .01 and peak < 1 and stereo > .05,
		"tour starts and synthesizes a non-silent stereo cello and harp buffer")
	museum._process(12.0)
	_check(museum.preset_index == 2, "tour glides to the next exhibit")
	_key(museum, KEY_SPACE)
	_check(not museum.tour_running and not museum.score.player.playing, "tour and score stop together")
	museum.free()
	_finish()


func _check_capture_collision() -> void:
	var destination := DirAccess.create_temp("epilogue-capture-")
	var existing := destination.get_current_dir().path_join("02_voyages.png")
	var annotation := "annotated capture"
	FileAccess.open(existing, FileAccess.WRITE).store_string(annotation)
	var output: Array = []
	var status := OS.execute(OS.get_executable_path(), ["--headless", "--path", ".", "--script",
		BASE + "epilogue_museum_showcase.gd", "--", "--capture-dir", destination.get_current_dir()],
		output, true)
	_check(status == 1 and str(output).contains("Refusing to overwrite " + existing)
		and FileAccess.get_file_as_string(existing) == annotation
		and not destination.file_exists("01_gallery.png"),
		"capture refuses a colliding filename before writing any views")


func _key(museum: Node, code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	museum._input(event)


func _triangles(node: Node) -> int:
	var total := 0
	if node is MeshInstance3D:
		for surface in range(node.mesh.get_surface_count()):
			var indices: int = node.mesh.surface_get_array_index_len(surface)
			var vertices: int = node.mesh.surface_get_array_len(surface)
			total += int(float(indices if indices > 0 else vertices) / 3.0)
	for child in node.get_children():
		total += _triangles(child)
	return total


func _has_baked_finish(exhibit: Node) -> bool:
	for instance: MeshInstance3D in exhibit.find_children("*", "MeshInstance3D", true, false):
		for surface in range(instance.mesh.get_surface_count()):
			var mat := instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if mat != null and mat.albedo_texture != null and mat.normal_texture != null and mat.roughness_texture != null:
				if mat.albedo_texture.get_size() == Vector2(2048, 2048):
					return true
	return false


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS  ", label)
	else:
		failed += 1
		printerr("FAIL  ", label)


func _finish() -> void:
	print("Epilogue museum: %d passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)
