extends "res://v3/campaign/test_campaign.gd"
## Round-trip the real save, including physical instruments in mid-operation.


func _reopen() -> void:
	var label: String = game.label()
	_key(KEY_R)
	check(game.journal, "Opening the journal at " + label)
	var data: Dictionary = game.saved.duplicate(true)
	check(not game.io_error, "Autosaved " + label)
	change_scene_to_file(FULL_GAME)
	await scene_changed
	game = current_scene
	game.set_process(false)
	check(game.saved == data, "All archived data loaded " + label)
	_key(KEY_R)
	check(game.label() == label, "Reopened " + label)
	check(game.phase == data.phase and game.chapter == data.chapter, "Resumed exact operation")
	if game.activity:
		check(game.activity.s == data.task, "Current puzzle " + label)
	if game.book:
		check(game.book.sim.plates == data.plates, "Preserved plates " + label)
	print("Reopened ", label)
	await process_frame


func _before_confirmation(id: String, task) -> void:
	var s: Dictionary = task.s
	match id:
		"cambridge":
			if s.stage == task.PACK:
				_key(KEY_RIGHT)
		"voyage":
			if s.page == 9:
				# The hood and spring have equal mass. Exchange them without
				# moving the other boxes on the balanced landing boat.
				for box in [0, 1]:
					var dest := int(s.crates.find(box))
					for i in absi(dest - s.cursor):
						_key(KEY_RIGHT if dest > s.cursor else KEY_LEFT)
					_key(KEY_SPACE)
		"island":
			if s.step == 12:
				_key(KEY_RIGHT)
		"variables":
			if s.stage == task.PROMISE:
				_key(KEY_RIGHT)
		"signals":
			if s.stage == "send":
				_key(KEY_LEFT)
		"hearing":
			if s.step == 8 or (s.step == 7 and s.projected):
				_key(KEY_RIGHT)
		"invitation", "passage", "brazil", "hearth":
			if not task.pages[s.page][6].is_empty():
				_key(KEY_RIGHT)


