extends SceneTree

var failures := 0
var r

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func stroke(code: Key) -> void:
	key(code)
	key(code, false)

func _run() -> void:
	change_scene_to_file("res://v3/ridge/trail.tscn")
	await scene_changed
	r = current_scene
	await physics_frame
	r.set_physics_process(false)
	r.bridge = 3
	r.gate = 0
	r.checkpoint = 6
	r.reset_position()
	r.body.position = Vector3(0, 2.73, -60)
	key(KEY_S)
	for i in 40: r._physics_process(1.0 / 60)
	check(r.falls == 0 and r.distance < 58 and r.body.is_on_floor(), "downhill from checkpoint 6")

	r.checkpoint = 4
	r.reset_position()
	r.body.position = Vector3(3.4, 1.7, -50)
	var before: int = r.falls
	for i in 100:
		r._physics_process(1.0 / 60)
		if r.distance < 47.5: break
	stroke(KEY_SPACE)
	for i in 45: r._physics_process(1.0 / 60)
	key(KEY_S, false)
	stroke(KEY_E)
	r._physics_process(1.0 / 60)
	check(r.falls == before and r.checkpoint == 4 and r.spring,
		"back to spring, ended at %s" % r.body.position)

	# A fall from the side still trips the original threshold on this tick.
	r.checkpoint = 6
	r.reset_position()
	r.body.position = Vector3(-4, 2.36, -85)
	r.body.velocity.y = -5
	var falls: int = r.falls
	r._physics_process(1.0 / 60)
	check(r.falls == falls + 1 and r.distance == 84 and r.speak > 0 and r.line != "", "fall and Kit's line")

	r.checkpoint = 7
	for answer in [KEY_R, KEY_SPACE, KEY_E]:
		r.body.position = r.CAMP + Vector3.UP * 0.05
		for i in 10: r._physics_process(1.0 / 60)
		stroke(KEY_E)
		r._physics_process(1.0 / 60)
		r.offset = Vector2.ZERO
		stroke(KEY_E)
		r._physics_process(1.0 / 60)
		check(r.aligned and r.speak > 290, "Kit asks")
		if answer != KEY_R:
			stroke(answer)
			stroke(KEY_ESCAPE)
			check(r.pause and r.audio._current_mood == "totality_hush", "paused reply")
		stroke(KEY_R)
		check(r.distance == 99 and r.speak == 0 and r.line == "", "reset clears speech")
		check(r.audio._current_mood == "principe_prep" and not r.ambient, "upper ridge sound")

	await process_frame
	await r.audio.stop_and_drain()
	change_scene_to_file("res://v3/campaign/campaign.tscn")
	await scene_changed
	var game = current_scene
	key(KEY_SHIFT)
	check(game.held.has(KEY_SHIFT), "Shift held")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.held.is_empty() and not game.paused, "focus releases Shift without pausing")
	key(KEY_SHIFT, false)
	print("Ridge reset: %d failures" % failures)
	await game._quit_game()
	quit(int(failures != 0))
