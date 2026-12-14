extends SceneTree

const SCENE_PATH := "res://v3/showcases/act1_hogwarts_a/act1_hogwarts_showcase.tscn"

var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_verify")


func _verify() -> void:
	var packed := load(SCENE_PATH) as PackedScene
	_check(packed != null, "showcase scene loads")
	if packed == null:
		quit(1)
		return
	var room := packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame

	var triangles := 0
	for part in ["Dome", "Orrery", "Telescope", "Study"]:
		var count := _triangles(room.get_node(part))
		_check(count > 1000, "%s contains detailed imported mesh geometry" % part)
		triangles += count
	_check(triangles > 15000, "imported geometry exceeds 15,000 triangles")
	var atmosphere := room.get_node("Atmosphere") as WorldEnvironment
	_check(atmosphere.environment.sky.sky_material is ShaderMaterial, "procedural sky shader is bound")
	_check(atmosphere.environment.volumetric_fog_enabled, "volumetric fog enabled")
	_check(atmosphere.environment.tonemap_mode == Environment.TONE_MAPPER_ACES, "ACES tonemapping")
	_check(atmosphere.environment.glow_enabled, "HDR glow enabled")
	var shafts := room.get_node("Moonbeams").get_children()
	_check(shafts.size() == 3, "three layered moonbeams")
	for shaft in shafts:
		_check(shaft.material_override is ShaderMaterial and shaft.material_override.shader != null,
			"%s has the shaft shader" % shaft.name)
	_check(room.get_node("MoonKey").shadow_enabled, "moon key casts shadows")
	_check(room.get_node("LampLight").shadow_enabled, "oil lamp casts shadows")
	_check(room.get_node("OrrerySunLight").shadow_enabled, "sun projects moving shadows")
	for particles in room.find_children("*", "GPUParticles3D", true, false):
		_check(particles.amount > 0 and particles.draw_pass_1 != null
			and particles.process_material is ParticleProcessMaterial, "%s emits" % particles.name)
	_check(room.find_children("*", "GPUParticles3D", true, false).size() == 6,
		"two indoor and four exterior particle systems")

	var camera := room.get_node("Camera") as Camera3D
	_check(camera.attributes is CameraAttributesPractical, "practical camera optics")
	var distinct_positions: Array[Vector3] = []
	for i in range(5):
		_key(room, KEY_1 + i)
		room.call("_process", 3.0)
		_check(room.get("preset_index") == i, "number key reaches preset %d" % (i + 1))
		_check(not distinct_positions.has(camera.position), "preset %d has a distinct camera position" % (i + 1))
		distinct_positions.append(camera.position)
	_check(camera.attributes.dof_blur_far_enabled, "desk uses shallow focus")
	_key(room, KEY_SPACE)
	room.call("_process", 10.0)
	_check(room.get("preset_index") == 0, "tour wraps around all five presets")
	_key(room, KEY_SPACE)
	var shutter := room.find_child("Shutter", true, false) as Node3D
	var azimuth := room.find_child("TelescopeAzimuth", true, false) as Node3D
	var start_shutter := shutter.rotation.x
	var start_telescope := azimuth.rotation.y
	_key(room, KEY_R)
	room.call("_process", 1.2)
	_check(not is_equal_approx(shutter.rotation.x, start_shutter), "R moves shutter")
	_check(not is_equal_approx(azimuth.rotation.y, start_telescope), "R moves telescope")
	var rotor := room.find_child("OrreryRotor", true, false) as Node3D
	var start_rotor := rotor.rotation.y
	_key(room, KEY_O)
	room.call("_process", 1.2)
	_check(absf(rotor.rotation.y - start_rotor) > 0.1, "O drives brass rings")
	_key(room, KEY_2)
	room.call("_process", 4.0)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = camera.unproject_position(Vector3(-1.30, 2.40, -0.76))
	press.pressed = true
	room.call("_unhandled_input", press)
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(110, 0)
	var goal: float = room.get("phase_goal")
	room.call("_unhandled_input", drag)
	_check(float(room.get("phase_goal")) > goal + 1.0, "dragging the orrery turns its rings")
	room.free()
	_verify_capture_conflict("index.md")
	_verify_capture_conflict("05-einsteins-1915-desk.png")
	print("Cambridge showcase: %d/%d checks passed, %d imported triangles" % [checks - failures, checks, triangles])
	quit(1 if failures > 0 else 0)


func _verify_capture_conflict(filename: String) -> void:
	var directory := DirAccess.create_temp("cambridge-capture-test")
	var destination := directory.get_current_dir()
	var path := destination.path_join(filename)
	var original := "Keep the reviewer's copy of %s.\n" % filename
	var fixture := FileAccess.open(path, FileAccess.WRITE)
	fixture.store_string(original)
	fixture.close()
	var output := []
	var result := OS.execute(OS.get_executable_path(), ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), SCENE_PATH, "--", "--capture-dir", destination],
		output, true)
	_check(result == 1 and "\n".join(PackedStringArray(output)).contains("Capture would overwrite " + path),
		"capture refuses the existing %s" % filename)
	_check(FileAccess.get_file_as_string(path) == original, "capture preserves the existing %s" % filename)


func _triangles(part: Node) -> int:
	var total := 0
	for child in part.find_children("*", "MeshInstance3D", true, false):
		var mesh := (child as MeshInstance3D).mesh as ArrayMesh
		for surface in mesh.get_surface_count():
			var index_count := mesh.surface_get_array_index_len(surface)
			var vertex_count := mesh.surface_get_array_len(surface)
			total += floori((index_count if index_count > 0 else vertex_count) / 3.0)
	return total


func _key(room: Node, code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code as Key
	event.pressed = true
	room.call("_unhandled_input", event)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
