extends SceneTree
## Play the configured game through its on-screen controls and keyboard shortcuts.

const Checkpoint := preload("res://scripts/checkpoint.gd")
const Judgment := preload("res://scripts/judgment.gd")
const Sim := preload("res://scripts/eclipse_sim.gd")
const StoryScript := preload("res://scripts/v2/story_script_zh.gd")

var _stages: Control
var _curtain: Control
var _dialogue: Control
var _checks := 0
var _live_locale := false
var _locale_failures := 0
var _london_failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.get_node("TestGuard").require_script_error_checks()
	var settings_dir := "res://.godot/v2-e2e-%d" % OS.get_process_id()
	DirAccess.make_dir_absolute(settings_dir)
	OS.set_environment("EDD_SETTINGS_PATH", settings_dir.path_join("settings.cfg"))
	Checkpoint.force_enabled = true
	Engine.time_scale = 8.0
	var failures := 0
	var locales := L.LOCALES if OS.get_environment("EDD_LOCALE").is_empty() else [L.current()]
	for locale: String in locales:
		for shots in [1, 0, 2]:
			L.apply(locale)
			_live_locale = locale == "zh_TW" and shots == 1
			print("Title to London: %s, %d exposures" % [locale, shots])
			var catalog := load("res://locale/%s.po" % locale) as Translation
			Checkpoint.clear()
			if not _check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK, "Boot configured main scene"):
				quit(1)
				return
			await scene_changed
			GameSettings.text_scale = 1.2
			GameSettings.refresh_fonts(self)
			GameSettings.reduced_motion = false
			if not await _play_route(catalog, shots == 2, shots):
				failures += 1
			elif locale == locales[0] and shots == 1:
				print("Measurable plate to London: " + locale)
				GameSettings.reduced_motion = false
				if not await _play_measurable_route():
					failures += 1
	if current_scene != null:
		for low in [true, false]:
			if not await _play_loupe_fixture(low):
				failures += 1
			await current_scene._audio.stop_and_drain()
		if not await _play_off_scale_loupe():
			failures += 1
		await current_scene._audio.stop_and_drain()
	Checkpoint.clear()
	DirAccess.remove_absolute(settings_dir.path_join("settings.cfg"))
	DirAccess.remove_absolute(settings_dir)
	failures += _locale_failures + _london_failures
	print("v2 end-to-end suite: %d checks, %d failures" % [_checks, failures])
	quit(0 if failures == 0 else 1)


