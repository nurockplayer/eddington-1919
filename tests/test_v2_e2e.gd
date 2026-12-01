extends SceneTree
## Play the configured game through its on-screen controls and keyboard shortcuts.

const Judgment := preload("res://scripts/judgment.gd")
const Sim := preload("res://scripts/eclipse_sim.gd")

var _stages: Control
var _curtain: Control
var _dialogue: Control
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	OS.set_environment("EDD_SETTINGS_PATH", "res://.godot/v2-e2e-%d.cfg" % OS.get_process_id())
	Engine.time_scale = 8.0
	var failures := 0
	var locales := L.LOCALES if OS.get_environment("EDD_LOCALE").is_empty() else [L.current()]
	for locale: String in locales:
		L.apply(locale)
		print("Title to London: " + locale)
		var catalog := load("res://locale/%s.po" % locale) as Translation
		if not _check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK, "Boot configured main scene"):
			quit(1)
			return
		await scene_changed
		if not await _play_route(catalog):
			failures += 1
		elif locale == locales[0]:
			print("Measurable plate to London: " + locale)
			if not await _play_measurable_route():
				failures += 1
		if current_scene != null:
			await current_scene._audio.stop_and_drain()
	print("v2 end-to-end suite: %d checks, %d failures" % [_checks, failures])
	quit(0 if failures == 0 else 1)


