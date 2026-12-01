extends SceneTree
## Play the configured game through its on-screen controls and keyboard shortcuts.

const Judgment := preload("res://scripts/judgment.gd")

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
		if not await _play_route(catalog):
			failures += 1
		if current_scene != null:
			await current_scene._audio.stop_and_drain()
	print("v2 end-to-end suite: %d checks, %d failures" % [_checks, failures])
	quit(0 if failures == 0 else 1)


func _play_route(catalog: Translation) -> bool:
	var main_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	if not _check(change_scene_to_file(main_scene) == OK, "Boot configured main scene"):
		return false
	await scene_changed
	_stages = current_scene.get_node("StageContainer")
	_curtain = current_scene.get_node("FadeCurtain")
	_dialogue = current_scene.get_node("DialogueBar")

	if not await _arrive("Main scene → Title", "title_screen"):
		return false
	if not await _press(_stages, L.t("v2.title.start_journey")):
		return false
	if not await _arrive("Title → Cambridge", "act1_cambridge"):
		return false
	if not await _finish_dialogue("Cambridge opening"):
		return false
	if not await _press(_stages, L.t("v2.cambridge.hotspot.lightbox")):
		return false
	_key(KEY_F)
	for i in 6:
		_key(KEY_E)
	if not await _press(_stages, L.t("v2.cambridge.lightbox.report")):
		return false
	if not await _finish_dialogue("Cambridge prediction"):
		return false

	if not await _arrive("Cambridge → Voyage", "interlude_voyage"):
		return false
	var pages := _stages.get_node("InterludeVoyage/Pages")
	for card in 3:
		if not await _press(_stages, L.t("v2.voyage.continue")):
			return false
		if card < 2 and not await _expect("Voyage card %d settles" % (card + 2),
				func(): return pages.get_child_count() == 1):
			return false

	if not await _arrive("Voyage → Príncipe", "act2_principe"):
		return false
	if not await _finish_dialogue("Príncipe arrival"):
		return false
	if not await _press(_stages, L.t("v2.principe.hotspot.coelostat")):
		return false
	if not await _press(_stages, L.t("v2.station.warmup.skip")):
		return false
	var shutter_key := L.t("v2.station.key.space")
	if not await _expect("Totality enables the shutter",
			func(): return _button(_stages, L.t("v2.station.shutter.open") % shutter_key) != null):
		return false
	# Third contact spoils this plate, giving a deterministic development and
	# no-results telegram route regardless of the randomly chosen sky.
	_key(KEY_SPACE)
	if not _check(_button(_stages, L.t("v2.station.shutter.close") % shutter_key) != null, "Open the eclipse shutter"):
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
	if not await _press(_stages, L.t("v2.darkroom.develop.skip")):
		return false
	if not await _finish_dialogue("Darkroom development"):
		return false
	if not await _press(_stages, "CLOUD. NO RESULTS."):
		return false
	var darkroom := _stages.get_child(0)
	if not await _press(_stages, Judgment.reasons_for(darkroom._sim)[3].text):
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
	var own_choice: String = message.call(annotation + "no_result")
	var published_choice: String = message.call(annotation + "published")
	if not _check(_button(_dialogue, "2.  " + published_choice) != null, "Available published-results annotation"):
		return false
	if not await _press(_dialogue, "1.  " + own_choice):
		return false
	if not _check(not _dialogue.active, "London annotation completes"):
		return false
	var page: Control = darkroom._page
	var news := _visible_labels(page.get_child(0))
	var ledger := _visible_labels(page.get_child(1))
	var own_without_result := {
		"zh_TW": "你手上底片的讀數　無可量測底片",
		"en": "Reading from your plates: No usable plates",
		"ja": "あなたの乾板からの読み取り　測定できる乾板なし",
		"ko": "당신의 건판에서 읽은 값　측정할 수 있는 건판 없음",
	}
	var cable: String = "CLOUD. NO RESULTS." if catalog.locale == "en" else message.call("v2.telegram.gloss.none")
	var bet: String = message.call("v2.london.ledger.bet_value") % [message.call("v2.ledger.no_bend"), "0″"]
	var ashby: String = message.call("v2.london.ledger.ashby_quote") % message.call("v2.story.london.ashby.cloud_wire")
	var kit: String = message.call("v2.story.london.page_read.kit") % message.call("v2.story.principe.page.white_fire")
	var expected_news := [
		message.call("v2.london.date"), message.call("v2.london.report"), message.call("v2.london.published"),
		message.call("v2.london.record"), own_without_result[catalog.locale],
		message.call("v2.london.arcsecond"), message.call("v2.london.cable") % cable,
	]
	if catalog.locale != "en":
		expected_news.append("CLOUD. NO RESULTS.")
	if not _check(news == expected_news, "London news column shows localized published figures and no own result"):
		return false
	if not _check(ledger == [
		message.call("v2.london.ledger.heading"), message.call("v2.london.ledger.bet") % bet,
		message.call("v2.london.ledger.annotation") % own_choice, message.call("v2.london.ledger.ashby_intro"),
		ashby, kit, message.call("v2.story.london.closing.kit_rain"), message.call("v2.story.london.closing.ned"),
	], "London ledger shows the original bet, chosen annotation and Kit's closing"):
		return false
	for id in ["v2.london.notes", "v2.london.replay_same", "v2.london.replay_new", "v2.menu.return_to_title"]:
		if not _check(_button(page, message.call(id)) != null, "London action: " + str(message.call(id))):
			return false
	return true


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