func _play_route(catalog: Translation, usable := false, shots := 1) -> bool:
	if not await _reach_principe(usable):
		return false
	await _switch_locale("Príncipe camp")
	if shots == 2:
		current_scene._stage._sim = Sim.new(74526)
	if not await _press(_stages, L.t("v2.principe.hotspot.coelostat")):
		return false
	var station: Control = current_scene._stage._station
	await _switch_locale("Station warmup")
	if not await _press(_stages, L.t("v2.station.warmup.skip")):
		return false
	var shutter_key := L.t("v2.station.key.space")
	if not await _expect("Totality enables the shutter",
			func(): return _button(_stages, L.t("v2.station.shutter.open") % shutter_key) != null):
		return false
	if usable:
		for gap_index in ([1, 2] if shots == 2 else [2]):
			var gap: Dictionary = station._sim.gaps[gap_index]
			station._advance_totality((float(gap.t) - station._t_game) / Sim.TIME_SCALE)
			_key(KEY_SPACE)
			if gap_index == 2:
				station._advance_totality(9.0 / Sim.TIME_SCALE)
				station._refresh_console()
				await _observe("station")
				station._advance_totality((float(gap.d) - 9.0) / Sim.TIME_SCALE)
			else:
				station._advance_totality(float(gap.d) / Sim.TIME_SCALE)
			_key(KEY_SPACE)
			if gap_index == 1:
				_key(KEY_R)
	elif shots == 1:
		# Leaving the shutter open through third contact spoils the plate.
		_key(KEY_SPACE)
		if not _check(station._sim.is_exposing(), "Open the eclipse shutter"):
			return false
		station._advance_totality(9.0 / Sim.TIME_SCALE)
		station._refresh_console()
		await _observe("station")
		await _switch_locale("Station totality")
	station._advance_totality(Sim.TOTALITY_S / Sim.TIME_SCALE)
	if not await _expect("Third contact starts the observation debrief",
			func(): return _dialogue.active):
		return false
	if not await _finish_dialogue("Príncipe debrief"):
		return false

	if not await _arrive("Príncipe → Darkroom", "act3_darkroom"):
		return false
	await _switch_locale("Darkroom")
	if not await _finish_dialogue("Darkroom introduction"):
		return false
	await _observe("development")
	var darkroom := _stages.get_child(0)
	var sim: Sim = darkroom._sim
	var usable_count := shots if usable else 0
	if not _check(sim.plates.size() == shots and sim.plates.filter(func(plate): return plate.usable).size() == usable_count,
			"Actual route: %d exposures and %d usable plates (seed %d, stars %s)" %
			[shots, usable_count, sim.run_seed, sim.plates.map(func(plate): return plate.stars)]):
		return false
	if _live_locale:
		if not await _hold_key_until(KEY_D, "Agitate until the final plate is developed",
				func(): return not darkroom._next_plate.disabled):
			return false
		if not await _press(_stages, L.t("v2.darkroom.develop.finish")):
			return false
		if not _check(_dialogue.active, "Finishing the final plate opens the dialogue"):
			return false
		await _switch_locale("Final darkroom plate")
	elif shots > 0 and not await _press(_stages, L.t("v2.darkroom.develop.skip")):
		return false
	if shots > 0 and not await _finish_dialogue("Darkroom development"):
		return false
	if usable:
		if not _check(darkroom._stage == darkroom.Stage.MEASURE, "Usable plate reaches the measurement bench"):
			return false
		if not await _press(_stages, L.t("v2.darkroom.viewer.blink")):
			return false
		if not _check(darkroom.find_child("DisplacementLoupe", true, false) == null, "Oxford alone does not show the displacement loupe"):
			return false
		if not await _press(_stages, L.t("v2.darkroom.viewer.oxford")):
			return false
		var loupe := darkroom.find_child("DisplacementLoupe", true, false) as Control
		if not _check(loupe != null and loupe.is_visible_in_tree() and darkroom._bet == 2,
				"First completed usable Blink after a Cambridge wager reveals the displacement loupe"):
			return false
		if not _check(darkroom._loupe_progress == 0.0
				and is_equal_approx(darkroom._loupe_marks().x, darkroom._loupe_x(0.0)),
				"Vignette starts at the Oxford reference"):
			return false
		if not await _expect("Vignette completes", func(): return darkroom._loupe_progress == 1.0):
			return false
		if not _check_loupe_projection(darkroom, sim.plates[0]):
			return false
		if not await _finish_dialogue("First usable Blink"):
			return false
		if catalog.locale == "en" and not await _check_loupe_layout(loupe):
			return false
		for i in shots:
			if i > 0 and not await _press(_stages, darkroom._select_buttons[i].text):
				return false
			darkroom._dial.value = 1.74 + 0.02 * i
			if not await _press(_stages, L.t("v2.darkroom.viewer.record")):
				return false
		if not _check(sim.combined().n == shots, "Every recorded plate contributes to the result"):
			return false
		await _observe("measurement")
		if not await _press(_stages, L.t("v2.darkroom.chart.lock")) or not await _expect(
				"Result opens the telegram briefing", func(): return _dialogue.active):
			return false
		if not await _finish_dialogue("Telegram briefing"):
			return false
	if not _check(darkroom._stage == darkroom.Stage.TELEGRAPH
			and darkroom.find_child("DisplacementLoupe", true, false) == null, "Telegraph has no displacement inset"):
		return false
	await _observe("telegram")
	var wire: Dictionary = Judgment.TELEGRAMS[1 if usable else 3]
	if not await _press(_stages, wire.text):
		return false
	if not await _press(_stages, Judgment.reasons_for(sim)[0 if usable else (1 if shots == 0 else 3)].text):
		return false
	await _switch_locale("Telegram")
	GameSettings.reduced_motion = true
	if not await _send_telegram(darkroom, "joypad" if L.current() == "ko" else "keyboard", ".... ---" if usable else "-.-. .-.."):
		return false
	if not await _finish_dialogue("Telegram response") or not await _play_london_beats(darkroom, catalog):
		return false
	if not await _finish_dialogue("London opening", "london_annotation"):
		return false
	var message := func(id: String) -> String: return catalog.get_message(id)
	var annotation := "v2.story.london.annotation."
	if not _check(_dialogue._body_lbl.text == message.call(annotation + "prompt"), "London annotation prompt"):
		return false
	var page: Control = darkroom._page
	var actions: Control = page.get_node("LondonActions")
	_london_check(not actions.visible and (not Checkpoint.force_enabled or Checkpoint.peek() == "darkroom"),
		"At the annotation, the action row is hidden and the checkpoint is still available")
	var count_id := "v2.london.own_plates"
	var count_line: String = message.call(count_id) % [shots, usable_count]
	_london_check(page.find_children("*", "Label", true, false).any(func(label): return label.text == count_line),
		"London records the player's actual shot and usable-plate counts")
	var readback: String = message.call("v2.story.london.page_read.kit") % message.call("v2.story.principe.page.white_fire")
	var closing_lines := [readback, message.call("v2.story.london.closing.kit_rain"), message.call("v2.story.london.closing.ned")]
	var ashby: String = message.call(StoryScript.london_ashby_addition(sim.evidence_class(), wire.id, darkroom._bet))
	var history: Array = _dialogue.history.map(func(line): return line.t)
	var opening := history.find(message.call("v2.story.london.opening"))
	var correction := history.find(ashby)
	_london_check(opening >= 0 and correction > opening and correction < history.size() - 1
		and not history.has(readback), "The chairs and Ashby's correction precede the annotation")
	var bet_term: String = message.call(StoryScript.LEDGER_TERMS[darkroom._bet])
	var wrong_line: String = message.call(annotation + "reply_wrong") % bet_term
	var wager_replies: int = history.count(wrong_line)
	_london_check(darkroom._bet == (2 if usable else 0) and wager_replies == (0 if usable else 1),
		"Only the wrong wager gets one concrete reply")
	_key(KEY_E)
	var own_choice: String = _dialogue._choice_labels[0] if usable else message.call(annotation + "no_result")
	var published_choice: String = message.call(annotation + "published")
	if not _check(_button(_dialogue, "2.  " + published_choice) != null, "Available published-results annotation"):
		return false
	if not await _press(_dialogue, "1.  " + own_choice):
		return false
	_london_check(_dialogue.active and _dialogue._current.get("t") == annotation + "reply_own" and not actions.visible,
		"Ashby replies after the player records a reading or its absence")
	if not await _finish_dialogue("London closing"):
		return false
	history = _dialogue.history.map(func(line): return line.t)
	_london_check(history.slice(-3) == closing_lines and actions.visible
		and (not Checkpoint.force_enabled or Checkpoint.peek().is_empty()),
		"Kit's readback and closing precede the action row and checkpoint clear")
	await _observe("london")
	var newspaper: Control = page.get_node("Newspaper")
	var ledger_folio: Control = page.get_node("Ledger")
	var newspaper_id := "v2.london.newspaper_control"
	var ledger_id := "v2.london.ledger_control"
	if shots == 1 and Checkpoint.force_enabled:
		await _london_layout(darkroom)
	if not await _press(page, message.call(newspaper_id)):
		return false
	_london_check(newspaper.visible and not ledger_folio.visible, "Mouse opens only Newspaper")
	var total := sim.combined()
	var result: String = "%.2f″ ± %.2f″" % [total.value, total.sigma] if usable else message.call("v2.london.no_reading")
	var cable: String = wire.text if catalog.locale == "en" else message.call(wire.gloss)
	var expected_news := [
		message.call("v2.london.date"), message.call("v2.london.report"), message.call("v2.london.published"),
		message.call("v2.london.record"),
	]
	_london_check(_visible_labels(newspaper) == expected_news, "Newspaper shows the historical record only")
	await _switch_locale("London Newspaper")
	var ledger_control := _button(page, message.call(ledger_id))
	ledger_control.grab_focus()
	_key(KEY_ENTER)
	_london_check(ledger_folio.visible and not newspaper.visible, "Keyboard switches from Newspaper to Ledger")
	var bet: String = message.call("v2.london.ledger.bet_value") % [bet_term, "1.75″" if usable else "0″"]
	var expected_ledger := [
		message.call("v2.london.ledger.heading"), count_line, message.call("v2.london.own") % result,
		message.call("v2.london.cable") % cable,
	]
	if catalog.locale != "en":
		expected_ledger.append(wire.text)
	expected_ledger.append_array([
		message.call("v2.london.ledger.bet") % bet,
		message.call("v2.london.ledger.ashby_intro"), message.call("v2.london.ledger.ashby_quote") % ashby,
		message.call("v2.london.ledger.annotation") % own_choice,
	] + closing_lines)
	_london_check(_visible_labels(ledger_folio) == expected_ledger, "Ledger preserves the wager, correction, annotation and closing")
	await _switch_locale("London Ledger")
	_key(KEY_ESCAPE)
	_london_check(not ledger_folio.visible and root.gui_get_focus_owner() == ledger_control and not paused,
		"Esc closes Ledger and returns focus to its opener")
	_joy(JOY_BUTTON_A)
	_london_check(ledger_folio.visible, "Gamepad opens Ledger")
	_joy(JOY_BUTTON_A)
	_london_check(not ledger_folio.visible and ledger_control.has_focus(), "Gamepad closes Ledger via its opener")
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
	if Checkpoint.force_enabled and catalog.locale == "en" and shots != 1:
		await _check_london_skips(darkroom, history.slice(opening))
		page = darkroom._page
	if shots != 1:
		var replay := "v2.london.replay_same" if shots == 0 else "v2.london.replay_new"
		if not await _press(page, message.call(replay)) or not await _arrive("London replay → Príncipe", "act2_principe"):
			return false
		_london_check((current_scene._sim.run_seed == sim.run_seed) == (shots == 0), "Replay uses the requested sky")
	return true


