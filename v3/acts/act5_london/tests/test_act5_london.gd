extends SceneTree

const HALL := "res://v3/acts/act5_london/scenes/burlington_hall.tscn"
const PRINCIPE := 0
const SOBRAL := 1

var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", label)


func run() -> void:
	var packed := load(HALL) as PackedScene
	check(packed != null, "Burlington House loads through its standalone scene")
	if packed == null:
		finish()
		return

	var hall = packed.instantiate()
	root.add_child(hall)
	await physics_frame
	check(hall.get_viewport().get_camera_3d() == hall.get_node("Camera"), "seated camera is current")
	check(hall.find_children("*", "Control", true, false).is_empty(), "controls stay in the room")
	check(hall.get_node("Windows").get_child_count() == 3, "three shafts at the arched side windows")
	var screen := hall.get_node("Screen").material_override as ShaderMaterial
	check(not hall.get_node("ProjectorBeam").visible, "the shutter starts closed")
	check(not hall.advance_to_epilogue(), "the crane requires both exposures")

	var plate := hall.get_node("Slides/Principe") as Area3D
	var camera := hall.get_node("Camera") as Camera3D
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = camera.unproject_position(plate.global_position)
	hall._unhandled_input(click)
	check(hall.current_slide == PRINCIPE, "a seated click inserts Príncipe")
	if hall.slide_tween != null:
		hall.slide_tween.custom_step(1.0)
	check(plate.global_transform.is_equal_approx(hall.get_node("Lantern/CarrierSlot").global_transform),
		"the inserted plate moves into the carrier")
	check(screen.get_shader_parameter("aperture") > 0.0 and hall.get_node("ProjectorBeam").visible,
		"the seated exposure opens the shutter and beam")
	var principe_negative: Texture2D = screen.get_shader_parameter("negative")
	check(principe_negative != null and principe_negative.resource_path.ends_with("principe.png"),
		"Príncipe has its own negative")
	check(not hall.advance_to_epilogue(), "one exposure leaves the player at the lectern")

	var next := InputEventKey.new()
	next.keycode = KEY_2
	next.pressed = true
	hall._unhandled_input(next)
	if hall.slide_tween != null:
		hall.slide_tween.custom_step(1.0)
	var sobral_negative: Texture2D = screen.get_shader_parameter("negative")
	check(hall.current_slide == SOBRAL and sobral_negative != null
		and sobral_negative.resource_path.ends_with("sobral.png"), "the second exposure replaces the plate and negative")
	check(plate.position.is_equal_approx(Vector3(-0.16, 1.067, 3.30)), "the first plate returns to the desk")

	hall.reduced_motion = false
	var seat := camera.position
	check(hall.advance_to_epilogue() and hall.crane_tween != null, "two exposures unlock the camera crane")
	hall.crane_tween.custom_step(2.0)
	check(camera.position.y > seat.y and camera.position.y < 9.65, "the crane rises continuously inside the hall")
	hall.crane_tween.custom_step(5.0)
	check(camera.position.y > 9.65 and hall.get_node("Cosmos").visible, "the crane clears the ceiling into the lensed sky")
	var end := camera.transform
	hall.free()

	var quiet = packed.instantiate()
	root.add_child(quiet)
	quiet.reduced_motion = true
	quiet.insert_slide(SOBRAL)
	quiet.insert_slide(PRINCIPE)
	check(quiet.advance_to_epilogue() and quiet.crane_tween == null, "reduced motion uses a held cut")
	check(quiet.get_node("Camera").transform.is_equal_approx(end), "both paths reach the same cosmic composition")
	check(not quiet.advance_to_epilogue() and not quiet.insert_slide(SOBRAL), "the epilogue holds its final state")
	quiet.free()
	finish()


func finish() -> void:
	print("Act 5 London: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)
