extends SceneTree

const SaveState := preload("res://v3/director/scripts/save_state.gd")
const SCENE := "res://v3/journal/scenes/standalone.tscn"
const LEAF := "View/World/Book/Binding/TurnLeaf"
const LEFT := "View/World/PaperLeft/Ink"
const RIGHT := "View/World/PaperRight/Ink"
const READING := 1.624875

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var temp := FileAccess.create_temp(FileAccess.WRITE, "edd-journal", "cfg")
	var path := temp.get_path_absolute()
	OS.set_environment("EDD_SETTINGS_PATH", path)
	OS.set_environment("EDD_LOCALE", "en")
	var save := SaveState.new(path)
	save.set_reduced_motion(true)
	var standalone := load(SCENE) as PackedScene
	var empty := standalone.instantiate()
	root.add_child(empty)
	var journal := empty.get_node("ExpeditionJournal")
	_device_sequence(journal, false)
	_device_sequence(journal, true)
	_mouse_sequence(journal)
	_check(journal.get_node(LEAF).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() > 200,
		"The page-turn leaf is subdivided")
	empty.free()

	save.unlock_act(3)
	save.record_deflection(READING)
	var recorded := standalone.instantiate()
	root.add_child(recorded)
	journal = recorded.get_node("ExpeditionJournal")
	_press_key(KEY_J)
	_check(_left_note(journal) == "The observatory dome opened.", "Act I shows the saved completion fact")
	_press_key(KEY_RIGHT)
	_check(_right_note(journal) == "Newton 0.87″     Einstein 1.75″", "Act II shows the comparison made in the cabin")
	_press_key(KEY_RIGHT)
	_check(_left_note(journal) == "Totality ended at third contact.", "Act III shows the saved completion fact")
	_check(journal.get_node(RIGHT).plate_row(0)[1].is_empty(), "No Act III plate reading was recorded")
	_press_key(KEY_RIGHT)
	_check(_right_note(journal) == "1.624875″", "Act IV inks the exact reading loaded from disk")
	_check(not journal.get_node(LEAF).visible, "Saved reduced motion cuts directly to Act IV")
	recorded.free()

	save.record_deflection(0.0)
	save.set_reduced_motion(false)
	var zero := standalone.instantiate()
	root.add_child(zero)
	journal = zero.get_node("ExpeditionJournal")
	_press_pad(JOY_BUTTON_A)
	await create_timer(0.65).timeout
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_check(journal.get_node(LEAF).visible and journal.spread_index == 0,
		"With motion enabled the page curls before the spread changes")
	await create_timer(0.72).timeout
	_check(not journal.get_node(LEAF).visible and journal.spread_index == 1,
		"The animated turn settles on the next spread")
	journal.reduced_motion = true
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_check(_right_note(journal) == "0.0″", "A recorded zero stays visible")
	zero.free()
	DirAccess.remove_absolute(path.get_basename() + "_progress.cfg")
	print("Expedition journal: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(int(_failures > 0))


func _device_sequence(journal: Node, pad: bool) -> void:
	var device := "pad" if pad else "keyboard"
	var focus := root.gui_get_focus_owner()
	_check(focus != null and journal.is_ancestor_of(focus), "%s starts with journal focus" % device)
	_press_pad(JOY_BUTTON_A) if pad else _press_key(KEY_J)
	_check(journal.is_open and root.gui_get_focus_owner() == focus, "%s opens and keeps focus" % device)
	for spread in range(4):
		_check(journal.spread_index == spread and not journal.get_node(LEAF).visible
			and root.gui_get_focus_owner() == focus, "%s cuts to spread %d with focus" % [device, spread])
		_check(_left_note(journal).is_empty() and _right_note(journal).is_empty(),
			"An empty save leaves both records blank on spread %d" % spread)
		_press_pad(JOY_BUTTON_DPAD_RIGHT) if pad else _press_key(KEY_RIGHT)
	_check(journal.spread_index == 3, "%s stays on the last spread" % device)
	for spread in range(2, -1, -1):
		_press_pad(JOY_BUTTON_DPAD_LEFT) if pad else _press_key(KEY_LEFT)
		_check(journal.spread_index == spread and not journal.get_node(LEAF).visible
			and root.gui_get_focus_owner() == focus, "%s cuts back to spread %d with focus" % [device, spread])
	_press_pad(JOY_BUTTON_DPAD_LEFT) if pad else _press_key(KEY_LEFT)
	_check(journal.spread_index == 0, "%s stays on the first spread" % device)
	_press_pad(JOY_BUTTON_B) if pad else _press_key(KEY_ESCAPE)
	_check(not journal.is_open and root.gui_get_focus_owner() == focus, "%s closes and keeps focus" % device)


func _mouse_sequence(journal: Node) -> void:
	_click_book(journal, Vector3(0.09, 0.074, 0))
	_check(journal.is_open, "The front cover opens by mouse")
	_click_book(journal, Vector3(0.09, 0.032, 0))
	_check(journal.spread_index == 1, "The right page turns forward by mouse")
	_click_book(journal, Vector3(-0.09, 0.032, 0))
	_check(journal.spread_index == 0, "The left page turns back by mouse")
	var action := root.gui_get_focus_owner() as Button
	if action != null:
		_click(action.get_global_rect().get_center())
	_check(not journal.is_open, "The close button works by mouse")


func _click_book(journal: Node, point: Vector3) -> void:
	var book := journal.get_node("View/World/Book") as Node3D
	var camera := journal.get_node("View/World/Camera") as Camera3D
	var surface := journal.get_node("View") as SubViewportContainer
	var pixel := camera.unproject_position(book.to_global(point))
	_click(surface.get_global_transform_with_canvas() * (pixel * surface.size / Vector2(camera.get_viewport().size)))


func _click(position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)


func _press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func _press_pad(index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func _left_note(journal: Node) -> String:
	return journal.get_node(LEFT).note()


func _right_note(journal: Node) -> String:
	return journal.get_node(RIGHT).note()


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)