func _play_route(catalog: Translation, usable := false) -> bool:
	if not await _reach_principe():
		return false
	if not await _press(_stages, L.t("v2.principe.hotspot.coelostat")):
		return false
	var station: Control = current_scene._stage._station
	if not await _press(_stages, L.t("v2.station.warmup.skip")):
		return false
	var shutter_key := L.t("v2.station.key.space")
	if not await _expect("Totality enables the shutter",
			func(): return _button(_stages, L.t("v2.station.shutter.open") % shutter_key) != null):
		return false
	if usable:
		# The third gap is the long, clear window in every generated sky.
		var gap: Dictionary = station._sim.gaps[2]
		station._advance_totality((gap.t - station._t_game) / Sim.TIME_SCALE)
	_key(KEY_SPACE)
	if not _check(_button(_stages, L.t("v2.station.shutter.close") % shutter_key) != null, "Open the eclipse shutter"):
		return false
	station._advance_totality(9.0 / Sim.TIME_SCALE)
	station._refresh_console()
	await _observe("station")
	if usable:
		station._advance_totality(2.0 / Sim.TIME_SCALE)
		_key(KEY_SPACE)
	# Leaving the shutter open through third contact spoils the no-results plate.
	station._advance_totality(Sim.TOTALITY_S / Sim.TIME_SCALE)
	if not await _expect("Third contact starts the observation debrief",
			func(): return _dialogue.active):
		return false
	if not await _finish_dialogue("Príncipe debrief"):
		return false

	if not await _arrive("Príncipe → Darkroom", "act3_darkroom"):
		return false
	if not await _finish_dialogue("Darkroom introduction"):
		return false
	await _observe("development")
	if not await _press(_stages, L.t("v2.darkroom.develop.skip")):
		return false
	if not await _finish_dialogue("Darkroom development"):
		return false
	var darkroom := _stages.get_child(0)
	if usable:
		if not _check(darkroom._stage == darkroom.Stage.MEASURE, "Usable plate reaches the measurement bench"):
			return false
		darkroom._dial.value = 1.74
		if not await _press(_stages, L.t("v2.darkroom.viewer.record")):
			return false
		if not _check(darkroom._sim.combined().n == 1, "Recorded plate contributes to the result"):
			return false
		await _observe("measurement")
		if not await _press(_stages, L.t("v2.darkroom.chart.lock")) or not await _expect(
				"Result opens the telegram briefing", func(): return _dialogue.active):
			return false
		if not await _finish_dialogue("Telegram briefing"):
			return false
	await _observe("telegram")
	var wire: Dictionary = Judgment.TELEGRAMS[1 if usable else 3]
	if not await _press(_stages, wire.text):
		return false
	if not await _press(_stages, Judgment.reasons_for(darkroom._sim)[0 if usable else 3].text):
		return false
	if not await _press(_stages, darkroom._send.text):
		return false
	if not await _finish_dialogue("Telegram response", "london_annotation"):
		return false
	var message := func(id: String) -> String: return catalog.get_message(id)
	var annotation := "v2.story.london.annotation."
	if not _check(_dialogue._body_lbl.text == message.call(annotation + "prompt"), "London annotation prompt"):
		return false
	_key(KEY_E)
	var own_choice: String = _dialogue._choice_labels[0] if usable else message.call(annotation + "no_result")
	var published_choice: String = message.call(annotation + "published")
	if not _check(_button(_dialogue, "2.  " + published_choice) != null, "Available published-results annotation"):
		return false
	if not await _press(_dialogue, "1.  " + own_choice):
		return false
	if not _check(not _dialogue.active, "London annotation completes"):
		return false
	await _observe("london")
	var page: Control = darkroom._page
	var news := _visible_labels(page.get_child(0))
	var ledger := _visible_labels(page.get_child(1))
	var own_without_result := {
		"zh_TW": "你手上底片的讀數　無可量測底片",
		"en": "Reading from your plates: No usable plates",
		"ja": "あなたの乾板からの読み取り　測定できる乾板なし",
		"ko": "당신의 건판에서 읽은 값　측정할 수 있는 건판 없음",
	}
	var principe_observers := {
		"zh_TW": "愛丁頓和科廷漢姆",
		"en": "Eddington and Cottingham",
		"ja": "エディントンとコッティンガム",
		"ko": "에딩턴과 코팅엄",
	}
	var no_result: String = message.call("v2.darkroom.result.no_usable")
	var result: String = darkroom._combined_text(no_result)
	var cable: String = wire.text if catalog.locale == "en" else message.call(wire.gloss)
	var bet: String = message.call("v2.london.ledger.bet_value") % [message.call("v2.ledger.no_bend"), "0″"]
	var ashby: String = message.call("v2.london.ledger.ashby_quote") % message.call("v2.story.london.ashby.cloud_wire")
	var kit: String = message.call("v2.story.london.page_read.kit") % message.call("v2.story.principe.page.white_fire")
	var own_reading: String = message.call("v2.london.own") % result if usable else own_without_result[catalog.locale]
	var expected_news := [
		message.call("v2.london.date"), message.call("v2.london.report"), message.call("v2.london.published"),
		message.call("v2.london.record"), own_reading, message.call("v2.london.cable") % cable,
	]
	if catalog.locale != "en":
		expected_news.append(wire.text)
	if not _check(news == expected_news and (result != no_result) == usable,
			"London news column shows localized published figures and the run's result"):
		return false
	if not _check(news[1].contains(principe_observers[catalog.locale]), "London report names both Príncipe observers"):
		return false
	if not usable and not _check(ledger == [
		message.call("v2.london.ledger.heading"), message.call("v2.london.ledger.bet") % bet,
		message.call("v2.london.ledger.annotation") % own_choice, message.call("v2.london.ledger.ashby_intro"),
		ashby, kit, message.call("v2.story.london.closing.kit_rain"), message.call("v2.story.london.closing.ned"),
	], "London ledger shows the original bet, chosen annotation and Kit's closing"):
		return false
	for id in ["v2.london.notes", "v2.london.replay_same", "v2.london.replay_new", "v2.menu.return_to_title"]:
		if not _check(_button(page, message.call(id)) != null, "London action: " + str(message.call(id))):
			return false
	if not await _press(page, message.call("v2.london.notes")):
		return false
	var notes: Control = current_scene._notes
	if not _check(notes.visible, "Historical Notes opens from London"):
		return false
	await _observe("notes")
	for i in range(1, notes._tab_buttons.size()):
		notes._tab_buttons[i].pressed.emit()
		await _observe()
	_key(KEY_ESCAPE)
	return true


func _reach_principe() -> bool:
	_stages = current_scene.get_node("StageContainer")
	_curtain = current_scene.get_node("FadeCurtain")
	_dialogue = current_scene.get_node("DialogueBar")

	if not await _arrive("Main scene → Title", "title_screen"):
		return false
	await _observe("title")
	if not await _press(_stages, L.t("v2.menu.settings")):
		return false
	await _observe("settings")
	if not await _press(current_scene._settings, L.t("v2.menu.close")):
		return false
	if not await _press(_stages, L.t("v2.title.start_journey")):
		return false
	if not await _arrive("Title → Cambridge", "act1_cambridge"):
		return false
	if not await _finish_dialogue("Cambridge opening"):
		return false
	await _observe("cambridge-hotspots")
	if not await _press(_stages, L.t("v2.cambridge.hotspot.lightbox")):
		return false
	_key(KEY_F)
	for i in 6:
		_key(KEY_E)
	await _observe("lightbox")
	if not await _press(_stages, L.t("v2.cambridge.lightbox.report")):
		return false
	if not await _finish_dialogue("Cambridge prediction"):
		return false

	if not await _arrive("Cambridge → Voyage", "interlude_voyage"):
		return false
	var pages := _stages.get_node("InterludeVoyage/Pages")
	for card in 5:
		await _observe("voyage" if card == 0 else "")
		if not await _press(_stages, L.t("v2.voyage.continue")):
			return false
		if card < 4 and not await _expect("Voyage page %d settles" % (card + 2),
				func(): return pages.get_child_count() == 1):
			return false

	if not await _arrive("Voyage → Príncipe", "act2_principe"):
		return false
	return await _finish_dialogue("Príncipe arrival")


