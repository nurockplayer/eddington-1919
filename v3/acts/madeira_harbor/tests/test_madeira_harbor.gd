extends SceneTree

const MADEIRA := "res://v3/acts/madeira_harbor/scenes/madeira_table.tscn"
const CONTROLLER := "res://v3/acts/madeira_harbor/madeira_controller.gd"

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not ResourceLoader.exists(MADEIRA, "PackedScene") or not ResourceLoader.exists(CONTROLLER, "GDScript"):
		_expect(false, "the standalone Madeira scene and its controller exist")
		_finish()
		return

	var scene = load(MADEIRA).instantiate()
	root.add_child(scene)
	scene.reduced_motion = true
	var confirmed: Array[bool] = []
	scene.expedition_split_confirmed.connect(func() -> void: confirmed.append(true))

	_expect(scene.manifest() == [[1, 1], [1, 1], [2, 2]], "one pair secured per crate, two loose pairs")
	_key(scene, KEY_1)
	_key(scene, KEY_S)
	_key(scene, KEY_RIGHT)
	_expect(scene.manifest() == [[1, 1], [1, 1], [2, 2]], "allocation waits for chart inspection")
	_expect(confirmed.is_empty(), "uninspected chart blocks departure")

	await physics_frame
	await physics_frame
	var camera := scene.get_node("Seat") as Camera3D
	var chart := scene.get_node("Chart") as Node3D
	_mouse(scene, camera.unproject_position(chart.global_position + Vector3(0, 0.006, -0.09)), true)
	_expect(scene.get_node("Chart/DysonNote").visible, "inspect reveals the chart's weather-risk note")
	_key(scene, KEY_1)
	var sobral := scene.get_node("Sobral") as Node3D
	_mouse(scene, camera.unproject_position(sobral.global_position + Vector3(0, 0.021, 0)), true)
	_key(scene, KEY_RIGHT)
	_expect(confirmed.is_empty(), "unpacked supplies block departure")
	_key(scene, KEY_2)
	_key(scene, KEY_S)
	_key(scene, KEY_3)
	_key(scene, KEY_P)
	_key(scene, KEY_RIGHT)
	_expect(confirmed.is_empty(), "an unpacked calibration tag blocks departure")
	_key(scene, KEY_4)
	_key(scene, KEY_P)
	_expect(scene.manifest() == [[3, 1], [1, 3], [0, 0]], "both types can be allocated asymmetrically")

	_key(scene, KEY_2)
	_key(scene, KEY_P)
	_expect(scene.manifest() == [[2, 1], [2, 3], [0, 0]], "reallocation conserves supplies and preserves both reserves")
	_key(scene, KEY_1)
	_key(scene, KEY_P)
	_expect(scene.manifest() == [[1, 1], [3, 3], [0, 0]], "a crate retains its fixed reserve when both loose canisters move")

	var water := scene.get_node("Water").material_override as ShaderMaterial
	_expect(water.get_shader_parameter("motion") == false, "reduced motion freezes water")
	var ruler := scene.get_node("Ruler") as Node3D
	var start := ruler.position
	await physics_frame
	await physics_frame
	var grab := camera.unproject_position(ruler.global_position + Vector3(0, 0.02, 0))
	_mouse(scene, grab, true)
	_mouse(scene, grab + Vector2(10, 0), false)
	_expect(confirmed.is_empty() and ruler.position == start, "an incomplete drag returns the ruler")
	_mouse(scene, grab, true)
	_mouse(scene, camera.unproject_position(ruler.global_position + Vector3(0.26, 0.02, 0)), false)
	_expect(confirmed.size() == 1, "sliding the ruler to the register emits confirmation")
	_expect(ruler.position.x > start.x + 0.20, "reduced motion puts the ruler at its final position immediately")
	_expect(scene.get_node("AnselmWhistle").playing, "departure starts the whistle sequence")
	_key(scene, KEY_RIGHT)
	_key(scene, KEY_1)
	_key(scene, KEY_S)
	_expect(confirmed.size() == 1 and scene.manifest() == [[1, 1], [3, 3], [0, 0]], "signed manifest is final")
	await create_timer(0.73).timeout
	_expect(scene.get_node("PortugalWhistle").playing, "the second ship answers the first whistle")

	scene.queue_free()
	await process_frame
	scene = load(MADEIRA).instantiate()
	root.add_child(scene)
	scene.reduced_motion = false
	_expect(scene.get_node("Water").material_override.get_shader_parameter("motion") == true, "standard motion animates water")
	scene.queue_free()
	await process_frame
	await _check_crate_nameplates()
	_finish()


func _check_crate_nameplates() -> void:
	for destination in range(2):
		var scene = load(MADEIRA).instantiate()
		root.add_child(scene)
		var crate := scene.get_node("Sobral" if destination == 0 else "Principe") as Node3D
		var camera := scene.get_node("Seat") as Camera3D
		_key(scene, KEY_ENTER)
		_key(scene, KEY_2)
		_key(scene, KEY_S if destination == 0 else KEY_P)
		_key(scene, KEY_3)
		await physics_frame
		await physics_frame
		var plate_center := crate.to_global(Vector3(0, 0.093, 0.136))
		_mouse(scene, camera.unproject_position(plate_center), true)
		_expect(scene.manifest()[destination] == [2, 2] and scene.manifest()[2] == [1, 1],
			"%s nameplate accepts the loose tag with tin 2 packed" % crate.name)
		scene.queue_free()
		await process_frame


func _key(scene: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = key
	scene._unhandled_input(event)


func _mouse(scene: Node, at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = pressed
	scene._unhandled_input(event)


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", description)


func _finish() -> void:
	print("Madeira Harbor: %d/%d passed" % [checks - failures, checks])
	quit(1 if failures else 0)
