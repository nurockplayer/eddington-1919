extends SceneTree

const SCENE := "res://v3/acts/sobral_archive/scenes/sobral_table.tscn"

var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not ResourceLoader.exists(SCENE, "PackedScene"):
		printerr("FAIL: the Sobral archive scene is missing")
		quit(1)
		return

	var archive = load(SCENE).instantiate()
	root.add_child(archive)
	await physics_frame
	await process_frame

	var cases := [
		[0.0, 1.98, 0.12, &"rigorous_exclusion"],
		[0.25, 1.77, 0.107331262920, &"partial_weight"],
		[0.5, 1.63, 0.097979589711, &"partial_weight"],
		[1.0, 1.455, 0.084852813742, &"all_plates_equal"],
	]
	for sample in cases:
		archive.set_astro_weight(sample[0])
		var result: Vector2 = archive.combined_measurement()
		_check(absf(result.x - sample[1]) < 0.000001, "deflection at %s" % sample[0])
		_check(absf(result.y - sample[2]) < 0.000001, "probable error at %s" % sample[0])
		_check(archive.methodological_stance() == sample[3], "stance at %s" % sample[0])

	var plate := archive.get_node("Lightbox/Negative") as MeshInstance3D
	var material := plate.material_override as ShaderMaterial
	_check(not material.get_shader_parameter("astrograph"), "starts with the 4-inch plate")
	_check(not material.get_shader_parameter("july"), "starts on the May eclipse")
	_key(KEY_2)
	_check(material.get_shader_parameter("astrograph"), "2 moves the astrograph under the loupe")
	_key(KEY_SPACE)
	_check(material.get_shader_parameter("july"), "Space blinks to July")
	_key(KEY_1)
	_check(not material.get_shader_parameter("astrograph"), "1 returns the 4-inch plate")
	_check(material.get_shader_parameter("july"), "switching instruments preserves July")
	_key(KEY_SPACE)
	_check(not material.get_shader_parameter("july"), "Space blinks back to May")

	var seat := archive.get_node("Seat") as Camera3D
	var register := archive.get_node("Register") as Node3D
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = seat.unproject_position(register.to_global(Vector3(-0.44, 0.075, 0)))
	press.pressed = true
	root.push_input(press, true)
	var drag := InputEventMouseMotion.new()
	drag.position = seat.unproject_position(register.to_global(Vector3(0, 0.075, 0)))
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag, true)
	_check(is_equal_approx(archive.astro_weight, 0.5), "dragging the brass register reaches half-weight")
	_check("1.630″" in archive.get_node("Calculation").text, "the ledger follows the physical weight")
	press.pressed = false
	root.push_input(press, true)

	var filed: Array[Dictionary] = []
	archive.stance_recorded.connect(func(record: Dictionary) -> void: filed.append(record))
	archive.set_astro_weight(0.25)
	_key(KEY_ENTER)
	archive.set_astro_weight(0.5)
	var record: Dictionary = archive.ledger_record
	_check(filed.size() == 1 and filed[0] == record, "Enter files the ledger for the finale")
	_check(record.get("astro_weight") == 0.25 and record.get("stance") == &"partial_weight",
		"filed stance retains the chosen weight when the experiment continues")

	archive.set_astro_weight(0.95)
	_key(KEY_RIGHT)
	await physics_frame
	await process_frame
	var grip := register.to_global(Vector3(0.44, 0.1225, 0.061))
	_click(seat.unproject_position(grip))
	_key(KEY_ENTER)
	_check(archive.astro_weight == 1.0 and archive.ledger_record.get("stance") == &"all_plates_equal",
		"a stationary click on the raised grip preserves and files equal weight")

	var lightbox := archive.get_node("Lightbox") as Node3D
	var heel := lightbox.to_global(Vector3(0.483, 0.107, 0))
	_click(seat.unproject_position(heel))
	_check(material.get_shader_parameter("july"), "clicking the loupe heel blinks from May to July")

	print("Sobral archive: %d/%d checks passed" % [checks - failures, checks])
	quit(1 if failures else 0)


func _click(position: Vector2) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = position
	button.pressed = true
	root.push_input(button, true)
	button.pressed = false
	root.push_input(button, true)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	root.push_input(event, true)


func _check(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", detail)
