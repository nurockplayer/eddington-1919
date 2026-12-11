extends SceneTree

const RIG_PATH := "res://v3/camera/scenes/cinema_camera_rig.tscn"
const POSE_PATH := "res://v3/camera/scripts/camera_pose_3d.gd"
const DEMO_PATH := "res://v3/camera/scenes/camera_rig_demo.tscn"

var _failures := 0
var _passed := 0
var _events: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ResourceLoader.exists(RIG_PATH):
		_expect(false, "the reusable rig scene exists")
		quit(1)
		return
	var rig = load(RIG_PATH).instantiate()
	root.add_child(rig)
	rig.set_process(false)
	var optics: CameraAttributesPractical = rig.attributes
	var pose_script := load(POSE_PATH)
	var wide = pose_script.new()
	wide.fov = 15.0
	wide.focus_distance = 3.0
	var close = pose_script.new()
	close.transform = Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.8, 0.0, -1.0))
	close.fov = 65.0
	close.focus_distance = 0.5
	close.aperture = 2.8
	close.focus_pull_duration = 0.6
	close.transition_duration = 0.8
	rig.register_pose(&"wide", wide)
	rig.register_pose(&"close", close)
	rig.transition_started.connect(func(from: StringName, to: StringName) -> void:
		_events.append("%s>%s" % [from, to]))
	rig.transition_finished.connect(func(pose: StringName) -> void:
		_events.append(String(pose)))

	var before := _failures
	rig.transition_to(&"wide")
	_expect(rig.current_pose == &"wide" and rig.fov == 30.0, "first pose cuts in at minimum FOV")
	_expect(_events == [">wide", "wide"], "initial placement emits both signals")
	_report(before, "pose registration and FOV bounds")

	before = _failures
	_events.clear()
	rig.transition_to(&"close")
	_expect(_events == ["wide>close"], "dolly emits start without completing immediately")
	rig._process(0.1)
	var fraction: float = rig.position.dot(close.transform.origin) / close.transform.origin.length_squared()
	_expect(fraction > 0.0 and fraction < 0.125, "dolly eases into motion")
	_expect(not rig.basis.is_equal_approx(Basis.IDENTITY), "look rotates during the dolly")
	_expect(rig.fov > 30.0 and rig.fov < 50.0, "FOV interpolates during the dolly")
	rig._process(0.3)
	_expect(rig.position.is_equal_approx(close.transform.origin * 0.5), "default curve is halfway at half duration")
	rig._process(0.4)
	_expect(rig.transform.is_equal_approx(close.transform) and rig.fov == 50.0, "dolly reaches pose and clamps maximum FOV")
	_expect(_events == ["wide>close", "close"], "dolly emits finish once at the destination")
	_report(before, "eased dolly, look, FOV and signals")

	before = _failures
	rig.transition_to(&"wide", 0.4)
	rig._process(0.2)
	_expect(_sharp(optics), "pose without a focus beat stays sharp during movement")
	rig._process(0.2)
	rig.transition_to(&"close", 1.0)
	rig._process(0.35)
	_expect(_sharp(optics), "image stays sharp before the 0.6 s focus beat")
	rig._process(0.15)
	var rising: float = optics.dof_blur_amount
	rig._process(0.2)
	var peak: float = optics.dof_blur_amount
	_expect(optics.dof_blur_far_enabled and optics.dof_blur_near_enabled, "both DOF planes are active at the peak")
	_expect(rising > 0.0 and peak > rising, "DOF rises to a peak during the beat")
	var focal_plane := (optics.dof_blur_far_distance + optics.dof_blur_near_distance) * 0.5
	_expect(focal_plane > 0.5 and focal_plane < 3.0, "the DOF planes track the moving focus distance")
	rig._process(0.2)
	_expect(optics.dof_blur_amount > 0.0 and optics.dof_blur_amount < peak, "DOF falls as focus settles")
	rig._process(0.15)
	_expect(_sharp(optics), "settled DOF is exactly zero with both planes disabled")
	_expect(is_equal_approx((optics.dof_blur_far_distance + optics.dof_blur_near_distance) * 0.5, 0.5),
		"the focal plane settles on the target distance")
	_report(before, "transient optical focus and exact resting sharpness")

	before = _failures
	rig.set_mouse_offset(Vector2(10.0, -10.0))
	rig._process(1.0)
	var sway: Vector3 = (close.transform.basis.inverse() * rig.basis).get_euler()
	_expect(is_equal_approx(rad_to_deg(sway.y), -1.2), "yaw clamps at 1.2 degrees")
	_expect(is_equal_approx(rad_to_deg(sway.x), 0.8), "pitch clamps at 0.8 degrees")
	rig.add_trauma(1.0)
	rig._process(0.07)
	sway = (close.transform.basis.inverse() * rig.basis).get_euler()
	_expect(absf(rad_to_deg(sway.y)) <= 1.2001 and absf(rad_to_deg(sway.x)) <= 0.8001,
		"trauma stays inside the same angular bounds")
	_report(before, "bounded parallax and trauma")

	before = _failures
	rig.transition_to(&"wide", 0.4)
	rig._process(0.4)
	rig.transition_to(&"close", 0.6)
	rig._process(0.3)
	_expect(optics.dof_blur_amount > 0.0, "focus beat is active before reduced motion is enabled")
	rig.reduced_motion = true
	_expect(rig.current_pose == &"close" and rig.transform.is_equal_approx(close.transform) and _sharp(optics),
		"enabling reduced motion completes an active move immediately and removes all effects")
	_events.clear()
	rig.transition_to(&"wide", 1.2)
	_expect(_events == ["close>wide", "wide"] and rig.transform == wide.transform and rig.fov == 30.0,
		"reduced-motion transition completes and signals in the same call")
	rig.set_mouse_offset(Vector2.ONE)
	rig.add_trauma(1.0)
	rig._process(1.0)
	_expect(rig.transform == wide.transform and _sharp(optics), "reduced motion ignores mouse and trauma inputs")
	_report(before, "reduced-motion instant cuts and zero sway")

	rig.free()
	before = _failures
	var demo = load(DEMO_PATH).instantiate()
	root.add_child(demo)
	var demo_rig = demo.get_node("CinemaCameraRig")
	_expect(demo_rig.current_pose == &"Cambridge Dome Wide", "demo opens on Act 1")
	_press(demo, KEY_R)
	_expect(demo_rig.reduced_motion, "R toggles reduced motion")
	_press(demo, KEY_1)
	_expect(demo_rig.current_pose == &"Orrery Close-up", "the selected act key advances its shot")
	_press(demo, KEY_2)
	_expect(demo_rig.current_pose == &"RMS Anselm Cabin", "an act change starts at its wide pose")
	_press(demo, KEY_2)
	_expect(demo_rig.current_pose == &"Porthole Ocean", "the second act reaches its porthole")
	_press(demo, KEY_2)
	_expect(demo_rig.current_pose == &"RMS Anselm Cabin", "the last shot cycles back to the first")
	_press(demo, KEY_3)
	_expect(demo_rig.current_pose == &"Príncipe Shelter", "key 3 selects the shelter")
	_press(demo, KEY_4)
	_expect(demo_rig.current_pose == &"Darkroom Bench Wide", "key 4 selects the darkroom")
	_press(demo, KEY_5)
	_expect(demo_rig.current_pose == &"Burlington Hall Wide", "key 5 selects Burlington Hall")
	_report(before, "standalone demo act selection and cycling")
	demo.free()
	print("Camera rig: %d/6 cases passed, %d failed assertions" % [_passed, _failures])
	quit(int(_failures > 0))


func _press(demo: Node, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	demo._unhandled_key_input(event)


func _sharp(optics: CameraAttributesPractical) -> bool:
	return optics.dof_blur_amount == 0.0 and not optics.dof_blur_near_enabled and not optics.dof_blur_far_enabled


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)


func _report(before: int, message: String) -> void:
	if before == _failures:
		_passed += 1
		print("PASS: ", message)
