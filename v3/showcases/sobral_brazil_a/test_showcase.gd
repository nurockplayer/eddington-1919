extends SceneTree

const BASE := "res://v3/showcases/sobral_brazil_a/"
const ASSETS := {"Courtyard": "courtyard", "Cortie": "cortie_4in", "Astrograph": "astrograph_13in"}
const SHOWCASE := preload("sobral_brazil_showcase.gd")

var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ResourceLoader.exists(BASE + "camp.tscn", "PackedScene"):
		check(false, "Sobral camp instantiates")
		_finish()
		return
	var camp := (load(BASE + "camp.tscn") as PackedScene).instantiate()
	var viewport := SubViewport.new()
	viewport.size = SHOWCASE.CAPTURE_SIZE
	root.add_child(viewport)
	viewport.add_child(camp)
	var bytes := 0
	for name: String in ASSETS:
		var path: String = BASE + "assets/" + ASSETS[name] + ".glb"
		bytes += FileAccess.open(path, FileAccess.READ).get_length()
		var tris := 0
		var pbr := true
		for mesh: MeshInstance3D in camp.get_node(name).find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				var arrays := mesh.mesh.surface_get_arrays(surface)
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				tris += floori(indices.size() / 3.0)
				var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
				for map: Texture2D in [material.albedo_texture, material.normal_texture, material.roughness_texture, material.metallic_texture]:
					pbr = pbr and map != null and map.get_size() == Vector2(2048, 2048)
		check(tris > 15000, "%s has %d triangles (> 15,000)" % [name, tris])
		check(pbr and tris > 0, name + " has 2048² baked base color, normals and roughness/metallic")
	check(bytes > 0 and bytes <= 35000000, "%d bytes of binary assets (≤ 35 MB)" % bytes)
	var sky: ShaderMaterial = camp.get_world_3d().environment.sky.sky_material
	var plaster: ShaderMaterial = camp.get_node("Courtyard/Limewash").get_surface_override_material(0)
	check(sky.shader.resource_path.ends_with("/eclipse.gdshader"), "corona sky is bound to WorldEnvironment")
	check(plaster.shader.resource_path.ends_with("/shadow_bands.gdshader"), "shadow bands are bound to the limewashed wall")

	var positions := []
	var camera := viewport.get_camera_3d()
	for i in 5:
		press(camp, KEY_1 + i)
		positions.append(camera.position)
		check(camp.preset == i and positions.count(positions.back()) == 1, "camera %d has its own position" % (i + 1))
		match i:
			0: check(sky.get_shader_parameter("totality") == 0.0 and plaster.get_shader_parameter("band_strength") == 0.0, "daylight has no totality or bands")
			1:
				var sun_direction: Vector3 = sky.get_shader_parameter("sun_direction")
				var sun := camera.global_position + sun_direction.normalized() * 90.0
				var frame := viewport.get_visible_rect().grow(-48.0)
				check(not camera.is_position_behind(sun) and frame.has_point(camera.unproject_position(sun)), "camera 2 frames the crescent with room for the solar disk")
			2: check(plaster.get_shader_parameter("band_strength") > 0.7, "pre-totality lights up the moving bands")
			3: check(sky.get_shader_parameter("totality") == 1.0 and plaster.get_shader_parameter("band_strength") == 0.0, "totality exposes the corona as bands disappear")

	var optics: ShaderMaterial = camp.get_node("Overlay/Eyepiece").material
	check(not camp.get_node("Overlay/Eyepiece").visible and optics.shader.resource_path.ends_with("/eyepiece.gdshader"), "eyepiece starts closed with aberration shader attached")
	press(camp, KEY_V)
	check(camp.get_node("Overlay/Eyepiece").visible and optics.get_shader_parameter("astigmatism") == 0.0, "V opens the sharp Cortie view")
	press(camp, KEY_V)
	check(optics.get_shader_parameter("astigmatism") == 1.0, "V switches to the warped astrograph")
	press(camp, KEY_V)
	check(optics.get_shader_parameter("astigmatism") == 0.0, "V switches back to the sharp Cortie view")
	press(camp, KEY_ESCAPE)
	check(not camp.get_node("Overlay/Eyepiece").visible, "Escape closes the eyepiece")

	press(camp, KEY_SPACE)
	check(camp.playing and camp.elapsed == 0.0 and camp.preset == 0, "Space starts the sequence from daylight")
	camp._process(44.9)
	check(camp.playing and sky.get_shader_parameter("totality") > 0.9, "sequence approaches totality before 45 s")
	camp._process(0.1)
	check(not camp.playing and is_equal_approx(camp.elapsed, 45.0) and sky.get_shader_parameter("totality") == 1.0, "sequence holds totality at 45 s")
	viewport.free()
	_check_capture_symlink()
	_finish()


func _check_capture_symlink() -> void:
	var scratch := ProjectSettings.globalize_path(BASE).path_join(".sobral-test-" + Crypto.new().generate_random_bytes(8).hex_encode())
	var capture := scratch.path_join("capture")
	var outside := scratch.path_join("edited.png")
	var output := capture.path_join("04-totality.png")
	DirAccess.make_dir_recursive_absolute(capture)
	var marker := "Hand-edited image".to_utf8_buffer()
	var sentinel := FileAccess.open(outside, FileAccess.WRITE)
	sentinel.store_buffer(marker)
	sentinel.close()
	var folder := DirAccess.open(capture)
	var link_status := folder.create_link(outside, output)
	var sample := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	sample.fill(Color.GOLD)
	var status := SHOWCASE._write_capture(sample, output)
	check(link_status == OK and status == OK and FileAccess.file_exists(output) and not folder.is_link(output)
		and FileAccess.get_file_as_bytes(outside) == marker, "capture replaces the output link and preserves its target")
	DirAccess.remove_absolute(output)
	DirAccess.remove_absolute(outside)
	DirAccess.remove_absolute(capture)
	DirAccess.remove_absolute(scratch)


func press(camp: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	camp._unhandled_key_input(event)


func check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
		print("PASS ", description)
	else:
		failed += 1
		push_error("FAIL " + description)


func _finish() -> void:
	print("Sobral showcase: %d passed, %d failed" % [passed, failed])
	quit(int(failed > 0))
