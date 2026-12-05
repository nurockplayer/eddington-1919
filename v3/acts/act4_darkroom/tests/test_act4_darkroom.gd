extends SceneTree

const ROOM := "res://v3/acts/act4_darkroom/scenes/darkroom_room.tscn"
const MORSE := ".---- .-.-.- --... ..... / . .. -. ... - . .. -."
var _failures := 0
var _passed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(ROOM) as PackedScene
	_check(packed != null, "Act 4 room loads")
	if packed == null:
		_finish()
		return
	var room := packed.instantiate()
	root.add_child(room)
	await physics_frame
	await physics_frame
	var bench := room.get_node("BenchMount/Bench") as Node3D
	var camera := get_root().get_camera_3d()
	_check(bench.scene_file_path == "res://slice3d/scenes/bench.tscn"
		and camera == bench.get_node("Rig/Camera3D"), "Original interactive bench is mounted")
	_check(not bench.get_node("WallBacking").visible, "Room replaces the bench backdrop")
	_check(room.get_node("Architecture/Window/RainGlass").material_override.shader.resource_path
		.ends_with("/rain_window.gdshader"), "Window carries the live rain shader")
	var red := room.get_node("Architecture/DevelopingRoom/Safelight") as Light3D
	_check(red.light_cull_mask & bench.get_node("BenchTop").layers == 0,
		"Developing-room safelight cannot illuminate the bench")
	var key := room.get_node("BenchMount/Telegraph")
	key.set_process(false)
	var lever := key.get_node("Model/Lever") as Node3D
	var reel := key.get_node("Model/Reel") as Node3D
	var spark := key.get_node("Spark") as OmniLight3D
	var tape := key.get_node("Tape") as MeshInstance3D
	var initial_tip := tape.mesh.get_aabb().end.z

	_keyboard(true)
	key._process(0.01)
	_check(lever.rotation.x > 0.0 and not spark.visible, "Lever moves before contact")
	key._process(0.02)
	_check(spark.visible and key.get_node("Strike").playing, "Contact sparks and strikes once")
	_keyboard(true, true)
	key._process(0.02)
	_check(spark.visible, "Spark persists on the second frame")
	key._process(0.1)
	_check(not spark.visible and key.stamped_cells == ".", "Held key and echo do not repeat")
	_check(tape.mesh.get_aabb().end.z > initial_tip and reel.rotation.x < 0.0,
		"Paper head advances and the feed reel turns")
	_keyboard(false)
	key._process(0.1)
	_check(is_zero_approx(lever.rotation.x) and key.get_node("Rebound").playing,
		"Release restores the lever and plays the spring")

	var knob := key.get_node("KeyPick") as Area3D
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = camera.unproject_position(knob.global_position)
	mouse.global_position = mouse.position
	mouse.button_mask = MOUSE_BUTTON_MASK_LEFT
	mouse.pressed = true
	root.push_input(mouse, true)
	await physics_frame
	await physics_frame
	key._process(0.03)
	mouse = mouse.duplicate()
	mouse.button_mask = 0
	mouse.pressed = false
	root.push_input(mouse, true)
	await physics_frame
	await physics_frame
	key._process(0.1)
	_check(key.stamped_cells == ".-", "The 3D knob responds to a click")

	var cells := MORSE.replace(" / ", "   ")
	for i in range(2, cells.length()):
		_keyboard(true)
		key._process(0.03)
		_keyboard(false)
		key._process(0.10)
	_check(key.stamped_cells == cells, "Tape records 1.75 and EINSTEIN in International Morse")
	var ink: PackedVector3Array = tape.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	_check(ink.size() == cells.replace(" ", "").length() * 6 and ink[0].z > ink[-1].z,
		"Ink geometry reads from the free end back toward the reel")
	_finish()


func _keyboard(pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
	else:
		_failures += 1
		printerr("FAIL: ", description)


func _finish() -> void:
	print("Act 4 darkroom: %d passed, %d failed" % [_passed, _failures])
	quit(0 if _failures == 0 else 1)