func _reach_principe(usable := false) -> bool:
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
	await _switch_locale("Cambridge lightbox")
	var desk: Control = current_scene._stage._desk
	if not _check(desk.aligned and not desk.speck_found, "Report with the tracing aligned and the speck unseen"):
		return false
	if not await _press(_stages, L.t("v2.cambridge.lightbox.report")):
		return false
	if not await _finish_dialogue("Cambridge proposal"):
		return false
	var preview := _stages.get_node_or_null("Act1Cambridge/DeskLightbox/DeflectionControls") as Control
	if not _check(preview != null and preview.is_visible_in_tree()
			and _dialogue._current.get("key") != "bet_1917",
			"Aligned Plate 14 returns before Ashby opens the ledger"):
		return false
	if not await _press(preview, L.t("v2.cambridge.deflection.continue")):
		return false
	if usable:
		if not await _finish_dialogue("Cambridge prediction", "bet_1917"):
			return false
		_key(KEY_E)
		_key(KEY_3)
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

	_key(KEY_SPACE)
	if not _check(sim.is_exposing(), "The fresh holder starts its own exposure"):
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
	if not _check(sim.plates.size() == 2 and not sim.plates[1].usable and sim.plates[1].sunlit,
			"The second exposure was spoiled at third contact"):
		return false
	if not await _press(_stages, darkroom._select_buttons[1].text):
		return false
	_key(KEY_B)
	_key(KEY_B)
	if not _check(darkroom.find_child("DisplacementLoupe", true, false) == null,
			"Blinking an unusable plate first leaves the inset absent"):
		return false
	if not await _finish_dialogue("Blank Blink"):
		return false
	if not await _press(_stages, darkroom._select_buttons[0].text):
		return false
	var viewer: Control = darkroom._viewer
	var viewer_size := viewer.size
	viewer.size = viewer.custom_minimum_size
	if not _check(darkroom._plate_square().size.x == 360.0,
			"Plate uses the full 360 px viewer before the displacement loupe"):
		return false
	_joy(JOY_BUTTON_X)
	if not _check(darkroom._blink.button_pressed, "X shows the usable Oxford reference"):
		return false
	_joy(JOY_BUTTON_X)
	if not _check(not darkroom._blink.button_pressed and darkroom._loupe_plate == 0
			and darkroom._loupe_progress == 0.0, "X reveals the inset on the usable return"):
		return false
	if not _check(darkroom._loupe.visible and darkroom._plate_square().size.x == 360.0,
			"Plate stays 360 px with the displacement loupe visible"):
		return false
	darkroom._select_plate(1)
	if not _check(not darkroom._loupe.visible and darkroom._plate_square().size.x == 360.0,
			"Another plate uses the full 360 px viewer with the displacement loupe hidden"):
		return false
	darkroom._select_plate(0)
	viewer.size = viewer_size
	if not await _finish_dialogue("First blink back from the usable Oxford reference"):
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
	await _switch_locale("Darkroom measurement")
	if not await _press(_stages, L.t("v2.darkroom.chart.lock")):
		return false
	if not await _finish_dialogue("Telegraph readers line"):
		return false
	if not await _press(_stages, "THROUGH CLOUD. STARS FEW. RESULT UNDECIDED."):
		return false
	if not await _press(_stages, Judgment.reasons_for(sim)[1].text):
		return false
	if not await _send_telegram(darkroom, "mouse", "..- -."):
		return false
	if not _check(darkroom._telegram.id == "undecided" and darkroom._reason_id == "uncertain",
			"Mouse selects the cautious telegram and its evidence"):
		return false
	if not await _finish_dialogue("Measurable telegram response"):
		return false
	_key(KEY_E)
	if not await _finish_dialogue("Measurable London desk"):
		return false
	return await _reach_london("Measurable route → London epilogue")


