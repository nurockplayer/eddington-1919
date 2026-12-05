extends SceneTree

const SHOWCASE = "res://v3/showcases/title_cosmos_b/cosmos.gd"
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	check(ResourceLoader.exists(SHOWCASE), "The showcase is loadable")
	if not failures.is_empty():
		finish()
		return
	check_capture_preserves_png()
	var game = load(SHOWCASE).new()
	root.add_child(game)

	var astrolabe_triangles := triangles(game.astrolabe)
	var orrery_triangles := triangles(game.planets)
	check(astrolabe_triangles > 12000, "Imported astrolabe exceeds 12,000 triangles")
	check(orrery_triangles > 12000, "Imported orrery exceeds 12,000 triangles")
	print("Imported GLB triangles: astrolabe=%d orrery=%d" % [astrolabe_triangles, orrery_triangles])
	var brass: StandardMaterial3D = game.planets.get_node("Mercury").get_active_material(0)
	check(brass.albedo_texture != null and brass.albedo_texture.get_size() == Vector2(2048, 2048) and
		brass.metallic_texture != null and brass.metallic_texture.get_size() == Vector2(2048, 2048) and
		brass.roughness_texture != null and brass.roughness_texture.get_size() == Vector2(2048, 2048),
		"Albedo, metalness and roughness use the embedded 2K atlas")
	check(game.fabric.mesh.surface_get_array_len(0) > 12000, "Gravity well has a dense 3D surface")
	check(game.fabric.material_override.shader.code.contains("void vertex()") and
		game.fabric.material_override.shader.code.contains("void fragment()"),
		"The gravity well uses both curvature and weave shader stages")
	check(game.well_height(0.0) < game.well_height(9.0) - 5.0, "The well drops beneath its rim")
	var source: Vector3 = game.light_point(-10.0, 2.9, game.EINSTEIN)
	var near_limb: Vector3 = game.light_point(0.0, 2.9, game.EINSTEIN)
	var end: Vector3 = game.light_point(10.0, 2.9, game.EINSTEIN)
	var reference: Vector3 = game.light_point(10.0, 2.9, game.NEWTON)
	check(near_limb.y > (source.y + end.y) * 0.5 and end.y < reference.y - 0.7,
		"The Einstein beam bends toward the Sun by more than the Newton reference")
	check(game.beams.get_child_count() >= 4 and
		game.beams.get_child(1).material_override.get_shader_parameter("dashed"),
		"Both light predictions are attached to real 3D geometry")
	var mercury: Vector3 = game.orbit_point(0, 0.0, 0.0)
	check(mercury.distance_to(game.orbit_point(0, 0.0, 0.5)) > 0.25,
		"Mercury's apsis advances around the funnel")
	check(game.environment_node.environment.glow_enabled and
		game.environment_node.environment.tonemap_mode == Environment.TONE_MAPPER_ACES,
		"Forward+ glow and ACES are enabled")
	var titles := ["雲層之後：1919", "BEYOND THE CLOUDS: 1919", "雲の彼方：1919", "云层之后：1919"]
	for title in titles:
		check(game.full_title() == title and game.title_label.text in title,
			"Rendered title matches " + title)
		press(game, KEY_L)
	check(game.full_title() == titles[0], "Locale switcher wraps")
	var views: Array[Vector3] = []
	for key in [KEY_1, KEY_2, KEY_3, KEY_4]:
		press(game, key)
		views.append(game.camera.position)
	check(views[0] != views[1] and views[0] != views[2] and views[0] != views[3] and
		views[1] != views[2] and views[1] != views[3] and views[2] != views[3],
		"Number keys select four distinct camera positions")
	press(game, KEY_1)
	press(game, KEY_ENTER)
	game.advance(3.4)
	check(game.plunge_time > 0.0 and game.camera.position.y < -3.0,
		"Enter spirals the camera beneath the rim")
	game.advance(2.3)
	check(game.camera.position.distance_to(game.SUN) < 3.1 and game.flash.color.a > 0.5,
		"The descent passes through the solar corona")
	game.advance(0.5)
	check(game.plunge_time < 0.0 and game.preset == 2, "The plunge settles at the solar limb")

	var stream: AudioStreamGenerator = game.audio_player.stream
	var frames: PackedVector2Array = game.compose(4096)
	var peak := 0.0
	for frame in frames:
		peak = maxf(peak, frame.abs().length())
	check(stream.mix_rate == game.SAMPLE_RATE and frames.size() == 4096 and peak > 0.06 and peak < 1.0,
		"The overture synthesizes an audible unclipped stereo buffer")
	var playback: AudioStreamGeneratorPlayback = game.audio_player.get_stream_playback()
	check(playback.can_push_buffer(frames.size()) and playback.push_buffer(frames),
		"The headless audio generator accepts synthesized frames")
	game.set_process(false)
	game.audio_player.stop()
	playback = null
	game.queue_free()
	await process_frame
	finish()


func check_capture_preserves_png() -> void:
	var directory := ProjectSettings.globalize_path(
		"res://v3/showcases/title_cosmos_b/.capture-test-%d" % OS.get_process_id())
	var status := DirAccess.make_dir_absolute(directory)
	if status != OK:
		check(false, "Could not create capture test directory: " + error_string(status))
		return
	var retained := directory.path_join("04-grazing-rays.png")
	var image := Image.create_empty(2, 2, false, Image.FORMAT_RGB8)
	image.fill(Color.CORAL)
	status = image.save_png(retained)
	if status != OK:
		DirAccess.remove_absolute(directory)
		check(false, "Could not save capture test PNG: " + error_string(status))
		return
	var saved := FileAccess.get_file_as_bytes(retained)
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ".", "--script",
		"res://v3/showcases/title_cosmos_b/title_cosmos_b_showcase.gd",
		"--", "--capture-dir", directory], output, true)
	check(code == 1 and "Capture would overwrite existing output: " + retained in "".join(output),
		"Capture refuses a retained PNG before starting the renderer")
	check(FileAccess.get_file_as_bytes(retained) == saved and DirAccess.get_files_at(directory).size() == 1,
		"Capture leaves the retained PNG intact and creates no new PNGs")
	DirAccess.remove_absolute(retained)
	DirAccess.remove_absolute(directory)


func triangles(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		for surface in node.mesh.get_surface_count():
			var indices: int = node.mesh.surface_get_array_index_len(surface)
			count += (indices if indices > 0 else node.mesh.surface_get_array_len(surface)) / 3
	for child in node.get_children():
		count += triangles(child)
	return count


func press(game: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	game._unhandled_key_input(event)


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("FAIL: " + label)


func finish() -> void:
	print("title_cosmos_b: %d/%d checks passed" % [checks - failures.size(), checks])
	quit(int(not failures.is_empty()))
