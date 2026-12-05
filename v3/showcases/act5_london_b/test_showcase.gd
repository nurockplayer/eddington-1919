extends SceneTree

const ROOT := "res://v3/showcases/act5_london_b/"
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", description)


func _triangles(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		for surface in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			count += (indices.size() if not indices.is_empty() else vertices.size()) / 3
	for child in node.get_children():
		count += _triangles(child)
	return count


func _key(showcase: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	showcase._input(event)


func _run() -> void:
	var script_path := ROOT + "act5_london_b_showcase.gd"
	_expect(ResourceLoader.exists(script_path), "showcase script exists")
	if failures:
		quit(1)
		return
	var entry: GDScript = load(script_path)
	var caller := "/tmp/Act 5 comparison"
	_expect(entry._capture_directory(".", caller) == caller, "relative capture directory uses caller's working directory")
	_expect(entry._capture_directory("/tmp/Act 5 frames", caller) == "/tmp/Act 5 frames", "absolute capture directory is preserved")
	var showcase: Node = entry.get_script_constant_map()["Hall"].new()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	root.add_child(viewport)
	viewport.add_child(showcase)
	await process_frame

	var total_triangles := 0
	var total_bytes := FileAccess.get_size(ROOT + "tools/newton_canvas.jpg")
	for file in ["rotunda", "newton", "magic_lantern", "screens"]:
		var path: String = ROOT + "assets/" + file + ".glb"
		var model: PackedScene = load(path)
		_expect(model != null, file + " imports")
		if model:
			var instance := model.instantiate()
			var triangles := _triangles(instance)
			_expect(triangles > 0, file + " has triangles")
			total_triangles += triangles
			instance.free()
			total_bytes += FileAccess.get_size(path)
	_expect(total_triangles > 15_000, "hero geometry exceeds 15,000 triangles")
	_expect(total_bytes <= 35_000_000, "binary assets fit 35 MB")
	var volumes: Array[Node] = showcase.find_children("ProjectionBeam*", "FogVolume", true, false)
	_expect(volumes.size() == 2, "two FogVolume projection cones")
	for volume in volumes:
		_expect(volume.material is ShaderMaterial and volume.material.shader.resource_path.ends_with("beam.gdshader"),
			"projection uses the conical fog shader")
	_expect(showcase.find_children("ProjectionDust*", "GPUParticles3D", true, false).size() == 2,
		"two GPU dust emitters")
	_expect(showcase.environment.volumetric_fog_enabled, "volumetric fog enabled")

	_expect(showcase.slide_index == 0 and showcase.slide_title.text == "1915 Berlin Letter", "opening letter")
	_expect(showcase.reference_value.text == "0.87″", "Newtonian reference remains on the left")
	for slide in [["Príncipe", "1.61″"], ["Sobral", "1.98″"], ["Relativity Confirmed", "1.75″"]]:
		_key(showcase, KEY_RIGHT)
		_expect(showcase.slide_title.text == slide[0] and showcase.slide_value.text == slide[1], slide[0])
	_key(showcase, KEY_SPACE)
	_expect(showcase.slide_index == 0, "Space wraps to the opening slide")
	_key(showcase, KEY_LEFT)
	_expect(showcase.slide_index == 3, "Left wraps backward to the verdict")
	_key(showcase, KEY_4)
	var verdict_camera: Camera3D = showcase.camera
	var frame := Rect2(Vector2.ZERO, Vector2(viewport.size))
	for x in [-8.275, 8.275]:
		for y in [2.115, 4.985]:
			var pixel := verdict_camera.unproject_position(Vector3(x, y, -8.387))
			_expect(frame.has_point(pixel), "camera 4 fits screen corner (%s, %s) at 1920×1080" % [x, y])

	_expect(not showcase.finale and not showcase.sky_material.get_shader_parameter("cosmic"),
		"opening skylight shows London fog")
	_key(showcase, KEY_E)
	_expect(showcase.finale and showcase.sky_material.get_shader_parameter("cosmic") and showcase.skylight.light_energy > 0.0,
		"E clears the sky and lights the hall")
	_expect(showcase.camera_index == 4, "finale cuts to the skylight")

	var poses: Dictionary = {}
	for index in range(5):
		_key(showcase, (KEY_1 + index) as Key)
		_expect(showcase.camera_index == index, "camera key %d" % (index + 1))
		poses[showcase.camera.transform] = true
	_expect(poses.size() == 5, "five distinct camera poses")
	viewport.queue_free()
	await process_frame
	print("%d/%d checks passed · %d triangles · %d binary bytes" % [checks - failures, checks, total_triangles, total_bytes])
	quit(1 if failures else 0)