func _play_loupe_fixture(low: bool) -> bool:
	# Use the simulator's own seeded scatter and trailing. Choose a usable
	# record on each outside edge so a scripted endpoint would fail.
	var sim := Sim.new(74526)
	var raw := {"duration": 12.0, "clear": 8.0, "cloudy": 4.0, "sunlit": false,
		"drive_trail": 1.2 if low else 0.0}
	for i in 32:
		var plate := sim.develop(raw, i)
		if plate.usable and (plate.value < Sim.HALF if low else plate.value > Sim.EINSTEIN):
			sim.plates.append(plate)
			break
	if not _check(sim.plates.size() == 1, "Seeded usable record %s the prediction ticks" % ("below" if low else "above")):
		return false
	GameSettings.reduced_motion = true
	var darkroom: Control = current_scene._mount(load("res://scenes/v2/act3_darkroom.tscn"))
	darkroom.start_act(sim, _dialogue, current_scene._audio, 1)
	var done := await _finish_dialogue("Seeded darkroom introduction") and await _press(_stages, L.t("v2.darkroom.develop.skip"))
	done = done and await _finish_dialogue("Seeded plate development")
	if done:
		_key(KEY_B)
		_key(KEY_B)
		done = _check(darkroom._loupe_plate == 0 and darkroom._loupe_negatives.size() == 2
			and darkroom._loupe_progress == 1.0, "B reveals Oxford and eclipse statically with reduced motion")
		done = done and _check_loupe_projection(darkroom, sim.plates[0])
		done = done and await _finish_dialogue("Seeded first Blink")
		if done:
			var inset: Panel = darkroom._loupe
			_key(KEY_B)
			_key(KEY_B)
			done = _check(darkroom._loupe == inset and darkroom._loupe_progress == 1.0
				and not _dialogue.active, "Repeated B comparisons keep the first inset")
	GameSettings.reduced_motion = false
	return done


func _off_scale_loupe_sim() -> RefCounted:
	for i in 32:
		var sim := Sim.new(74526 + i)
		sim.open_shutter(0.0)
		sim.accumulate(120.0, 0.0)
		var plate := sim.close_shutter()
		if plate.usable and plate.value > 2.6:
			return sim
	return null


func _play_off_scale_loupe() -> bool:
	var sim := _off_scale_loupe_sim()
	if not _check(sim != null, "Long unwound exposure produces a usable off-scale plate"):
		return false
	GameSettings.reduced_motion = true
	var darkroom: Control = current_scene._mount(load("res://scenes/v2/act3_darkroom.tscn"))
	darkroom.start_act(sim, _dialogue, current_scene._audio, 1)
	if not await _finish_dialogue("Off-scale darkroom introduction") \
			or not await _press(_stages, L.t("v2.darkroom.develop.skip")) \
			or not await _finish_dialogue("Off-scale plate development"):
		return false
	_key(KEY_B)
	_key(KEY_B)
	var inset: Panel = darkroom._loupe
	var frame: Panel = darkroom._loupe_negatives.back()
	var star: Vector2 = darkroom._loupe_star(frame)
	var marks: Vector3 = darkroom._loupe_marks()
	var plate: Dictionary = sim.plates[0]
	print("Unwound exposure %.0fs: %.3f″ ± %.3f″; star x %.1f in %.1f px frame; ruler x %s in %.1f px inset"
		% [plate.duration, plate.value, plate.sigma, star.x, frame.size.x, marks, inset.size.x])
	var inside := _check(Rect2(Vector2.ZERO, frame.size).grow(-9.0).has_point(star)
		and minf(marks.x, minf(marks.y, marks.z)) >= darkroom._loupe_x(0.0)
		and maxf(marks.x, maxf(marks.y, marks.z)) <= darkroom._loupe_x(2.6),
		"Off-scale loupe keeps its dot and both caps inside the displayed scale")
	var marker := inset.find_child("LoupeOverflow", true, false) as Label
	var marked := _check(marker != null and marker.is_visible_in_tree()
		and marker.text.contains("● → %.2f″" % plate.value)
		and marker.text.contains("–| → %.2f″" % (plate.value + plate.sigma)),
		"Off-scale loupe labels the true dot and upper cap values")
	await _finish_dialogue("Off-scale first Blink")
	GameSettings.reduced_motion = false
	return inside and marked


