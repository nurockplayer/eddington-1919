extends SceneTree

const SCENE := preload("res://v3/tools/blender_gen/orrery_a/orrery_a.tscn")


func _initialize() -> void:
	call_deferred("_check_dial_fade")


func _check_dial_fade() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The dial fade test requires a windowed Godot run")
		quit(1)
		return

	var model := SCENE.instantiate() as Node3D
	var dial := model.get_node("Silvered degree dial") as MeshInstance3D
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1024, 1024)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	viewport.add_child(model)
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if instance != dial:
			instance.visible = false

	var camera := Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.01
	camera.far = 20.0
	viewport.add_child(camera)
	camera.make_current()
	var light := DirectionalLight3D.new()
	light.rotation_degrees.x = -45.0
	light.shadow_enabled = false
	viewport.add_child(light)
	var target := dial.global_transform * dial.get_aabb().get_center()
	var original := dial.get_surface_override_material(1) as ShaderMaterial
	var neutral := original.duplicate() as ShaderMaterial
	var flat := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	flat.fill(Color(0.69, 0.69, 0.69, 1.0))
	var flat_roughness := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	flat_roughness.fill(Color(0.0, 0.32, 0.0, 1.0))
	var flat_normal := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	flat_normal.fill(Color(0.5, 0.5, 1.0, 1.0))
	neutral.set_shader_parameter("engraving", ImageTexture.create_from_image(flat))
	neutral.set_shader_parameter("cut_roughness", ImageTexture.create_from_image(flat_roughness))
	neutral.set_shader_parameter("cut_normal", ImageTexture.create_from_image(flat_normal))

	var passed := true
	for angle: float in [15.0, 30.0]:
		var direction := Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(angle))
		var near_actual := await _render_dial(viewport, camera, target, direction, 0.45, dial, original)
		var near_neutral := await _render_dial(viewport, camera, target, direction, 0.45, dial, neutral)
		var far_actual := await _render_dial(viewport, camera, target, direction, 1.2, dial, original)
		var far_neutral := await _render_dial(viewport, camera, target, direction, 1.2, dial, neutral)
		var near_delta := _max_image_delta(near_actual, near_neutral)
		var far_delta := _max_image_delta(far_actual, far_neutral)
		var angle_passed := near_delta >= 4.0 and far_delta <= 2.0
		print("%s: dial fade at %.0f° (near %.1f, far %.1f)" % [
			"PASS" if angle_passed else "FAIL", angle, near_delta, far_delta])
		passed = passed and angle_passed
	quit(0 if passed else 1)


func _render_dial(viewport: SubViewport, camera: Camera3D, target: Vector3,
		direction: Vector3, distance: float, dial: MeshInstance3D,
		material: ShaderMaterial) -> Image:
	camera.position = target + direction * distance
	camera.look_at(target)
	dial.set_surface_override_material(1, material)
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _max_image_delta(left: Image, right: Image) -> float:
	var largest := 0.0
	var a := left.get_data()
	var b := right.get_data()
	for i in range(0, a.size(), 4):
		largest = maxf(largest, maxf(absf(float(a[i]) - b[i]), maxf(absf(float(a[i + 1]) - b[i + 1]), absf(float(a[i + 2]) - b[i + 2]))))
	return largest
