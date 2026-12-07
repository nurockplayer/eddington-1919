extends SceneTree

const TITLE := preload("res://v3/director/scenes/title_cosmos.tscn")
const SaveState := preload("res://v3/director/scripts/save_state.gd")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "user://act3_completion_%d.cfg" % OS.get_process_id()
	SaveState.new(path).unlock_act(2)
	var director := TITLE.instantiate()
	director.save_path = path
	director.fade_seconds = 0.01
	director.card_seconds = 0.01
	root.add_child(director)
	await director.enter_act(2)
	_check(director._act_next.disabled and director.state.unlocked_act == 2,
		"Act III arrives with Continue disabled and Act IV locked")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	root.push_input(tab)
	_check(root.gui_get_focus_owner() == director._act_title, "Tab reaches Return to Title in Act III")

	var eclipse: Node = director.active_scene
	Engine.time_scale = 120.0
	await create_timer(eclipse.c3 - 30.0 - eclipse.START).timeout
	_check(eclipse._clock > 0.0 and eclipse._clock < eclipse.c3
		and director._act_next.disabled and director.state.unlocked_act == 2,
		"Continue stays disabled during totality")
	await create_timer(32.0).timeout
	Engine.time_scale = 1.0
	_check(eclipse._clock >= eclipse.c3 and not director._act_next.disabled
		and director.state.unlocked_act == 3 and SaveState.new(path).unlocked_act == 3,
		"Third contact enables Continue and unlocks Act IV in the save")

	await director.show_title()
	await director.enter_act(2)
	_check(not director._act_next.disabled, "Revisiting completed Act III enables Continue on arrival")
	director.free()
	DirAccess.remove_absolute(path.get_basename() + "_progress.cfg")
	print("Act III completion: %d failures" % failures)
	quit(int(failures != 0))


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)