func _check_loupe_projection(darkroom: Control, plate: Dictionary) -> bool:
	var frame: Panel = darkroom._loupe_negatives.back()
	var width := frame.size.x
	var zero: float = darkroom._loupe_x(0.0)
	var end: float = darkroom._loupe_x(2.6)
	var pixels := width * 0.75 / 2.6
	var marks: Vector3 = darkroom._loupe_marks()
	var star: Vector2 = darkroom._loupe_star(frame)
	var bounds := Vector3(plate.value, plate.value - plate.sigma, plate.value + plate.sigma)
	var projected := Vector3(darkroom._loupe_x(bounds.x), darkroom._loupe_x(bounds.y), darkroom._loupe_x(bounds.z))
	var visible := bounds.clamp(Vector3.ZERO, Vector3.ONE * 2.6)
	return _check(absf(zero - frame.position.x - 0.15 * width) <= 1.0
		and absf(end - frame.position.x - 0.90 * width) <= 1.0
		and absf(star.x + frame.position.x - marks.x) <= 1.0
		and projected.is_equal_approx(Vector3.ONE * zero + bounds * pixels)
		and marks.is_equal_approx(Vector3.ONE * zero + visible * pixels)
		and is_equal_approx(darkroom._loupe_x(0.87), zero + 0.87 * pixels)
		and is_equal_approx(darkroom._loupe_x(1.75), zero + 1.75 * pixels),
		"Loupe image and ruler align at %.3f″ ± %.3f″ on the 0″–2.6″ scale" % [plate.value, plate.sigma])


func _check_loupe_layout(loupe: Control) -> bool:
	var original_size := root.size
	var original_scale := GameSettings.text_scale
	var original_locale := L.current()
	var ok := true
	for locale in L.LOCALES:
		L.apply(locale)
		V2Palette.refresh_captions(loupe)
		for dimensions in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			root.size = dimensions
			for scale in [1.0, 1.2]:
				GameSettings.text_scale = scale
				GameSettings.refresh_fonts(self)
				await process_frame
				await process_frame
				var clear := true
				var previous: Rect2
				for label: Label in loupe.find_children("*", "Label", true, false):
					var rect := label.get_global_rect()
					clear = clear and not rect.intersects(previous) and loupe.get_global_rect().grow(0.5).encloses(rect)
					clear = clear and label.get_line_count() == 1 and not label.clip_text
					previous = rect
				ok = _check(clear and root.size == dimensions, "Unclipped loupe labels at %s %s %.1f×" % [locale, dimensions, scale]) and ok
	L.apply(original_locale)
	V2Palette.refresh_captions(loupe)
	root.size = original_size
	GameSettings.text_scale = original_scale
	GameSettings.refresh_fonts(self)
	await process_frame
	return ok
