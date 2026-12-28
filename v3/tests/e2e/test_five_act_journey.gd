extends SceneTree

const TITLE := preload("res://v3/director/scenes/title_cosmos.tscn")
const SaveState := preload("res://v3/director/scripts/save_state.gd")
const ECLIPSE_CENTER := 15

var _passed := 0
var _failed := 0
var _director: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "user://five_act_journey_%d.cfg" % OS.get_process_id()
	var progress_path := path.get_basename() + "_progress.cfg"
	_director = TITLE.instantiate()
	_director.save_path = path
	_director.fade_seconds = 0.01
	_director.card_seconds = 0.01
	root.add_child(_director)

	# Title: a fresh save, only Act I selectable.
	_expect(_director.phase == _director.Phase.TITLE and _director.state.unlocked_act == 0
		and not _director.state.journey_completed and _director.state.deflection_arcsec == null,
		"a fresh save starts at the title with nothing unlocked")
	_expect(not _director._act_buttons[0].disabled and _director._act_buttons[1].disabled,
		"the act picker offers only Act I on a fresh save")

	# Begin the journey with the title's Begin button.
	_director.get_node("%Begin").pressed.emit()
	await _settle()
	_expect_act(0)
	_expect(_director._act_next.disabled and _director.state.unlocked_act == 0,
		"Act I Continue waits for the dome observation")
	_press_action(&"ui_accept")
	_press_action(&"ui_accept")
	var shutter := _director.active_scene.get_node("ShutterAnimation") as AnimationPlayer
	await shutter.animation_finished
	_press_action(&"ui_accept")
	_after_completion(1, "Act I")
	await _continue_to(1, "Act I")

	# Act II: Tab to the chart, set the dividers, then finish the comparison.
	_expect_act(1)
	_expect(_director._act_next.disabled and _director.state.unlocked_act == 1,
		"Act II Continue waits for the comparison")
	var chart := _director.active_scene.get_node("HUD/Controls/ChartAction") as Button
	_press_action(&"ui_focus_next")
	_press_action(&"ui_focus_next")
	_expect(root.gui_get_focus_owner() == chart, "Tab reaches the Act II chart")
	_press_action(&"ui_accept")
	_press_action(&"ui_accept")
	_after_completion(2, "Act II")
	await _continue_to(2, "Act II")

	# Act III: watch the eclipse through third contact.
	_expect_act(2)
	_expect(_director._act_next.disabled and _director.state.unlocked_act == 2,
		"Act III Continue waits for the end of totality")
	var eclipse: Node = _director.active_scene
	Engine.time_scale = 120.0
	await create_timer(eclipse.c3 - eclipse.START + 2.0).timeout
	Engine.time_scale = 1.0
	_after_completion(3, "Act III")
	await _continue_to(3, "Act III")

	# Act IV: the real bench interaction.
	_expect_act(3)
	_expect(_director._act_next.disabled and _director.state.deflection_arcsec == null,
		"Act IV Continue waits for the measurement")
	var instrument: Node = _director.active_scene.get_node("BenchMount/Bench/Attachments/ComparatorBase/Comparator")
	var optics: Node = _director.active_scene.get_node("BenchMount/Bench/Rig/Camera3D/OpticalComparison")
	await _use_prop(0.6)
	await _use_prop(1.4)
	await _use_prop(0.9)
	_expect(optics.is_visible_in_tree(), "the bench eyepiece is reached from the keyboard")
	_turn_to(instrument, ECLIPSE_CENTER)
	await _use_prop(0.0)
	_turn_to(instrument, 0)
	var reading: Variant = SaveState.new(path).deflection_arcsec
	_expect(reading is float and is_equal_approx(reading, 1.57),
		"Act IV records the 1.57 arcsecond deflection in the save")
	_after_completion(4, "Act IV")
	await _continue_to(4, "Act IV")

	# Act V: the board shows the saved reading, then the journey completes.
	_expect_act(4)
	var board := _director.active_scene.get_node("Board/Results") as Label3D
	_expect(not _director.state.journey_completed and _director._act_next.disabled and board.text.is_empty(),
		"Act V waits for the board")
	_press_action(&"ui_accept")
	_expect(_director._act_next.disabled and board.text.is_empty(),
		"Act V Continue stays locked while the slide travels to the carrier")
	var waited := 0
	while (_director._act_next.disabled or root.gui_get_focus_owner() != _director._act_next) and waited < 600:
		await process_frame
		waited += 1
	var lines := board.text.split("\n")
	_expect("1.57″" in lines[lines.size() - 1],
		"the board shows the Act IV reading on its last line")
	_expect(SaveState.new(path).journey_completed and not _director._act_next.disabled,
		"the board saves journey completion and enables Continue")
	_press_action(&"ui_accept")
	await _settle()
	_expect(_director.phase == _director.Phase.TITLE and _director.active_scene == null
		and _director.current_act == -1, "Continue after Act V returns to the title")
	var final := SaveState.new(path)
	_expect(final.journey_completed and final.unlocked_act == 4 and final.deflection_arcsec != null
		and is_equal_approx(final.deflection_arcsec, 1.57), "the finished journey is saved")

	_director.free()
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(progress_path)
	print("Five-act journey: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _expect_act(index: int) -> void:
	var expected: String = _director.acts[index].scene
	_expect(_director.phase == _director.Phase.ACT and _director.current_act == index
		and _director.active_scene != null and _director.active_scene.scene_file_path == expected
		and not _director.get_node("%PreviewCard").visible,
		"%s loads as a playable scene" % _director.acts[index].id)


func _after_completion(next_unlocked: int, label: String) -> void:
	_expect(_director.state.unlocked_act == next_unlocked
		and SaveState.new(_director.save_path).unlocked_act == next_unlocked
		and not _director._act_next.disabled and _director._act_actions.visible,
		"finishing %s unlocks the next act in the save and enables Continue" % label)


func _continue_to(next_index: int, label: String) -> void:
	if _director._act_next.disabled:
		_expect(false, "%s Continue is enabled" % label)
		return
	_director._act_next.pressed.emit()
	await _close_journal_between_acts(_director, next_index)
	await _settle()
	_expect(_director.current_act == next_index and _director.state.unlocked_act >= next_index,
		"Continue from %s reaches act %d" % [label, next_index + 1])


func _settle() -> void:
	while _director.phase == _director.Phase.INTERLUDE:
		await process_frame
	await process_frame


func _use_prop(seconds: float) -> void:
	_press_key(KEY_TAB)
	_press_key(KEY_ENTER)
	await create_timer(seconds).timeout


func _turn_to(instrument: Node, steps: int) -> void:
	var delta: int = steps - instrument.setting_steps
	var key := KEY_RIGHT if delta > 0 else KEY_LEFT
	for i in absi(delta):
		_press_key(key)


func _press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + description)


func _close_journal_between_acts(director: Node, index: int) -> void:
	# #1340 option A: Continue opens the finished act's journal; Close reaches the next act.
	# Stop at the destination's intertitle too, so its card checks still run (New Game opens no journal).
	while not director.has_node("ExpeditionJournal") and not (director.current_act == index
			and director.phase in [director.Phase.INTERLUDE, director.Phase.PREVIEW, director.Phase.ACT]):
		await process_frame
	var book := director.get_node_or_null("ExpeditionJournal")
	if book and book.is_open:
		book.close_journal()