func _play_measurable_route() -> bool:
	if not await _press(_stages, L.t("v2.menu.return_to_title")) or not await _arrive("London → Title", "title_screen"):
		return false
	if not await _press(_stages, L.t("v2.title.start_eclipse")) or not await _arrive("Title → Príncipe", "act2_principe"):
		return false
	if not await _finish_dialogue("Príncipe direct arrival"):
		return false
	if not await _press(_stages, L.t("v2.principe.hotspot.coelostat")):
		return false
	if not await _press(_stages, L.t("v2.station.warmup.skip")):
		return false

	var station: Control = _stages.get_child(0)._station
	var sim: Sim = station._sim
	var gap: Dictionary = sim.gaps[2]
	# Trim after the last humidity slip. Use normal frame deltas for the
	# held key and the short exposure, then speed up the rest of the route.
	if not await _expect("Station approaches the late clear gap",
			func(): return station._t_game >= float(gap.t) - 6.0, 45.0):
		return false
	Engine.time_scale = 1.0
	if not await _center_drive_with_keys(sim):
		return false
	if not await _expect("Late clear gap reaches the Sun",
			func(): return station._t_game >= float(gap.t) + 1.0):
		return false
	_key(KEY_SPACE)
	if not _check(sim.is_exposing(), "Space opens the shutter in the clear gap"):
		return false
	# The fifth star needs 3.90625 effective clear seconds. Give it about
	# 3.5 seconds of play at the station's 2.5× simulation rate.
	var exposure := 3.5 * Sim.TIME_SCALE
	if not await _expect("Shutter stays open for the short exposure",
			func(): return sim.is_exposing() and station._exposure >= exposure):
		return false
	_key(KEY_SPACE)
	if not _check(not sim.is_exposing() and sim.plates.size() == 1
			and sim.plates[0].usable and not sim.plates[0].sunlit
			and float(sim.plates[0].duration) <= exposure + 0.75,
			"Space closes a usable short exposure before third contact (seed %d, plate %s)" % [sim.run_seed, sim.plates.front()]):
		return false
	_key(KEY_R)
	if not _check(station._change_left > 0.0, "R starts the plate exchange"):
		return false
	if not await _expect("A fresh holder locks in", func():
		return station._holder == 1 and not station._holder_spent and station._change_left == 0.0
	):
		return false

	Engine.time_scale = 8.0
	if not await _expect("Measurable route reaches the third-contact debrief", func(): return _dialogue.active, 25.0):
		return false
	if not await _finish_dialogue("Príncipe measurable-plate debrief"):
		return false
	if not await _arrive("Príncipe → Darkroom with a usable plate", "act3_darkroom"):
		return false
	if not await _finish_dialogue("Measurable darkroom introduction"):
		return false
	var darkroom: Control = _stages.get_child(0)
	if not await _hold_key_until(KEY_D, "D physically agitates the developing tray",
			func(): return darkroom._progress > 0.0):
		return false
	if not await _press(_stages, L.t("v2.darkroom.develop.skip")) or not await _finish_dialogue("Usable plate develops"):
		return false
	if not await _expect("Developed plate reaches the measurement desk",
			func(): return darkroom._stage == darkroom.Stage.MEASURE):
		return false
	_key(KEY_B)
	if not _check(darkroom._blink.text == L.t("v2.darkroom.viewer.oxford"), "B shows the Oxford reference plate"):
		return false
	_key(KEY_B)
	if not _check(darkroom._blink.text == L.t("v2.darkroom.viewer.blink"), "B returns to the eclipse plate"):
		return false
	if not await _finish_dialogue("First blink back from the Oxford plate"):
		return false
	var zoomed: bool = darkroom._zoom.button_pressed
	_key(KEY_Z)
	if not _check(darkroom._zoom.button_pressed != zoomed, "Z toggles the measurement loupe"):
		return false
	var reading: float = darkroom._dial.value
	_key(KEY_RIGHT)
	if not _check(darkroom._dial.value > reading, "Right nudges the micrometer forward"):
		return false
	if not await _press(_stages, L.t("v2.darkroom.viewer.record")):
		return false
	if not _check(sim.combined().n == 1 and sim.plates[0].read and sim.plates[0].included,
			"Recorded plate is included in the combined measurement"):
		return false
	if not await _press(_stages, L.t("v2.darkroom.chart.lock")):
		return false
	if not await _finish_dialogue("Telegraph readers line"):
		return false
	if not await _press(_stages, "THROUGH CLOUD. STARS FEW. RESULT UNDECIDED."):
		return false
	if not await _press(_stages, Judgment.reasons_for(sim)[1].text):
		return false
	if not await _press(_stages, L.t("v2.telegram.form.send")):
		return false
	if not _check(darkroom._telegram.id == "undecided" and darkroom._reason_id == "uncertain",
			"Mouse selects the cautious telegram and its evidence"):
		return false
	if not await _finish_dialogue("Measurable telegram response"):
		return false
	return await _reach_london("Measurable route → London epilogue")


