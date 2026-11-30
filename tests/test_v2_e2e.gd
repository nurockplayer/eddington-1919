extends SceneTree
## Play the configured game through its on-screen controls and keyboard shortcuts.

var _stages: Control
var _curtain: Control
var _dialogue: Control
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	OS.set_environment("EDD_SETTINGS_PATH", "res://.godot/v2-e2e-%d.cfg" % OS.get_process_id())
	Engine.time_scale = 8.0
	var ok := await _play_route()
	print("v2 end-to-end suite: %d checks, %d failures" % [_checks, int(not ok)])
	quit(0 if ok else 1)


func _play_route() -> bool:
	var main_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	if not _check(change_scene_to_file(main_scene) == OK, "Boot configured main scene"):
		return false
	await scene_changed
	_stages = current_scene.get_node("StageContainer")
	_curtain = current_scene.get_node("FadeCurtain")
	_dialogue = current_scene.get_node("DialogueBar")

	if not await _arrive("Main scene → Title", "title_screen"):
		return false
	if not await _press(_stages, "開始旅程"):
		return false
	if not await _arrive("Title → Cambridge", "act1_cambridge"):
		return false
	if not await _finish_dialogue("Cambridge opening"):
		return false
	if not await _press(_stages, "檢視 14 號星場光箱"):
		return false
	_key(KEY_F)
	for i in 6:
		_key(KEY_E)
	if not await _press(_stages, "合上光箱，向 Kit 報告"):
		return false
	if not await _finish_dialogue("Cambridge prediction"):
		return false

	if not await _arrive("Cambridge → Voyage", "interlude_voyage"):
		return false
	var pages := _stages.get_node("InterludeVoyage/Pages")
	for card in 3:
		if not await _press(_stages, "繼續 ▸"):
			return false
		if card < 2 and not await _expect("Voyage card %d settles" % (card + 2),
				func(): return pages.get_child_count() == 1):
			return false

	if not await _arrive("Voyage → Príncipe", "act2_principe"):
		return false
	if not await _finish_dialogue("Príncipe arrival"):
		return false
	if not await _press(_stages, "前往觀測台・試調銅鏡追蹤"):
		return false
	if not await _press(_stages, "略過熱身，直接進入全食"):
		return false
	if not await _expect("Totality enables the shutter",
			func(): return _button(_stages, "拉開遮光板") != null):
		return false
	# Third contact spoils this plate, giving a deterministic development and
	# no-results telegram route regardless of the randomly chosen sky.
	_key(KEY_SPACE)
	if not _check(_button(_stages, "關閉快門") != null, "Open the eclipse shutter"):
		return false
	if not await _expect("Third contact starts the observation debrief",
			func(): return _dialogue.active, 75.0):
		return false
	if not await _finish_dialogue("Príncipe debrief"):
		return false

	if not await _arrive("Príncipe → Darkroom", "act3_darkroom"):
		return false
	if not await _finish_dialogue("Darkroom introduction"):
		return false
	if not await _press(_stages, "一次顯影其餘底片"):
		return false
	if not await _finish_dialogue("Darkroom development"):
		return false
	if not await _press(_stages, "CLOUD. NO RESULTS."):
		return false
	if not await _press(_stages, "雲太厚，底片上沒有足夠的星點可以量"):
		return false
	if not await _press(_stages, "按下電報鍵發往倫敦"):
		return false
	if not await _finish_dialogue("Telegram response"):
		return false
	return await _expect("Darkroom → London epilogue", func():
		for label: Label in _stages.find_children("*", "Label", true, false):
			if label.is_visible_in_tree() and label.text.begins_with("倫敦 1919 年 11 月"):
				return true
		return false
	)


func _arrive(handoff: String, scene: String) -> bool:
	return await _expect(handoff, func():
		return not _curtain.visible and _stages.get_child_count() == 1 			and _stages.get_child(0).scene_file_path == "res://scenes/v2/%s.tscn" % scene
	)


func _finish_dialogue(beat: String) -> bool:
	if not _check(_dialogue.active, beat + " opens dialogue"):
		return false
	for i in 100:
		_key(KEY_E)
		if _dialogue.active:
			_key(KEY_1)
		if not _dialogue.active:
			return _check(true, beat + " completes")
		await process_frame
	return _check(false, beat + " completes")


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	var release := InputEventKey.new()
	release.keycode = code
	root.push_input(release)


func _button(scope: Node, caption: String) -> Button:
	for button: Button in scope.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.can_process() and not button.disabled 				and button.text.contains(caption):
			return button
	return null


func _press(scope: Node, caption: String) -> bool:
	var button := _button(scope, caption)
	if not _check(button != null, "Available button: " + caption):
		return false
	# Newly mounted controls need a frame to settle their container layout.
	await process_frame
	var click := InputEventMouseButton.new()
	click.position = button.get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	button.get_viewport().push_input(click, true)
	click = click.duplicate()
	click.pressed = false
	button.get_viewport().push_input(click, true)
	return true


func _expect(message: String, ready: Callable, seconds := 8.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while not ready.call():
		if Time.get_ticks_msec() >= deadline:
			return _check(false, message)
		await process_frame
	return _check(true, message)


func _check(ok: bool, message: String) -> bool:
	_checks += 1
	if ok:
		print("PASS: " + message)
	else:
		printerr("FAIL: " + message)
	return ok