func _play() -> void:
	change_scene_to_file(FULL_GAME)
	await scene_changed
	game = current_scene
	game.set_process(false)
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	for i in game.target:
		_key(KEY_RIGHT)
	_key(KEY_ENTER)
	await _complete("invitation")
	_key(KEY_LEFT)
	_key(KEY_TAB)
	await _reopen()
	await _complete("cambridge")
	await _complete("passage")
	var course = load("res://v3/campaign/solve_voyage.gd")
	for i in 60:
		if game.activity.mode() == "route" and game.activity.s.x >= 3:
			break
		_key(course.next_key(game.activity))
	await _reopen()
	for i in 40:
		if game.activity.mode() == "choice":
			break
		_key(course.next_key(game.activity))
	check(game.activity.mode() == "choice", "Reached a decision at sea")
	_key(KEY_RIGHT)
	await _reopen()
	check(game.activity.mode() == "choice" and game.activity.s.pick == 1, "Unconfirmed decision survives")
	_key(KEY_LEFT)
	for i in 230:
		if game.activity.s.page == 6:
			break
		_key(course.next_key(game.activity))
	for key in [KEY_ENTER, KEY_ENTER, KEY_ENTER, KEY_ENTER, KEY_LEFT, KEY_ENTER, KEY_ENTER, KEY_RIGHT, KEY_RIGHT, KEY_ENTER]:
		_key(key)
	check(game.activity.mode() == "pilotage", "Turn in at the lamp")
	_mouse_action(KEY_SPACE)
	_pad(JOY_BUTTON_A)
	await _reopen()
	check(game.activity.mode() == "pilotage" and game.activity.s.narrows.beat == 1, "Resumed between waves")
	await _complete("voyage")
	check(game.facts.harbour == "brothers", "Family reached the harbour")
	_key(KEY_ENTER)
	await _complete("shore")
	_key(KEY_SPACE)
	_key(KEY_ENTER)
	await _complete("island")
	check(game.facts.cambridge_tool == "overlay" and game.assisted, "Overlay from Cambridge")
	check(game.book.sim.hood and game.book.sim.bearing and not game.book.sim.spring, "Alternative equipment fitted")
	for i in 6:
		_key(KEY_LEFT)
	_key(KEY_ENTER)
	var at := 0.0
	for g in game.book.sim.gaps:
		if g.depth < 0.35:
			at = g.t + (g.d * 0.5 + 3.0 if g.has("seam") else 0.0)
			break
	check(game.facts.kit_word == 1, "Kit had no guarantee")
	game._process(21.0)
	_mouse_action(KEY_H)
	game._process(2.0)
	await _reopen()
	check(game.book.sharing() and is_equal_approx(game.book.clock - game.book.handoff, 2.0), "Resume inside Kit's six seconds")
	game._process(4.0)
	check(game.book.glimpse == "cloud", "No automatic patch of clear sky")
	# Advance in real input time. Thick cloud speeds up the expedition clock.
	while game.book.clock < at - 0.001:
		game._process(minf(0.5, (at - game.book.clock) / game._pace(game.book.clock)))
	_key(KEY_SPACE)
	game._process(3.5)
	var open: Dictionary = game.book.sim._open.duplicate(true)
	_key(KEY_R)
	game._process(100.0)
	check(game.book.sim._open == open, "Journal freezes shutter integration")
	_key(KEY_R)
	await _reopen()
	check(game.book.sim._open == open and game.book.sim.is_exposing(), "Live shutter state recovered")
	game._process(4.5)
	_key(KEY_SPACE)
	check(game.book.sim.plates[0].usable, "Develop recovered photo")
	while game.book.clock < 301.6:
		game._process(minf(0.5, (301.6 - game.book.clock) / game._pace(game.book.clock)))
	_mouse_action(KEY_ENTER)
	await _reopen()
	check(is_equal_approx(game.book.contact, 301.6), "Pencil mark survives reopening before contact")
	game._process(307 - game.book.clock)
	check(game.facts.glimpse == "cloud", "Cloudy handoff independent of a successful plate")
	await _complete("rain")
	_key(KEY_LEFT, true)
	game._process(0.93)
	_key(KEY_LEFT, false)
	var wet: Vector2 = game.tray.wet
	await _reopen()
	check(game.tray.wet.is_equal_approx(wet) and wet.x > 0, "Half-wet glass")
	_key(KEY_SPACE, true)
	for i in 50:
		game._process(0.1)
	_key(KEY_SPACE, false)
	_key(KEY_ENTER)
	check(game.activity.picking_print(), "Sleeve is visible after the bath")
	await _reopen()
	check(game.activity.picking_print() and game.activity.impressions.size() == 1, "Reconstruct a print from archived glass")
	await _complete("oxford")
	await _complete("laboratory")
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	await _reopen()
	check(game.seen and game.machine.setting_steps == 10 and is_equal_approx(game.dial, 0.2), "Drum, dial and blink")
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	_key(KEY_ENTER)
	_key(KEY_T)
	await _complete("winter")
	await _complete("variables")
	await _complete("signals")
	check(game.facts.dispatch == "amendment" and game.facts.variables_promise == "return", "Kit and dispatch choices")
	_key(KEY_TAB)
	check(game.phase == game.Phase.DESK, "Back to the bench before sending")
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	_key(KEY_ENTER)
	_key(KEY_T)
	check(game.phase == game.Phase.WIRE and game.activity == null, "Correct a measurement without repeating correspondence")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	await _complete("brazil")
	_key(KEY_RIGHT)
	await _reopen()
	await _complete("hearing")
	_key(KEY_ENTER)
	await _complete("hearth")
	check(game.chapter == game.Chapter.CODA, "Finish after reading the recovered photograph")
	check(game.facts.forecast == 1 and game.facts.revision == 1 and game.facts.headline == 1 and game.facts.hearing == "precision", "Alternate ending retained")
	_key(KEY_ENTER)
	_key(KEY_R)
	check(game.chapter == game.Chapter.CODA and game.facts.revision == 1, "Reopen the completed letter from the title")
	print("Resume story: %d failures" % failures)
	if failures:
		quit(1)
	else:
		await game._quit_game()
