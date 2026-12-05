extends SceneTree

const SCENE := "res://v3/acts/october_court/scenes/october_court.tscn"

var passed := 0
var failed := 0
var transitions := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect(ResourceLoader.exists(SCENE), "October court scene is available")
	if failed:
		_finish()
		return
	var scene: Node3D = load(SCENE).instantiate()
	scene.reduced_motion = true
	scene.locale = "en"
	root.add_child(scene)
	scene.ready_for_burlington_house.connect(func() -> void: transitions += 1)
	await physics_frame

	for language in ["en", "ja", "zh_TW", "ko"]:
		var text: Dictionary = scene.COPY[language]
		var complete: bool = text.size() == scene.COPY.en.size()
		for key in scene.COPY.en:
			complete = complete and text.has(key) and not str(text.get(key, "")).strip_edges().is_empty()
		_expect(complete, "%s has the complete desk and letter copy" % language)
	_expect(scene.COPY.ko.letter != scene.COPY.en.letter, "Kit's letter has localized copy")
	_expect(is_equal_approx(scene.weighted_summary("set_aside"), 1.795), "The disputed series is set aside")
	_expect(is_equal_approx(scene.weighted_summary("equal"), 4.52 / 3.0), "Equal stance includes the 0.93″ reduction")
	_expect(is_equal_approx(scene.weighted_summary("remeasure"), 1.795), "Remeasurement defers the disputed series")
	_expect(is_equal_approx(scene.weighted_summary("discard"), 1.795), "Discard keeps the two principal values")

	await _click(scene, "Desk/Pen")
	await _click(scene, "Desk/Cover")
	_expect(transitions == 0 and not scene.signed, "The pen cannot sign the empty packet")
	for i in range(3):
		await _click(scene, "Desk/Card%d" % i)
		await _click(scene, "Desk/Slot%d" % i)
	_expect(scene.placed.size() == 3, "All three distinct cards seat through 3D picking")
	_expect(scene.get_node("Desk/Summary/Ink/Line2").visible, "The final contribution draws its ink line")
	await _click(scene, "Desk/Telegram")
	_expect(scene.get_node("Desk/Summary/Result").text.contains("1.51″"), "The telegram stance updates the visible summary")
	await _click(scene, "Desk/Pen")
	await _click(scene, "Desk/Cover")
	_expect(transitions == 0, "Three cards alone cannot sign the packet")

	await _click(scene, "Desk/Letter")
	_expect(not scene.letter_opened, "The sealed letter requires the opener")
	await _click(scene, "Desk/Opener")
	await _click(scene, "Desk/Letter")
	_expect(scene.letter_opened and not scene.is_busy(), "Reduced motion opens the letter immediately")
	_expect(is_zero_approx(scene.get_node("Desk/Letter/Fold").rotation.x), "Reduced motion leaves the paper unfolded")
	_expect(scene.get_node("Captions/Letter").text == scene.COPY.en.letter, "The open letter cues Kit's cinema beat")
	await _click(scene, "Desk/Pen")
	await _click(scene, "Desk/Cover")
	_expect(scene.signed and transitions == 1, "The completed packet signs and emits the handoff")
	await _click(scene, "Desk/Cover")
	_expect(transitions == 1, "The handoff fires once")
	scene.free()

	scene = load(SCENE).instantiate()
	scene.reduced_motion = false
	scene.locale = "ja"
	root.add_child(scene)
	await physics_frame
	await _click(scene, "Desk/Opener")
	await _click(scene, "Desk/Letter")
	_expect(scene.is_busy() and not scene.letter_opened, "Standard motion animates the cut and unfold")
	await create_timer(1.25).timeout
	_expect(scene.letter_opened and not scene.is_busy(), "The letter reaches the same open state after the animation")
	await _click(scene, "Desk/Pen")
	await _click(scene, "Desk/Cover")
	_expect(not scene.signed, "Opening the letter alone cannot sign the packet")
	scene.free()
	_finish()


func _click(scene: Node3D, path: NodePath) -> void:
	var target: Node3D = scene.get_node(path)
	var camera: Camera3D = scene.get_node("Camera")
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = camera.unproject_position(target.global_position)
	scene._unhandled_input(event)
	await physics_frame
	await physics_frame


func _expect(condition: bool, description: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", description)


func _finish() -> void:
	print("October court: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)
