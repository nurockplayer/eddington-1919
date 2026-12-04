extends SceneTree
## Exercise the standalone Príncipe bench through window input.

const SCENE := "res://scenes/v2/comparator_bench.tscn"
const Sim := preload("res://scripts/eclipse_sim.gd")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not ResourceLoader.exists(SCENE):
		printerr("Comparator debug scene missing: ", SCENE)
		quit(1)
		return
	var settings := "res://.godot/v2-comparator-%d.cfg" % OS.get_process_id()
	OS.set_environment("EDD_SETTINGS_PATH", settings)
	for route in ["click", "drag", "keyboard", "controller", "reduced"]:
		await _measure(route)
	DirAccess.remove_absolute(settings)
	print("v2 comparator: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures != 0))


func _measure(route: String) -> void:
	GameSettings.reduced_motion = route == "reduced"
	assert(GameSettings.save_settings() == OK)
	var bench = load(SCENE).instantiate()
	root.add_child(bench)
	await process_frame
	var dial := snappedf(bench._sim.plates[0].value, 0.02)
	var mouse := route in ["click", "drag"]
	if mouse:
		var tray: Vector2 = bench._seat_button.get_global_rect().get_center()
		_mouse(tray, true)
		if route == "drag":
			_motion(bench.to_global(bench.SEAT))
		_mouse(bench.to_global(bench.SEAT) if route == "drag" else tray, false)
	else:
		_action(route, KEY_ENTER, JOY_BUTTON_A)
	_check(bench._seated and bench._negative.visible, route + " seats the usable eclipse plate")
	if mouse:
		_click(bench._blink_button.get_global_rect().get_center())
	else:
		_action(route, KEY_B, JOY_BUTTON_X)
	_check(bench._oxford and bench._negative.texture == bench._oxford_print, route + " blinks to Oxford")
	if mouse:
		_click(bench._blink_button.get_global_rect().get_center())
	else:
		_action(route, KEY_B, JOY_BUTTON_X)
	_check(not bench._oxford, route + " blinks back to the eclipse")
	_check(bench._comparison.visible == GameSettings.reduced_motion, route + " comparison visibility")
	if bench._comparison.visible:
		_check(bench._comparison.texture == bench._eclipse_print and bench._negative.texture == bench._oxford_print,
			"Reduced motion displays both plates together")
	if GameSettings.reduced_motion:
		_check(bench._glass.position == bench.SEAT, "Reduced motion seats the plate immediately")
	if mouse:
		var at := func(angle: float) -> Vector2:
			return bench.to_global(bench.WHEEL + Vector2.from_angle(angle) * 50.0)
		_mouse(at.call(0.0), true)
		for step in range(1, 13):
			_motion(at.call(bench.WHEEL_SWEEP * dial / 3.5 * step / 12.0))
		_mouse(at.call(bench.WHEEL_SWEEP * dial / 3.5), false)
		_click(bench._record_button.get_global_transform() * (bench._record_button.size * 0.5))
	else:
		_action(route, KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
		_check(root.gui_get_focus_owner() == bench._wheel_control, route + " reaches the wheel")
		for step in roundi(dial / 0.02):
			_action(route, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
		_action(route, KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
		_action(route, KEY_ENTER, JOY_BUTTON_A)
	var main := Sim.new(bench.SEED)
	var plate: Dictionary = bench._sim.plates[0].duplicate()
	plate.reading = main.reading_for_value(dial)
	var expected := main.measurement(plate)
	_check(is_equal_approx(bench._dial, dial), route + " turns the wheel to the target")
	_check(bench._recorded.has("value") and is_equal_approx(bench._recorded.value, expected.value)
		and is_equal_approx(bench._recorded.sigma, expected.sigma), route + " records main's reading and ±1σ")
	if GameSettings.reduced_motion:
		_check(bench._ink_progress == 1.0, "Reduced motion draws the complete entry immediately")
	root.remove_child(bench)
	bench.queue_free()


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: ", message)


func _click(point: Vector2) -> void:
	_mouse(point, true)
	_mouse(point, false)


func _mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)


func _motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _action(route: String, key: Key, button: JoyButton) -> void:
	var event: InputEvent
	if route == "controller":
		event = InputEventJoypadButton.new()
		event.button_index = button
	else:
		event = InputEventKey.new()
		event.keycode = key
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate() as InputEvent
	release.pressed = false
	root.push_input(release, true)
