extends SceneTree

const SCENE := "res://v3/acts/act1_enclosed_box/scenes/enclosed_box_demo.tscn"

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var demo = (load(SCENE) as PackedScene).instantiate()
	root.add_child(demo)
	await physics_frame
	await physics_frame

	var rest_height: float = demo.cabin.position.y
	var closed_fold: float = demo.fold.rotation.x
	var sealed_half: Vector3 = demo.wax_left.position
	_expect(not demo.accelerating and is_zero_approx(demo.beam_y(0.595, 0.0)),
		"at rest begins with a straight beam at zero")
	_expect(is_zero_approx(demo.beam_y(0.0, 9.81)), "the ray starts at the pinhole")
	var end_drop := -0.5 * 9.81 * pow(0.595 / 3.8, 2)
	_expect(is_equal_approx(demo.beam_y(0.595, 9.81), end_drop),
		"the accelerated ray drops by −½g(x/c_eff)² at the scale")
	_expect(is_equal_approx(demo.beam_y(0.595 / 2.0, 9.81), end_drop / 4.0),
		"the midpoint drops one quarter as far as the endpoint")

	_click(demo, demo.lever_hit)
	_expect(demo.accelerating and demo.box_motion.is_running(), "clicking the lever starts the rise")
	_expect(is_equal_approx(demo.cabin.position.y, rest_height), "the cabin starts its rise without a jump")
	await demo.box_motion.finished
	_expect(demo.cabin.position.y > rest_height, "the cabin comes to rest on the guide rods above its start")
	_expect(is_equal_approx(demo.spot.position.y, 0.19 + end_drop), "the spot follows the parabola to the scale")
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	demo._unhandled_input(space)
	await demo.box_motion.finished
	_expect(not demo.accelerating and is_equal_approx(demo.cabin.position.y, rest_height)
		and is_equal_approx(demo.spot.position.y, 0.19), "Space resets the lever, cabin and spot")

	_expect(not demo.letter_open and not demo.note.visible, "the sealed paper conceals the note")
	_click(demo, demo.letter_hit)
	_expect(demo.letter_open and demo.letter_motion.is_running(), "clicking the seal opens the letter")
	await demo.letter_motion.finished
	_expect(demo.wax_left.position != sealed_half and demo.wax_right.position.x > 0.02,
		"the wax separates into two pieces")
	_expect(demo.fold.rotation.x < -3.0 and demo.note.visible, "the folded leaf opens and reveals the note")
	_click(demo, demo.letter_hit)
	_expect(demo.letter_open and demo.fold.rotation.x < -3.0, "a broken seal stays open")

	demo.free()
	GameSettings.reduced_motion = true
	demo = (load(SCENE) as PackedScene).instantiate()
	root.add_child(demo)
	await physics_frame
	await physics_frame
	_click(demo, demo.lever_hit)
	_expect(demo.accelerating and demo.box_motion == null and demo.cabin.position.y > rest_height
		and is_equal_approx(demo.spot.position.y, 0.19 + end_drop),
		"reduced motion sets the cabin and curved beam in one step")
	_click(demo, demo.lever_hit)
	_expect(not demo.accelerating and demo.box_motion == null
		and is_equal_approx(demo.cabin.position.y, rest_height)
		and is_equal_approx(demo.spot.position.y, 0.19),
		"reduced motion resets in one step")
	_click(demo, demo.letter_hit)
	_expect(demo.letter_open and demo.letter_motion == null and demo.note.visible
		and demo.fold.rotation.x < closed_fold - 3.0 and demo.wax_left.position != sealed_half,
		"reduced motion reveals the unfolded letter and broken seal in one step")
	GameSettings.reduced_motion = false
	demo.free()
	print("enclosed box: %d/%d checks passed" % [checks - failures, checks])
	quit(1 if failures else 0)


func _click(demo: Node3D, target: Area3D) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = demo.camera.unproject_position(target.global_position)
	demo._unhandled_input(click)


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)