func _reach_london(message: String) -> bool:
	return await _expect(message, func():
		for label: Label in _stages.find_children("*", "Label", true, false):
			if label.is_visible_in_tree() and label.text == L.t("v2.london.date"):
				return true
		return false
	)


func _observe(_state := "") -> void:
	pass


func _visible_labels(scope: Node) -> Array[String]:
	var captions: Array[String] = []
	for label: Label in scope.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			captions.append(label.text)
	return captions


func _arrive(handoff: String, scene: String) -> bool:
	return await _expect(handoff, func():
		return not _curtain.visible and _stages.get_child_count() == 1 			and _stages.get_child(0).scene_file_path == "res://scenes/v2/%s.tscn" % scene
	)


func _finish_dialogue(beat: String, next_choice := "") -> bool:
	if not _check(_dialogue.active, beat + " opens dialogue"):
		return false
	for i in 100:
		_key(KEY_E)
		await _observe()
		if _dialogue._current.get("key") == "kit_page" and _dialogue._choices_box.visible:
			await _observe("principe-debrief")
		if _dialogue._current.get("key") == "opening_tea" and _dialogue._choices_box.visible:
			await _observe("dialogue-choice")
			_dialogue.toggle_log(true)
			await _observe("dialogue-log")
			_dialogue.toggle_log(false)
		if not next_choice.is_empty() and _dialogue._current.get("key") == next_choice:
			return _check(true, beat + " completes")
		if _dialogue.active:
			_key(KEY_1)
		if not _dialogue.active:
			return _check(true, beat + " completes")
		await process_frame
	return _check(false, beat + " completes")


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	var release := InputEventKey.new()
	release.keycode = code
	release.physical_keycode = code
	root.push_input(release)


func _set_held_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _center_drive_with_keys(sim: Sim) -> bool:
	# Hold Shift for fine trim and reverse A/D if a slow frame overshoots the deadband.
	_set_held_key(KEY_SHIFT, true)
	var active_key := KEY_NONE
	var deadline := Time.get_ticks_msec() + 12000
	var ok := false
	while Time.get_ticks_msec() < deadline:
		if sim.drive_rate_checked and absf(sim.drive_error) <= Sim.DRIVE_DEADBAND:
			ok = true
			break
		var want_key := KEY_A if sim.drive_error > 0.0 else KEY_D
		if want_key != active_key:
			if active_key != KEY_NONE:
				_set_held_key(active_key, false)
			_set_held_key(want_key, true)
			active_key = want_key
		await process_frame
	if active_key != KEY_NONE:
		_set_held_key(active_key, false)
	_set_held_key(KEY_SHIFT, false)
	return _check(ok, "A/D centers the eclipse drive")


func _hold_key_until(code: Key, message: String, ready: Callable) -> bool:
	_set_held_key(code, true)
	var ok := await _expect(message, ready)
	_set_held_key(code, false)
	return ok


func _button(scope: Node, caption: String) -> Button:
	for button: Button in scope.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.can_process() and not button.disabled 				and button.text.contains(caption):
			return button
	return null


func _press(scope: Node, caption: String) -> bool:
	await _observe()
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
	# Use the scene clock so asset loading and host stalls do not consume tween time.
	var elapsed := 0.0
	while not ready.call():
		if elapsed >= seconds:
			return _check(false, message)
		await process_frame
		elapsed += root.get_process_delta_time() / Engine.time_scale
	return _check(true, message)


func _check(ok: bool, message: String) -> bool:
	_checks += 1
	if ok:
		print("PASS: " + message)
	else:
		printerr("FAIL: " + message)
	return ok
