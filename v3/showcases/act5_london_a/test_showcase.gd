extends SceneTree

const Showcase := preload("res://v3/showcases/act5_london_a/act5_london_showcase.gd")

var checked := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var stage := Showcase.new()
	root.add_child(stage)
	stage.set_process(false)
	var total := FileAccess.open(Showcase.ASSETS + "principe-1919.jpg", FileAccess.READ).get_length()
	for name: String in Showcase.MODELS:
		var path := Showcase.ASSETS + name + ".glb"
		total += FileAccess.open(path, FileAccess.READ).get_length()
		var triangles := 0
		var pbr := false
		for node in stage.models[name].find_children("*", "MeshInstance3D", true, false):
			var mesh: ArrayMesh = node.mesh
			for surface in range(mesh.get_surface_count()):
				triangles += int(mesh.surface_get_array_index_len(surface) / 3.0)
				var material := mesh.surface_get_material(surface) as BaseMaterial3D
				if material and material.normal_enabled and material.ao_enabled \
						and material.albedo_texture and material.roughness_texture and material.metallic_texture:
					pbr = pbr or (material.albedo_texture.get_size() == Vector2(2048, 2048)
						and material.normal_texture.get_size() == Vector2(2048, 2048)
						and material.ao_texture.get_size() == Vector2(2048, 2048)
						and material.roughness_texture.get_size() == Vector2(2048, 2048)
						and material.metallic_texture.get_size() == Vector2(2048, 2048))
		expect(triangles > 15000, "%s: %d triangles" % [name, triangles])
		expect(pbr, "%s: embedded 2K albedo, normal, roughness, metallic and AO" % name)
	expect(total <= 35000000, "%d bytes of binary assets (limit 35000000)" % total)

	var beam_hull := stage.get_node("LanternLightCone") as MeshInstance3D
	expect(beam_hull.material_override == stage.beam and stage.beam.shader == Showcase.BEAM_SHADER
		and stage.beam.shader.code.contains("clip_plane") and stage.beam.shader.code.contains("fresnel"),
		"ray-integrated fresnel beam is attached")
	expect(stage.dust.amount > 0 and stage.dust.draw_pass_1 != null
		and stage.dust.process_material.shader == Showcase.DUST_SHADER,
		"GPU dust uses the beam volume")
	expect(stage.plates.eclipse.get_width() == 920, "archival Príncipe photograph loaded")

	expect(stage.slide_index == 0 and stage.plates.slide == 0, "opens on Newton")
	var newton_light := stage.portrait_spot.light_energy
	press(stage, KEY_RIGHT)
	expect(stage.slide_index == 1 and stage.plates.slide == 1, "Right advances to Príncipe")
	expect(stage.portrait_spot.light_energy < newton_light, "Newton gets the brighter portrait cue")
	press(stage, KEY_SPACE)
	expect(stage.slide_index == 2 and stage.plates.slide == 2, "Space advances to Sobral")
	press(stage, KEY_RIGHT)
	expect(stage.slide_index == 3 and stage.plates.slide == 3, "Right advances to the verdict")
	press(stage, KEY_RIGHT)
	expect(stage.slide_index == 0, "Right wraps from verdict to Newton")
	press(stage, KEY_LEFT)
	expect(stage.slide_index == 3, "Left wraps back to the verdict")

	var positions: Array[Vector3] = []
	for i in range(5):
		press(stage, (KEY_1 + i) as Key)
		expect(stage.camera_index == i, "key %d selects %s" % [i + 1, Showcase.PRESETS[i][3]])
		stage.camera_move.custom_step(0.75)
		var shot := stage.camera.position
		expect(shot.is_equal_approx(Showcase.PRESETS[i][0]) and not positions.has(shot)
			and is_equal_approx(stage.camera.fov, Showcase.PRESETS[i][2]), "camera %d lands on its own shot" % (i + 1))
		positions.append(shot)

	press(stage, KEY_LEFT)
	press(stage, KEY_E)
	expect(stage.slide_index == 3 and stage.epilogue_camera, "E starts the verdict and camera rise")
	var before := stage.camera.position
	stage.advance_epilogue(4.05)
	expect(stage.ceiling_reveal > 0.0 and stage.ceiling_reveal < 1.0
		and stage.ceiling[0].visible and stage.camera.position != before, "camera passes Newton as the ceiling dissolves")
	stage.advance_epilogue(Showcase.EPILOGUE_SECONDS)
	expect(is_equal_approx(stage.ceiling_reveal, 1.0) and not stage.ceiling[0].visible
		and stage.camera.position.y > 13.0 and stage.sky.shader == Showcase.SKY_SHADER
		and is_equal_approx(stage.sky.get_shader_parameter("reveal"), 1.0), "camera reaches the lensed sky")
	press(stage, KEY_LEFT)
	expect(stage.slide_index == 2 and stage.ceiling[0].visible and stage.ceiling_reveal == 0.0,
		"leaving the verdict restores the hall")
	stage.free()
	check_capture_collisions()
	print("ACT5 showcase: %d passed, %d failed" % [checked - failed, failed])
	quit(0 if failed == 0 else 1)


func check_capture_collisions() -> void:
	var scratch := ProjectSettings.globalize_path(
		Showcase.ASSETS + "../.capture-test-%d" % OS.get_process_id()).simplify_path()
	var directory := scratch.path_join("comparison")
	assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
	var retained := directory.path_join("01-hall.png")
	var outside := scratch.path_join("outside.png")
	var symlink := directory.path_join("10-epilogue.png")
	var contents := "retained image"
	var file := FileAccess.open(retained, FileAccess.WRITE)
	file.store_string(contents)
	file.close()
	expect(capture_rejected(directory, retained) and FileAccess.get_file_as_string(retained) == contents,
		"capture refuses to overwrite a retained PNG")
	DirAccess.remove_absolute(retained)

	file = FileAccess.open(outside, FileAccess.WRITE)
	file.store_string(contents)
	file.close()
	var folder := DirAccess.open(directory)
	assert(folder.create_link(outside, symlink) == OK)
	expect(capture_rejected(directory, symlink) and folder.is_link("10-epilogue.png")
		and FileAccess.get_file_as_string(outside) == contents and not FileAccess.file_exists(retained),
		"capture refuses a later symlink before writing any PNGs")
	DirAccess.remove_absolute(symlink)
	DirAccess.remove_absolute(outside)
	DirAccess.remove_absolute(directory)
	DirAccess.remove_absolute(scratch)


func capture_rejected(directory: String, occupied: String) -> bool:
	var output: Array = []
	var exit_code := OS.execute(OS.get_executable_path(), ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--quit-after", "5", "--script",
		"res://v3/showcases/act5_london_a/launch.gd", "--", "--capture-dir", directory], output, true)
	return exit_code == 1 and "\n".join(output).contains("Capture would overwrite %s" % occupied)


func press(stage: Showcase, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	stage._unhandled_key_input(event)


func expect(condition: bool, label: String) -> void:
	checked += 1
	if condition:
		print("PASS ", label)
	else:
		failed += 1
		printerr("FAIL ", label)