func _send_telegram(darkroom: Control, device: String, morse: String) -> bool:
	var min_contrast := INF
	for row: Button in darkroom._page.find_children("*", "Button", true, false):
		if not row.toggle_mode or row == darkroom._send:
			continue
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			var fill := row.get_theme_stylebox("normal" if state == "focus" else state) as StyleBoxFlat
			var background := (fill.bg_color if fill.bg_color.a > 0.0 else Color("#eaddbf")).srgb_to_linear().get_luminance()
			var ink := row.get_theme_color("font_color" if state == "normal" else "font_%s_color" % state).srgb_to_linear().get_luminance()
			min_contrast = minf(min_contrast, (maxf(ink, background) + 0.05) / (minf(ink, background) + 0.05))
	if not _check(min_contrast >= 4.5, "%s selected cable and reason rows have legible ink (%.2f:1)" %
			[L.current(), min_contrast]):
		return false
	var audio = current_scene._audio
	var player: AudioStreamPlayer = audio._morse_player
	var previous_stream := player.stream
	var response := StoryScript.act3_telegram_response(
		Judgment.grade(darkroom._sim, darkroom._telegram.id, darkroom._reason_id),
		darkroom._telegram.id, darkroom._bet, darkroom._reason_id)
	var old_scale := Engine.time_scale
	Engine.time_scale = 1.0
	await process_frame
	var muted := device == "joypad"
	var sfx := AudioServer.get_bus_index("SFX")
	var old_volume: float = GameSettings.volumes.SFX
	if muted:
		GameSettings.set_volume("SFX", 0.0)
	if device == "mouse":
		if not await _press(_stages, darkroom._send.text):
			return false
	else:
		darkroom._send.grab_focus()
		if device == "keyboard":
			_key(KEY_ENTER)
		else:
			var accept := InputEventJoypadButton.new()
			accept.button_index = JOY_BUTTON_A
			accept.pressed = true
			root.push_input(accept)
			accept = accept.duplicate()
			accept.pressed = false
			root.push_input(accept)
	if not _check(not _dialogue.active and darkroom._send.button_pressed and darkroom._send.disabled,
			"Send lowers and locks the key before dialogue (%s)" % device):
		return false
	var tape: Control = darkroom._tape
	var label: Label = darkroom._tape_text
	var reduced: bool = GameSettings.reduced_motion
	var ok := _check(tape.visible and label.text == darkroom._telegram.text and (tape.position.x == 0.0) == reduced,
			"Tape carries the exact cable and honors reduced motion")
	var earliest_reply := create_timer(1.5, false)
	var reply_deadline := create_timer(2.0, false)
	for i in 3:
		_key(KEY_ENTER)
		_key(KEY_E)
	await create_timer(0.35, false).timeout
	var stream := player.stream as AudioStreamWAV
	ok = _check(not _dialogue.active and stream != null and stream != previous_stream
			and stream.data == audio._synth_morse(morse).data
			and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED and stream.get_length() <= 1.56
			and player.bus == &"SFX" and (not muted or AudioServer.is_bus_mute(sfx)),
			"One non-looping two-letter Morse cue on the SFX bus") and ok
	if device == "mouse":
		var mid_feed := tape.position.x
		_key(KEY_ESCAPE)
		await create_timer(0.45).timeout
		ok = _check(paused and not _dialogue.active and player.stream_paused
				and tape.position.x == mid_feed and mid_feed < 0.0 and mid_feed > -tape.size.x,
				"Pause freezes the partly fed tape, Morse, and reply clock") and ok
		_key(KEY_ESCAPE)
	await earliest_reply.timeout
	ok = _check(not _dialogue.active, "Repeated Send and advance inputs cannot bring the reply forward") and ok
	await reply_deadline.timeout
	await process_frame
	Engine.time_scale = old_scale
	if muted:
		GameSettings.set_volume("SFX", old_volume)
	ok = _check(_dialogue.active and _dialogue._body_lbl.text == L.t(response[0].t),
			"First existing reply at the 2.0 s active-play deadline") and ok
	ok = _check(player.stream == stream, "Repeated input leaves the original cue in place") and ok
	ok = _check(darkroom._send.button_pressed == reduced,
			"Key settles after the burst, with a static down state in reduced motion") and ok
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var widest := 0.0
	for choice: Dictionary in Judgment.TELEGRAMS:
		widest = maxf(widest, font.get_string_size(choice.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var feed: Control = tape.get_parent()
	return _check(tape.position.x == 0.0 and widest + 28.0 <= feed.size.x
			and label.get_visible_line_count() == 1 and label.position.x + label.size.x < tape.size.x,
			"%s ticker fits at %.1f scale (%.0f / %.0f px including margins)" %
			[L.current(), GameSettings.text_scale, widest + 28.0, feed.size.x]) and ok


func _reach_london(message: String) -> bool:
	return await _expect(message, func(): return _button(_stages, L.t("v2.london.notes")) != null)


func _play_london_beats(darkroom: Control, catalog: Translation) -> bool:
	var elapsed := 0.0
	for beat in [darkroom.Stage.HALL, darkroom.Stage.HEADLINE]:
		if not _check(darkroom._stage == beat and not _dialogue.active, "London beat %d plays without dialogue" % beat):
			return false
		var page: Control = darkroom._page
		await _observe("London beat")
		if beat == darkroom.Stage.HEADLINE:
			var ids := ["date", "title", "results"]
			var expected := ids.map(func(id): return String(catalog.get_message("v2.london.headline." + id)))
			var stamped := _visible_labels(page)
			var figures := RegEx.create_from_string(r"\d+\.\d+″").search_all("\n".join(stamped))
			_london_check(stamped == expected and figures.map(func(m): return m.get_string()) == ["1.98″", "1.61″"],
				"Headline stamp contains only the two catalog measurements")
		var original_size := root.size
		var original_scale := GameSettings.text_scale
		for settings in [[Vector2i(1280, 720), 1.2], [Vector2i(1920, 1080), 1.0]]:
			root.size = settings[0]
			GameSettings.text_scale = settings[1]
			GameSettings.refresh_fonts(self)
			for i in 3:
				await process_frame
				elapsed += root.get_process_delta_time()
			var fits := true
			for label: Label in page.find_children("*", "Label", true, false):
				fits = fits and root.get_visible_rect().encloses(label.get_global_rect()) \
					and label.get_visible_line_count() == label.get_line_count()
			_london_check(fits, "%s London beat %d fits %s at %.1f×" % [catalog.locale, beat, settings[0], settings[1]])
		root.size = original_size
		GameSettings.text_scale = original_scale
		GameSettings.refresh_fonts(self)
		while darkroom._stage == beat and elapsed <= 12.0:
			await process_frame
			elapsed += root.get_process_delta_time()
	return _check(darkroom._stage == darkroom.Stage.EPILOGUE and elapsed >= 10.0 and elapsed <= 12.0,
		"Both London beats lead to the desk in %.2f s" % elapsed)


func _check_london_skips(darkroom: Control, desk_lines: Array) -> void:
	var ledger_lines := func() -> Array:
		return darkroom._page.get_node("Ledger").find_children("*", "Label", true, false).map(func(label): return label.text)
	var recorded: Array = ledger_lines.call()
	var result: Dictionary = darkroom._sim.combined()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = root.get_visible_rect().get_center()
	click.pressed = true
	for headline in [false, true]:
		for device in ["mouse", "keyboard", "joypad"]:
			darkroom._show_burlington()
			if headline:
				await _expect("Headline is reached before skip", func(): return darkroom._stage == darkroom.Stage.HEADLINE)
			var before: int = _dialogue.history.size()
			match device:
				"mouse":
					root.push_input(click, true)
					var release := click.duplicate() as InputEventMouseButton
					release.pressed = false
					root.push_input(release, true)
				"keyboard": _key(KEY_ESCAPE if headline else KEY_ENTER)
				"joypad": _joy(JOY_BUTTON_B if headline else JOY_BUTTON_A)
			if not _check(darkroom._stage == darkroom.Stage.EPILOGUE and not paused, device + " skips to the desk"):
				_london_failures += 1
				return
			await _finish_dialogue("Desk after skip")
			var actual: Array = _dialogue.history.slice(before).map(func(line): return line.t)
			_london_check(actual == desk_lines and ledger_lines.call() == recorded and darkroom._sim.combined() == result
				and darkroom._page.get_node("LondonActions").visible,
				"%s skip from %s preserves dialogue, reading and ledger" % [device, "headline" if headline else "hall"])


func _london_layout(darkroom: Control) -> void:
	var original_size := root.size
	var original_scale := GameSettings.text_scale
	for dimensions in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = dimensions
		for scale in [1.0, 1.2]:
			GameSettings.text_scale = scale
			GameSettings.refresh_fonts(self)
			await process_frame
			await process_frame
			var plate: Rect2 = darkroom._backdrop.get_global_rect()
			var zone := Rect2(plate.position + plate.size * Vector2(0.04, 0.04), plate.size * Vector2(0.44, 0.20)).grow(1.0)
			var details_closed: bool = not darkroom._page.get_node("Newspaper").visible and not darkroom._page.get_node("Ledger").visible
			var area := 0.0
			var inside := true
			for control: Button in darkroom._london_folios.get_children():
				var rect := control.get_global_rect()
				area += rect.intersection(plate).get_area()
				inside = inside and zone.encloses(rect)
			var share := area / plate.get_area()
			_london_check(root.size == dimensions and details_closed and inside and share <= 0.25,
				"London %s %s %.1f×: %.2f%% folio coverage within the bookcase" % [L.current(), dimensions, scale, share * 100.0])
	root.size = original_size
	GameSettings.text_scale = original_scale
	GameSettings.refresh_fonts(self)
	await process_frame


func _observe(_state := "") -> void:
	pass


func _switch_locale(state: String) -> void:
	if not _live_locale:
		return
	var game := current_scene
	# Give navigation a focus target when a click or dialogue left none.
	if root.gui_get_focus_owner() == null:
		for button: Button in _stages.find_children("*", "Button", true, false):
			if button.is_visible_in_tree() and button.can_process() and not button.disabled:
				button.grab_focus()
				break
	var focus := root.gui_get_focus_owner()
	if state.begins_with("London "):
		_joy(JOY_BUTTON_START)
	else:
		_key(KEY_ESCAPE)
	if not await _press(game._pause, L.t("v2.menu.settings")):
		_locale_failures += 1
		_key(KEY_ESCAPE)
		return
	var option: OptionButton = game._language_option
	option.grab_focus()
	for locale in ["en", "ja", "ko", "zh_TW"]:
		option.get_popup().index_pressed.emit(L.LOCALES.find(locale))
		await process_frame
		var catalog := load("res://locale/%s.po" % locale) as Translation
		var expected := _locale_captions(state, catalog)
		var actual: Array[String] = []
		for scope in [_stages, _dialogue]:
			for control: Control in scope.find_children("*", "Control", true, false):
				if control.is_visible_in_tree() and (control is Label or control is Button or control is RichTextLabel):
					if not control.text.is_empty():
						actual.append(control.text)
		for caption in actual:
			if caption in expected:
				expected.erase(caption)
			elif not _check(false, "%s %s stale or unexpected: %s" % [state, locale, caption]):
				_locale_failures += 1
		if not _check(expected.is_empty(), "%s %s catalog captions missing: %s" % [state, locale, expected]):
			_locale_failures += 1
		if not _check(L.current() == locale and paused and root.gui_get_focus_owner() == option,
				"%s %s settings retains focus while paused" % [state, locale]):
			_locale_failures += 1
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	if not _check(not paused and root.gui_get_focus_owner() == focus, state + " restores gameplay focus"):
		_locale_failures += 1


func _locale_captions(state: String, catalog: Translation) -> Array[String]:
	var message := func(id: String) -> String: return catalog.get_message("v2." + id)
	var act = _stages.get_child(0)
	var keys: Array[String] = []
	var expected: Array[String] = []
	match state:
		"Cambridge lightbox":
			keys = ["cambridge.lightbox.heading", "cambridge.lightbox.aligned", "cambridge.lightbox.flip",
				"cambridge.lightbox.loupe", "menu.reset", "cambridge.lightbox.report"]
			expected.assign(["Q −0.5°", "+0.5° E"])
		"Príncipe camp":
			expected.assign(["◆ " + message.call("principe.hotspot.coelostat"), "◇ " + message.call("principe.hotspot.eddington")])
		"Station warmup", "Station totality":
			var station = act._station
			var warmup := state == "Station warmup"
			keys = ["station.drive.title", "station.drive.slower", "station.drive.faster",
				"station.shutter.title", "station.plates.title", "station.plates.exchange"]
			expected.append(message.call("station.plates.count") % [station._holder + 1, station.MAX_HOLDERS])
			var lever := "station.shutter.open" if warmup else "station.shutter.close"
			expected.append(message.call(lever) % message.call("station.key.space"))
			if warmup:
				keys.append_array(["station.clock.warmup", "station.status.standby", "station.drive.keys",
					"station.shutter.closed", "station.warmup.skip", "station.callout.warmup_rule"])
				expected.append(catalog.get_message(StoryScript.C))
				if station._ready_button.visible:
					keys.append("station.warmup.ready")
			else:
				keys.append_array(["station.status.close_on_cloud", "station.look.keys",
					"station.drive.recenter" if absf(station._sim.drive_error) > Sim.DRIVE_DEADBAND else "station.drive.keys"])
				var left := ceili(Sim.TOTALITY_S - station._t_game)
				expected.append(message.call("station.clock.remaining") % [left / 60, left % 60])
				var risk := "short" if station._exposure < 6.0 else ("risk" if station._exposure >= 8.0 else "longer")
				expected.append(message.call("station.exposure.readout") % [station._exposure, message.call("station.exposure." + risk)])
				expected.append(catalog.get_message(station._last_callout_id))
				if station._last_callout_id != "v2.station.callout.cold":
					expected.append(catalog.get_message(StoryScript.C if station._last_callout_id in [
						"v2.station.callout.birds", "v2.station.callout.shutter_open"] else StoryScript.E))
		"Darkroom", "Final darkroom plate":
			keys = ["darkroom.develop.title", "darkroom.develop.agitate", "darkroom.develop.finish", "darkroom.develop.keys",
				"dialogue.continue_hint", "dialogue.log_hint"]
			if state == "Darkroom":
				keys.append("darkroom.develop.skip")
				expected.append(message.call("darkroom.develop.progress") % [1, 1])
			else:
				var plate: Dictionary = act._sim.plates.back()
				var glass := "veiled" if plate.fog >= 0.25 else "clear"
				var streaks := "streaked" if plate.stars > 0 and (plate.trail >= 0.2 or plate.drive_trail > 0.0) else "no_streaks"
				var note: String = message.call("darkroom.plates.note") % [plate.stars,
					message.call("darkroom.plates." + glass), message.call("darkroom.plates." + streaks)]
				expected.append(note.replace("\n", " · "))
				expected.append(catalog.get_message(_dialogue._current.s))
			expected.append(catalog.get_message(_dialogue._current.t))
		"Darkroom measurement":
			keys = ["darkroom.measure.title", "darkroom.measure.keys", "darkroom.plates.title",
				"darkroom.plates.notes", "darkroom.viewer.blink", "darkroom.viewer.displacement",
				"darkroom.viewer.zoom", "darkroom.viewer.record", "darkroom.chart.title", "darkroom.chart.lock"]
			for plate: Dictionary in act._sim.plates:
				expected.append(message.call("darkroom.plates.exposure") % [plate.number, plate.duration])
				expected.append(message.call("darkroom.plates.measured" if plate.read else "darkroom.plates.unmeasured"))
				keys.append("darkroom.plates.include")
			expected.append_array(["0″", "0.87″", "1.75″", "2.6″"])
			expected.append(message.call("darkroom.viewer.dial") % act._dial.value)
			var total: Dictionary = act._sim.combined()
			expected.append(message.call("darkroom.chart.summary") % [message.call("darkroom.chart.combined"),
				"%.2f″ ± %.2f″" % [total.value, total.sigma]])
		"Telegram":
			keys = ["telegram.form.heading", "telegram.form.wire", "telegram.form.reason", "telegram.form.send",
				"telegram.reason.measured_unavailable", "telegram.reason.no_usable", "telegram.reason.corona",
				"telegram.reason.nostars", "telegram.reason.trailed_no_reading"]
			expected.append(message.call("darkroom.result.principe") % message.call("darkroom.result.no_usable"))
			for wire: Dictionary in Judgment.TELEGRAMS:
				expected.append(wire.text if catalog.locale == "en" else "%s\n%s" % [wire.text, catalog.get_message(wire.gloss)])
		"London Newspaper", "London Ledger":
			keys = ["london.newspaper_control", "london.ledger_control", "london.notes", "london.replay_same",
				"london.replay_new", "menu.return_to_title"]
			if state == "London Newspaper":
				keys.append_array(["london.date", "london.report", "london.published", "london.record"])
				var wire: Dictionary = act._telegram
				var cable: String = wire.text if catalog.locale == "en" else catalog.get_message(wire.gloss)
				expected.append(message.call("london.cable") % cable)
				if catalog.locale != "en":
					expected.append(wire.text)
				expected.append(message.call("london.own_plates") % [1, 0])
				expected.append(message.call("london.own") % message.call("london.no_reading"))
			else:
				keys.append_array(["london.ledger.heading", "london.ledger.ashby_intro", "story.london.closing.kit_rain", "story.london.closing.ned"])
				expected.append(message.call("london.ledger.bet") % (message.call("london.ledger.bet_value") % [message.call("ledger.no_bend"), "0″"]))
				expected.append(message.call("london.ledger.annotation") % message.call("story.london.annotation.no_result"))
				expected.append(message.call("london.ledger.ashby_quote") % message.call("story.london.ashby.cloud_wire"))
				expected.append(message.call("story.london.page_read.kit") % message.call("story.principe.page.white_fire"))
	for id in keys:
		expected.append(message.call(id))
	return expected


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


func _joy(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	var release := event.duplicate() as InputEventJoypadButton
	release.pressed = false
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


func _london_check(ok: bool, message: String) -> void:
	if not _check(ok, message):
		_london_failures += 1
