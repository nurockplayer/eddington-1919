extends SceneTree

const Cabin := preload("res://v3/showcases/act2_storm_a/cabin.gd")
const Showcase := preload("res://v3/showcases/act2_storm_a/act2_storm_showcase.gd")
var passed := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
	else:
		failures += 1
		push_error(description)


func _run() -> void:
	var cabin := Cabin.new()
	root.add_child(cabin)
	cabin.set_process(false)

	var bytes := 0
	for name in Cabin.MODELS:
		var path: String = Cabin.STORM_A + "assets/" + name + ".glb"
		var file := FileAccess.open(path, FileAccess.READ)
		bytes += file.get_length()
		file.seek(12)
		var json_size := file.get_32()
		file.get_32()
		var gltf: Dictionary = JSON.parse_string(file.get_buffer(json_size).get_string_from_utf8())
		var triangles := 0
		for mesh: Dictionary in gltf.meshes:
			for primitive: Dictionary in mesh.primitives:
				triangles += int(float(gltf.accessors[primitive.indices].count) / 3.0)
		_check(triangles > 15000, "%s should have more than 15,000 triangles." % name)
		var model := (load(path) as PackedScene).instantiate()
		var has_bake := false
		for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var material := instance.mesh.surface_get_material(0) as BaseMaterial3D
			if material != null and material.albedo_texture != null and material.normal_texture != null:
				has_bake = material.albedo_texture.get_width() == 2048 and material.normal_texture.get_width() == 2048
				if has_bake:
					break
		model.free()
		_check(has_bake, "%s should import with its 2K albedo and normal bake." % name)
		print("%s: %s triangles" % [name, triangles])
	_check(bytes <= 35000000, "All hero assets together must fit within 35 MB.")

	_check(cabin.rain.size() == 2 and cabin.rain.all(
		func(pane: ShaderMaterial) -> bool: return pane.shader.code.contains("hint_screen_texture")),
		"Both portholes need a screen refraction shader.")
	_check(cabin.rain[0].get_shader_parameter("pane_seed") != cabin.rain[1].get_shader_parameter("pane_seed"),
		"The two panes need distinct rain patterns.")
	_check(cabin.sea.shader.code.contains("cross(dz, dx)") and cabin.sea.shader.code.count("wave(p,") >= 3,
		"The ocean needs displaced Gerstner waves with matching normals.")
	var prior_time: float = cabin.rain[0].get_shader_parameter("storm_time")
	cabin.advance(0.07)
	_check(cabin.sea.get_shader_parameter("storm_time") == cabin.rain[0].get_shader_parameter("storm_time")
		and cabin.storm_time > prior_time, "Ocean displacement and rain need a shared advancing clock.")

	var peak_ship_tilt := 0.0
	var peak_lantern_tilt := 0.0
	for step in 240:
		cabin.advance(1.0 / 60.0)
		peak_ship_tilt = maxf(peak_ship_tilt, cabin.ship.global_basis.y.angle_to(Vector3.UP))
		peak_lantern_tilt = maxf(peak_lantern_tilt, cabin.lamp.global_basis.y.angle_to(Vector3.UP))
	_check(cabin.lamp.get_parent() == cabin.inner and cabin.inner.get_parent() == cabin.outer,
		"The lantern needs both moving gimbal rings in its transform chain.")
	_check(peak_ship_tilt > 0.04 and peak_lantern_tilt > 0.001 and peak_lantern_tilt < peak_ship_tilt * 0.66,
		"The lamp should sway while the gimbal keeps it closer to vertical than the ship.")
	cabin.reduced_motion = true
	for step in 120:
		cabin.advance(1.0 / 60.0)
	cabin.storm_time = 2.37
	var damped_peak := 0.0
	for step in 240:
		cabin.advance(1.0 / 60.0)
		damped_peak = maxf(damped_peak, cabin.ship.global_basis.y.angle_to(Vector3.UP))
	_check(damped_peak < peak_ship_tilt * 0.26, "Reduced motion must dampen pitching and rolling.")

	_check(cabin.deflection_text() == "Newton  0.87″", "The initial setting needs Newton's 0.87 arcseconds.")
	var newton_position: float = cabin.prism.position.x
	var newton_spot: float = cabin.receiver.position.y
	cabin.einstein = true
	for step in 60:
		cabin.advance(1.0 / 60.0)
	_check(cabin.deflection_text() == "Einstein  1.75″" and cabin.prism.position.x > newton_position + 0.25
		and cabin.receiver.position.y > newton_spot + 0.025, "Einstein must move the prism and refract the beam farther.")
	cabin.einstein = false
	for step in 60:
		cabin.advance(1.0 / 60.0)
	_check(absf(cabin.prism.position.x - newton_position) < 0.0002, "The prism must return to its Newton position.")

	cabin.trigger_storm()
	cabin.advance(0.22)
	_check(cabin.lightning.light_energy > 3.3 and cabin.window_flash.light_energy > 2.9 and cabin.gust > 0.85,
		"A triggered storm must light both the sea and the cabin and produce a gust.")
	_check(is_equal_approx(cabin._thunder_delay, 0.98), "Thunder must be delayed after the lightning.")
	_check(Cabin.PRESETS.size() == 5, "The scene needs exactly five camera presets.")
	var positions := {}
	for i in Cabin.PRESETS.size():
		cabin.select_preset(i)
		positions[cabin.camera.position] = true
		_check(cabin.camera.position.is_equal_approx(Cabin.PRESETS[i][2])
			and is_equal_approx(cabin.camera.fov, Cabin.PRESETS[i][4]), "Preset %d must apply its camera pose." % i)
	_check(positions.size() == 5, "All five presets must have distinct positions.")

	var capture_dir := OS.get_temp_dir().path_join("anselm-capture-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_absolute(capture_dir)
	var image := Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	image.fill(Color.CORNFLOWER_BLUE)
	for filename in ["01-cabin-wide.png", "05-atlantic-chart.png"]:
		var approved := capture_dir.path_join(filename)
		var saved := image.save_png(approved)
		var original := FileAccess.get_file_as_bytes(approved)
		var prepared := Showcase._prepare_capture_directory(capture_dir)
		_check(saved == OK and prepared == ERR_ALREADY_EXISTS and FileAccess.get_file_as_bytes(approved) == original,
			"Capture must reject %s before saving and preserve the approved PNG." % filename)
		DirAccess.remove_absolute(approved)
	_check(Showcase._prepare_capture_directory(capture_dir) == OK
		and Showcase._prepare_capture_directory(capture_dir) != OK,
		"An empty capture directory must admit one capture at a time.")
	DirAccess.remove_absolute(capture_dir.path_join(Showcase.CAPTURE_LOCK))
	DirAccess.remove_absolute(capture_dir)

	print("Showcase A: %d passed, %d failed (%d asset bytes)" % [passed, failures, bytes])
	quit(1 if failures else 0)
