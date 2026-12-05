extends SceneTree

const SCENE := "res://v3/acts/tribunal_1918/scenes/tribunal_desk.tscn"
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(condition: bool, description: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", description)


func mouse_button(desk: Node3D, point: Vector3, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = desk.get_viewport().get_camera_3d().unproject_position(point)
	desk._unhandled_input(event)


func _run() -> void:
	var packed := load(SCENE) as PackedScene
	if packed == null:
		expect(false, "the standalone tribunal desk loads")
		quit(1)
		return

	var desk = packed.instantiate()
	root.add_child(desk)
	expect(not desk.press_stamp() and not desk.select_stance(0), "the dossier starts locked")
	expect(not desk.inspect_document(1) and not desk.inspect_document(2), "later files cannot be read first")
	for index in range(3):
		mouse_button(desk, desk.folios[index].global_position + Vector3.UP * 0.006, true)
		expect(desk.inspected_count == index + 1 and desk.reading_index == index,
			"clicking dossier %d opens the expected leaf" % (index + 1))
		await create_timer(0.32).timeout
		desk.close_document()
		await create_timer(0.32).timeout
		if index == 1:
			expect(not desk.press_stamp() and not desk.select_stance(1),
				"Dyson's appeal alone leaves the conscience leaf and stance outstanding")

	expect(not desk.press_stamp(), "all three documents still require a signed declaration")
	var slip: Node3D = desk.declarations[0]
	var slip_home := slip.position
	mouse_button(desk, slip.global_position, true)
	mouse_button(desk, slip.global_position, false)
	expect(desk.stance == &"" and slip.position.is_equal_approx(slip_home),
		"releasing a declaration off the blotter puts it back")
	mouse_button(desk, slip.global_position, true)
	mouse_button(desk, Vector3(-0.14, 0.777, 0.13), false)
	expect(desk.stance == &"science_above_borders" and slip.position.distance_to(slip_home) > 0.1,
		"dropping the science declaration on the blotter files the physical slip")
	expect(not desk.begin_armistice(), "the Armistice cannot start before stamping")
	mouse_button(desk, Vector3(0.543, 0.825, -0.2), true)
	expect(desk.stamped and not desk.imprint.visible, "clicking the stamp starts above clean paper")
	expect(not desk.press_stamp() and not desk.select_stance(1), "the stamp seals the chosen stance")
	await create_timer(0.9).timeout
	expect(desk.imprint.visible and desk.imprint.modulate.a > 0.95 and desk.newspaper.visible,
		"the crimson imprint is complete and the clipping is available")
	var window_light := desk.get_node("WindowLight") as Light3D
	var initial_color := window_light.light_color
	mouse_button(desk, desk.newspaper.global_position, true)
	expect(desk.armistice and not desk.manifest.visible and window_light.light_color == initial_color,
		"opening the clipping starts the transition with the desk still in grey light")
	await create_timer(2.3).timeout
	expect(window_light.light_color.r > window_light.light_color.b and desk.manifest.visible
		and is_equal_approx(desk.manifest.position.y, 0.777)
		and is_equal_approx(float(desk.window_material.get_shader_parameter("rain")), 0.28),
		"autumn light warms the desk, rain recedes, and the manifest lands")
	desk.queue_free()

	var still = packed.instantiate()
	still.reduced_motion = true
	root.add_child(still)
	still.inspect_document(0)
	expect(still.folios[0].global_position.distance_to(still.get_viewport().get_camera_3d()
		.global_position) < 0.4, "reduced motion presents the open leaf immediately")
	still.close_document()
	for index in [1, 2]:
		still.inspect_document(index)
		still.close_document()
	expect(still.select_stance(1) and still.stance == &"quaker_conscience_first",
		"the Quaker declaration is independently selectable")
	expect(still.press_stamp() and still.imprint.visible and still.newspaper.visible,
		"reduced motion stamps immediately and still reveals the imprint")
	expect(still.begin_armistice() and still.manifest.visible
		and is_equal_approx(still.manifest.position.y, 0.777)
		and float(still.window_material.get_shader_parameter("motion")) == 0.0,
		"reduced motion ends at the same manifest and holds the rain still")
	still.queue_free()

	print("Tribunal 1918: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
