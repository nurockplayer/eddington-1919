extends SceneTree

const TITLE := preload("res://v3/director/scenes/title_cosmos.tscn")
const SaveState := preload("res://v3/director/scripts/save_state.gd")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "user://act1_completion_%d.cfg" % OS.get_process_id()
	var director := TITLE.instantiate()
	director.save_path = path
	director.fade_seconds = 0.01
	director.card_seconds = 0.01
	root.add_child(director)
	await director.enter_act(0)
	_check(director._act_next.disabled and director.state.unlocked_act == 0,
		"Act I arrives with Continue disabled and Act II locked")
	_press(KEY_TAB)
	_check(root.gui_get_focus_owner() == director._act_title, "Tab reaches Return to Title in Act I")
	_press(KEY_TAB, true)
	_check(root.gui_get_focus_owner() == director._act_actions, "Shift+Tab returns to the dome interaction")
	_press(KEY_TAB)
	_press(KEY_ENTER)
	while director.phase == director.Phase.INTERLUDE:
		await process_frame
	_check(director.phase == director.Phase.TITLE, "Return to Title works before completing Act I")
	await director.enter_act(0)
	var dome: Node = director.active_scene
	var shutter := dome.get_node("ShutterAnimation") as AnimationPlayer
	_press(KEY_ENTER)
	_check(root.get_viewport().get_camera_3d() == dome.get_node("Cameras/ArmLength"),
		"The first Enter reaches the desk camera")
	_press(KEY_ENTER)
	_check(dome.opening_progress < 0.5 and director._act_next.disabled
		and director.state.unlocked_act == 0,
		"Entering the slit with the shutter closed keeps Act II locked")
	await shutter.animation_finished
	_check(dome.opening_progress == 1.0 and director._act_next.disabled,
		"The shutter is fully open and Continue still waits for the observation")
	if director._act_next.disabled:
		_press(KEY_ENTER)
	_check(root.get_viewport().get_camera_3d() == dome.get_node("Cameras/Slit"),
		"Completing Act I leaves the Slit camera current")
	_check(dome.opening_progress == 1.0 and not director._act_next.disabled
		and director.state.unlocked_act == 1 and SaveState.new(path).unlocked_act == 1,
		"Observing the Hyades enables Continue and unlocks Act II in the save")

	await director.show_title()
	await director.enter_act(0)
	_check(not director._act_next.disabled, "Revisiting completed Act I enables Continue on arrival")
	director.free()
	DirAccess.remove_absolute(path.get_basename() + "_progress.cfg")
	print("Act I completion: %d failures" % failures)
	quit(int(failures != 0))


func _press(key: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)
