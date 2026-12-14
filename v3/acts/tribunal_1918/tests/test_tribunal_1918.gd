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


func key_press(desk: Node3D, key: Key, shifted := false, physical: Key = KEY_NONE) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = physical
	event.pressed = true
	event.shift_pressed = shifted
	desk._unhandled_input(event)


func declaration_text_height(desk: Node3D, slip: Node3D) -> float:
	var camera := desk.get_viewport().get_camera_3d()
	for child in slip.get_children():
		if child is Label3D and "\n" in child.text:
			var top: Vector3 = child.global_position + child.global_basis.y * child.font_size * child.pixel_size
			return absf(camera.unproject_position(top).y - camera.unproject_position(child.global_position).y) \
				* 900.0 / desk.get_viewport().get_visible_rect().size.y
	return 0.0


func wait_for_paper_motion(desk: Node3D) -> void:
	if desk._paper_is_moving():
		await desk._paper_motion.finished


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
		await wait_for_paper_motion(desk)
		desk.close_document()
		await wait_for_paper_motion(desk)
		if index == 1:
			expect(not desk.press_stamp() and not desk.select_stance(1),
				"Dyson's appeal alone leaves the conscience leaf and stance outstanding")

	expect(not desk.press_stamp(), "all three documents still require a signed declaration")
	var slip: Node3D = desk.declarations[0]
	var slip_home := slip.position
	mouse_button(desk, slip.global_position, true)
	mouse_button(desk, slip.global_position, false)
	await wait_for_paper_motion(desk)
	expect(desk.stance == &"" and declaration_text_height(desk, slip) >= 16.0,
		"clicking the science declaration brings its statement into readable view without filing")
	mouse_button(desk, slip.global_position, true)
	mouse_button(desk, slip.global_position, false)
	await wait_for_paper_motion(desk)
	expect(slip.position.is_equal_approx(slip_home), "clicking the close-up returns the science slip")
	mouse_button(desk, slip.global_position, true)
	mouse_button(desk, slip.global_position + Vector3(0.0, 0.0, 0.07), false)
	expect(desk.stance == &"" and slip.position.is_equal_approx(slip_home),
		"releasing a declaration off the blotter puts it back")
	mouse_button(desk, slip.global_position, true)
	mouse_button(desk, Vector3(-0.14, 0.777, 0.13), false)
	expect(desk.stance == &"science_above_borders" and slip.position.distance_to(slip_home) > 0.1,
		"dropping the science declaration on the blotter files the physical slip")
	expect(not desk.begin_armistice(), "the Armistice cannot start before stamping")
	mouse_button(desk, Vector3(0.660, 0.781, -0.229), true)
	expect(not desk.stamped, "clicking the back-left ink pad corner leaves the declaration unsealed")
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
	var quaker: Node3D = still.declarations[1]
	var quaker_home := quaker.position
	key_press(still, KEY_5, true)
	expect(still.stance == &"" and declaration_text_height(still, quaker) >= 16.0,
		"Shift+5 immediately opens the readable Quaker statement in reduced motion without filing")
	key_press(still, KEY_ESCAPE)
	expect(quaker.position.is_equal_approx(quaker_home), "Escape returns the Quaker slip to its desk position")
	expect(still.select_stance(1) and still.stance == &"quaker_conscience_first",
		"the Quaker declaration is independently selectable")
	expect(still.press_stamp() and still.imprint.visible and still.newspaper.visible,
		"reduced motion stamps immediately and still reveals the imprint")
	expect(still.begin_armistice() and still.manifest.visible
		and is_equal_approx(still.manifest.position.y, 0.777)
		and float(still.window_material.get_shader_parameter("motion")) == 0.0,
		"reduced motion ends at the same manifest and holds the rain still")
	still.queue_free()

	var mac_desk = packed.instantiate()
	mac_desk.reduced_motion = true
	root.add_child(mac_desk)
	for index in range(3):
		mac_desk.inspect_document(index)
		mac_desk.close_document()
	for shortcut in [[KEY_DOLLAR, KEY_NONE, 0], [KEY_PERCENT, KEY_NONE, 1],
			[KEY_NONE, KEY_4, 0], [KEY_NONE, KEY_5, 1]]:
		key_press(mac_desk, shortcut[0], true, shortcut[1])
		expect(mac_desk.stance == &""
			and declaration_text_height(mac_desk, mac_desk.declarations[shortcut[2]]) >= 16.0,
			"shifted keycode %d and physical keycode %d open the intended declaration" % [shortcut[0], shortcut[1]])
		if mac_desk.reading_index != -1:
			mac_desk.close_document()
	key_press(mac_desk, KEY_5)
	expect(mac_desk.stance == &"quaker_conscience_first", "unshifted 5 files the Quaker declaration")
	# The turned handle rises 0.116 m above the Stamp origin.
	mouse_button(mac_desk, mac_desk.stamp.to_global(Vector3.UP * 0.116), true)
	expect(mac_desk.stamped, "clicking the visible brass knob top stamps the filed declaration")
	mac_desk.queue_free()
	await process_frame

	print("Tribunal 1918: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
