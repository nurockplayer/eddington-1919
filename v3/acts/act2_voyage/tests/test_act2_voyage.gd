extends SceneTree

const CABIN := "res://v3/acts/act2_voyage/scenes/voyage_cabin.tscn"
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	check(ResourceLoader.exists(CABIN), "standalone cabin scene exists")
	if failed:
		finish()
		return

	var cabin = load(CABIN).instantiate()
	root.add_child(cabin)
	cabin.set_process(false)
	var camera: Camera3D = cabin.get_viewport().get_camera_3d()
	var plate: ShaderMaterial = cabin.get_node("%StarPlate").material_override
	var carriage: Node3D = cabin.get_node("%Comparator/Carriage")
	var lever: Node3D = cabin.get_node("%Comparator/Selector")
	var stars: PackedVector3Array = plate.get_shader_parameter("stars")
	var initial_view := camera.position
	check(stars.size() == 13 and Vector2(stars[0].x, stars[0].y).is_equal_approx(Vector2(0.026, -0.200)),
		"plate receives the thirteen Table I stars in 50-arcminute units")
	check(cabin.detent == 0 and is_zero_approx(cabin.deflection_at_radius(1.0)),
		"initial Flat reading is zero")
	var flat_lens_x := carriage.position.x
	var flat_lever_x := lever.position.x
	var flat_center: float = plate.get_shader_parameter("lens_center_x")

	var handle := camera.unproject_position(lever.get_node("Grip").global_position)
	cabin._input(mouse_button(MOUSE_BUTTON_WHEEL_UP, handle, true))
	check(cabin.detent == 1 and is_equal_approx(cabin.deflection_at_radius(1.0), 0.87),
		"scrolling the instrument selects Newton at 0.87 arcseconds")
	check(carriage.position.x > flat_lens_x and lever.position.x > flat_lever_x
		and float(plate.get_shader_parameter("lens_center_x")) > flat_center,
		"Newton moves the lens, lever and optical aperture together")

	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.pressed = true
	cabin._input(press)
	check(camera.position != initial_view, "Space leans the seated eye over the chart")
	handle = camera.unproject_position(lever.get_node("Grip").global_position)
	var destination := camera.unproject_position(lever.get_node("Grip").global_position
		+ cabin.get_node("%Comparator").global_basis.x * 0.13)
	cabin._input(mouse_button(MOUSE_BUTTON_LEFT, handle, true))
	var drag := InputEventMouseMotion.new()
	drag.position = destination
	drag.relative = destination - handle
	cabin._input(drag)
	cabin._input(mouse_button(MOUSE_BUTTON_LEFT, destination, false))
	check(cabin.detent == 2 and is_equal_approx(cabin.deflection_at_radius(1.0), 1.75),
		"dragging the lever selects Einstein at 1.75 arcseconds")
	check(is_equal_approx(cabin.deflection_at_radius(2.0), 0.875)
		and is_equal_approx(cabin.deflection_at_radius(4.0), 0.4375),
		"physical deflection falls as inverse radius")
	check(is_equal_approx(float(plate.get_shader_parameter("scaled_deflection")),
		cabin.deflection_at_radius(1.0) * 400.0 * 0.314 / 3000.0),
		"plate receives the marked 400-times display displacement in chart units")
	cabin._input(mouse_button(MOUSE_BUTTON_WHEEL_UP, destination, true))
	check(cabin.detent == 2, "scrolling at the end of the rail retains Einstein")

	var ship: Node3D = cabin.get_node("%Ship")
	var gimbal: Node3D = cabin.get_node("%Lamp/OuterGimbal")
	var ocean: MeshInstance3D = cabin.get_node("%Atlantic")
	var waves: ShaderMaterial = ocean.material_override
	cabin.reduced_motion = false
	cabin.step_motion(1.0)
	check(absf(ship.rotation.x) > 0.001 and absf(ship.rotation.z) > 0.001
		and absf(gimbal.rotation.x) > 0.001 and not ship.is_ancestor_of(ocean),
		"ship rolls and pitches against the fixed ocean while the gimbal compensates")
	cabin.reduced_motion = true
	cabin.step_motion(1.0)
	var phase: float = waves.get_shader_parameter("sea_time")
	cabin.step_motion(1.0)
	check(ship.rotation.is_zero_approx() and gimbal.rotation.is_zero_approx()
		and is_equal_approx(float(waves.get_shader_parameter("sea_time")), phase),
		"reduced motion levels the cabin and freezes the water phase")
	check(cabin.detent == 2, "reduced motion preserves the optical selection")
	cabin.free()
	finish()


func mouse_button(button: MouseButton, position: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = position
	event.pressed = pressed
	return event


func check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", description)


func finish() -> void:
	print("Act 2 voyage: %d passed, %d failed" % [passed, failed])
	quit(int(failed > 0))
