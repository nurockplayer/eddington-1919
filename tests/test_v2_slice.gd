extends SceneTree
## End-to-end headless verification suite for the v2 vertical slice:
## 1. Boots the actual main scene (res://scenes/v2/game_root.tscn) cleanly.
## 2. Verifies zero fourth-wall disclaimer phrases inside all gameplay screenplay lines.
## 3. Verifies Act 1 Lightbox math & alignment, Voyage interlude, Act 2 Príncipe 302s station
##    (warmup trim, live drift disturbance, shutter open/close, mandatory 4s plate exchange,
##    3rd-contact sunlit washout), and Act 3 Darkroom (develop -> blink/micrometer -> telegraph -> epilogue).
## 4. Verifies menu and window quit requests drain audio before exiting.

const Sim := preload("res://scripts/eclipse_sim.gd")
const FullChart := preload("res://tests/fixtures/darkroom_full_chart.gd")
const StoryScript := preload("res://scripts/v2/story_script_zh.gd")
const OverlayMath := preload("res://scripts/cambridge/overlay_math.gd")
const Judgment := preload("res://scripts/judgment.gd")
const ZH_CATALOG := preload("res://locale/zh_TW.po")
const Checkpoint := preload("res://scripts/checkpoint.gd")
const Plate := preload("res://scripts/plate_render.gd")

class MorseSink extends Node:
	var pattern := ""

	func play_morse_burst(dots_dashes: String) -> float:
		pattern = dots_dashes
		return 0.5


var passed := 0
var failed := 0


class StationSink extends Node:
	signal finished(answers: Dictionary)
	var lines: Array

	func set_mood(_mood: String) -> void:
		pass

	func play_sfx(_kind: String, _volume := -4.0, _pitch := 1.0) -> void:
		pass

	func play(dialogue: Array) -> void:
		lines = dialogue


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: " + msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		if args[0] == "arrival routes":
			await _test_cambridge_locales()
			print("Arrival routes: %d checks, %d failures" % [passed, failed])
			quit(0 if failed == 0 else 1)
			return
		if args[0] == "telegram basis":
			var game := preload("res://scenes/v2/game_root.tscn").instantiate()
			root.add_child(game)
			await _test_darkroom_locales(game._audio, game._dialogue)
			print("Darkroom and telegram: %d checks, %d failures" % [passed, failed])
			quit(0 if failed == 0 else 1)
			return
		if args[0] == "station clarity":
			await _test_station_clarity()
			var audio := StationSink.new()
			root.add_child(audio)
			await _test_station_locales(audio)
			audio.free()
			print("Station clarity: %d checks, %d failures" % [passed, failed])
			quit(0 if failed == 0 else 1)
			return
		if args[0] == "drive drift":
			L.apply("zh_TW")
			_test_drive_drift()
			await _test_checkpoint_continue()
			print("Drive drift and checkpoint: %d checks, %d failures" % [passed, failed])
			quit(0 if failed == 0 else 1)
			return
		if args[0] == "drain timing":
			await _run_drain_timing_case()
		else:
			await _run_quit_case(args[0])
		return

	_test_zero_fourth_wall_breaks()
	_test_opening_pacing()
	_test_story_language()
	_test_title_captions()
	_test_korean_wrap()
	await _test_notes_locales()
	await _test_cambridge_locales()
	await _test_station_clarity()
	_test_drive_drift()
	await _test_full_scene_boot_and_flow()
	await _test_checkpoint_continue()
	await _test_video_settings_persistence()
	_test_quit_drain_wait()
	_test_quit_paths()
	print("v2 slice suite: %d checks, %d failures" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_title_captions() -> void:
	var original_locale := L.current()
	var ids := ["v2.title.start_journey", "v2.title.start_eclipse", "v2.title.notes",
		"v2.menu.settings", "v2.title.quit"]
	for locale: String in L.LOCALES:
		L.apply(locale)
		var catalog := load("res://locale/%s.po" % locale) as Translation
		var title := preload("res://scenes/v2/title_screen.tscn").instantiate()
		root.add_child(title)
		var captions: Array[String] = []
		for button: Button in title.find_children("*", "Button", true, false):
			captions.append(button.text)
		var expected: Array[String] = []
		for id: String in ids:
			expected.append(String(catalog.get_message(id)))
		_check(catalog.locale == locale and not expected.has("") and captions == expected,
			"Title buttons use the %s catalog: got %s, expected %s" % [locale, captions, expected])
		title.free()
	L.apply(original_locale)


func _test_notes_locales() -> void:
	var original_locale := L.current()
	var tabs := ["expedition", "results", "people", "reconstruction"]
	var sentences := {
		"zh_TW": ["英國皇家天文學會與皇家學會派出兩支觀測隊。", "一度有 3,600 角秒。",
			"他和那張 14 號星圖都是創作的，讓人想起戰時從天文台走上前線的年輕人。",
			"遊戲裡的底片是根據觀測條件即時計算出的影像。"],
		"en": ["The Royal Astronomical Society and the Royal Society sent two observing teams.",
			"There are 3,600 arcseconds in a degree.",
			"He and chart 14 are invented, in memory of the young people who left observatories for the front.",
			"The game generates its simulated plates in real time from the observing conditions."],
		"ja": ["英国王立天文学会と王立協会は、二つの観測隊を派遣した。", "1度は3,600秒角にあたる。",
			"彼も14番の星図も創作で、戦時に天文台から前線へ向かった若者たちを思って書かれている。",
			"ゲーム内の乾板は、観測条件に基づくシミュレーションでその場で生成している。"],
		"ko": ["영국 왕립천문학회와 왕립학회는 관측대 두 팀을 보냈다.", "1도는 3,600각초이다.",
			"그와 14번 성도는 모두 지어낸 것으로, 전쟁 때 천문대를 떠나 전선으로 간 젊은이들을 떠올리게 한다.",
			"게임 속 건판은 관측 조건을 바탕으로 실시간 시뮬레이션으로 만든 이미지다."],
	}
	for locale: String in L.LOCALES:
		L.apply(locale)
		var catalog := load("res://locale/%s.po" % locale) as Translation
		var game := preload("res://scenes/v2/game_root.tscn").instantiate()
		root.add_child(game)
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.pressed = true
		for entry: String in ["Title", "Pause", "London"]:
			var opener: Button
			match entry:
				"Title":
					opener = game._stage.find_children("*", "Button", true, false).filter(
						func(button): return button.text == catalog.get_message("v2.title.notes"))[0]
				"Pause":
					game._sim = Sim.new(77)
					game._on_title = false
					game._show_darkroom()
					_finish_dialogue(game._dialogue)
					game._input(esc)
					opener = game._pause.find_children("*", "Button", true, false).filter(
						func(button): return button.text == catalog.get_message("v2.pause.notes"))[0]
				"London":
					var darkroom: Control = game._stage
					darkroom._telegram = Judgment.TELEGRAMS.filter(func(wire): return wire.id == "none")[0]
					darkroom._show_epilogue()
					_finish_dialogue(game._dialogue)
					opener = darkroom._page.get_node("LondonActions").get_child(0)
			var context := "%s Notes from %s" % [locale, entry]
			_check(opener.is_visible_in_tree(), context + " entry is visible")
			opener.pressed.emit()
			var notes: Control = game._notes
			await process_frame
			_check(notes.is_visible_in_tree(), context + " opens")
			var body: RichTextLabel = notes._body_rich
			for index in tabs.size():
				var id: String = "v2.notes." + tabs[index]
				var tab: Button = notes._tab_buttons[index]
				tab.pressed.emit()
				_check(tab.text == catalog.get_message(id + ".title"), context + " title " + tabs[index])
				_check(body.text == catalog.get_message(id + ".body") and body.get_parsed_text().contains(sentences[locale][index]),
					context + " body " + tabs[index])
				if tabs[index] == "results":
					_check(body.get_parsed_text().contains("1.98″ ± 0.12″"), context + " displays the scientific marks")
			if entry == "Title":
				for role in ["normal_font", "bold_font"]:
					var font := body.get_theme_font(role)
					for symbol: String in ["″", "±", "σ"]:
						_check(font.has_char(symbol.unicode_at(0)), "%s Notes %s covers %s" % [locale, role, symbol])
			game._input(esc)
			_check(not notes.visible, context + " closes")
			if entry == "Pause":
				game._input(esc)
		game.free()
	L.apply(original_locale)


func _test_cambridge_locales() -> void:
	var original_locale := L.current()
	var original_scale := GameSettings.text_scale
	for locale: String in L.LOCALES:
		L.apply(locale)
		var catalog := load("res://locale/%s.po" % locale) as Translation
		var game := preload("res://scenes/v2/game_root.tscn").instantiate()
		root.add_child(game)
		GameSettings.text_scale = 1.2
		GameSettings.refresh_fonts(self)
		_press_button(game._stage, String(catalog.get_message("v2.title.start_journey")))
		while game._transitioning:
			await process_frame
		var dialogue: Control = game._dialogue
		var prefix := "v2.story.cambridge."
		_check(dialogue._body_lbl.text == catalog.get_message(prefix + "opening.rain"),
			"%s opens with localized narration" % locale)
		while dialogue._current.get("key", "") != "opening_tea":
			dialogue._finish_reveal()
			dialogue._advance_or_reveal()
		dialogue._finish_reveal()
		var sip := String(catalog.get_message(prefix + "opening.tea_sip"))
		var share := String(catalog.get_message(prefix + "opening.tea_share"))
		_check(dialogue._choice_buttons[0].text == "1.  " + sip
			and dialogue._choice_buttons[1].text == "2.  " + share,
			"%s renders the tea choices in order" % locale)
		dialogue._choice_buttons[1].pressed.emit()
		var reply := String(catalog.get_message(prefix + "opening.tea_share_reply"))
		var kit := String(catalog.get_message("v2.speaker.kit"))
		var player := String(catalog.get_message("v2.speaker.player"))
		_check(dialogue._body_lbl.text == reply and dialogue._answers.get("opening_tea") == 1,
			"%s tea choice 2 selects its localized reply" % locale)
		_check(dialogue._speaker_lbl.text == kit and dialogue._portrait_frame.visible
			and dialogue._portrait_rect.texture.resource_path == "res://assets/art/portraits/kit_engraving.jpg",
			"%s shows Kit's caption and portrait on the reply" % locale)
		dialogue.toggle_log(true)
		var log: String = dialogue._log_rich.get_parsed_text()
		_check(log.contains(player + "　" + share) and log.contains(kit + "　" + reply),
			"%s log renders the selected label and reply with their speaker captions" % locale)
		dialogue.toggle_log(false)
		_finish_dialogue(dialogue, {"opening_room": 0})
		var hotspots: Dictionary = game._stage._stage._hotspots
		for id: String in ["lightbox", "gramophone", "kit", "empty_desk"]:
			var mark := "◆ " if id == "lightbox" else "◇ "
			_check(hotspots[id].text == mark + String(catalog.get_message("v2.cambridge.hotspot." + id)),
				"%s displays the localized %s hotspot" % [locale, id])
		for hint in [
			["empty_desk", "empty_desk.neds_desk"],
			["kit", "kit_hint.mirrored_number"],
			["gramophone", "gramophone.needle_down"],
			["gramophone", "gramophone.needle_up"],
		]:
			hotspots[hint[0]].pressed.emit()
			_check(dialogue._body_lbl.text == catalog.get_message(prefix + hint[1]),
				"%s displays the %s line from its catalog" % [locale, hint[1]])
			_finish_dialogue(dialogue)
		hotspots.lightbox.pressed.emit()
		await _test_cambridge_lightbox(game._stage._desk, catalog)
		var climax := prefix + "climax."
		_check(dialogue._body_lbl.text == catalog.get_message(climax + "visitors_arrive"),
			"%s opens the proposal with localized narration" % locale)
		var pick := L.LOCALES.find(locale)
		var light_question := pick % 3
		var saw_sheet := false
		while dialogue.active and dialogue._current.get("key", "") != "bet_1917":
			saw_sheet = saw_sheet or dialogue._body_lbl.text == catalog.get_message(climax + "sheet_analogy")
			dialogue._finish_reveal()
			if dialogue._current.get("key", "") == "light_question":
				dialogue._choice_buttons[light_question].pressed.emit()
			else:
				dialogue._advance_or_reveal()
		_check(saw_sheet == (light_question == 2), "%s shows the sheet analogy on question 3 only" % locale)
		var preview: Control = game._stage._desk._preview_row
		_press_button(preview, L.t("v2.cambridge.deflection.continue"))
		_check(dialogue._body_lbl.text == catalog.get_message(climax + "sign_ledger")
			and dialogue._body_lbl.text.contains("0.87″"),
			"%s displays Ashby's localized ledger rule" % locale)
		dialogue._finish_reveal()
		var entries := ["no_bend", "half", "full", "blank"]
		var units := ["0″", "0.87″", "1.75″"]
		for index in entries.size():
			var caption := String(catalog.get_message(climax + "bet_" + entries[index]))
			_check(dialogue._choice_buttons[index].text == "%d.  %s" % [index + 1, caption]
				and (index == units.size() or caption.contains(units[index])),
				"%s displays ledger entry %d in order" % [locale, index + 1])
		var chosen := String(catalog.get_message(climax + "bet_" + entries[pick]))
		var signed := String(catalog.get_message(climax + "reply_" + entries[pick]))
		var ashby := String(catalog.get_message("v2.speaker.ashby"))
		dialogue._choice_buttons[pick].pressed.emit()
		_check(dialogue._body_lbl.text == signed, "%s shows the selected ledger reply" % locale)
		dialogue.toggle_log(true)
		log = dialogue._log_rich.get_parsed_text()
		_check(log.contains(player + "　" + chosen) and log.contains(ashby + "　" + signed),
			"%s logs the localized ledger entry and reply" % locale)
		dialogue.toggle_log(false)
		_finish_dialogue(dialogue)
		_check(game._bet_1917 == pick and root.get_node("Story").bet_1917 == {"pick": pick, "sure": 1},
			"%s records the same ledger index selected on screen" % locale)
		while game._transitioning:
			await process_frame
		await _test_voyage_locale(game._stage, catalog)
		while game._transitioning:
			await process_frame
		await _test_principe_locale(game, catalog, "Cambridge question %d" % (light_question + 1))
		game.free()

		game = preload("res://scenes/v2/game_root.tscn").instantiate()
		root.add_child(game)
		_press_button(game._stage, String(catalog.get_message("v2.title.start_eclipse")))
		while game._transitioning:
			await process_frame
		await _test_principe_locale(game, catalog, "direct")
		game.free()
	L.apply(original_locale)
	GameSettings.text_scale = original_scale


func _test_cambridge_lightbox(desk: Control, catalog: Translation) -> void:
	var prefix := "v2.cambridge.lightbox."
	var heading: Label = desk._status.get_parent().get_child(0)
	var row: HBoxContainer = desk._report_button.get_parent()
	var flip: Button = row.get_child(0)
	var rotate_right: Button = row.get_child(2)
	_check(heading.text == catalog.get_message(prefix + "heading")
		and flip.text == catalog.get_message(prefix + "flip")
		and row.get_child(1).text == "Q −0.5°" and rotate_right.text == "+0.5° E"
		and desk._loupe_button.text == catalog.get_message(prefix + "loupe")
		and row.get_child(4).text == catalog.get_message("v2.menu.reset")
		and desk._leave_button.text == catalog.get_message(prefix + "leave")
		and desk._report_button.text == catalog.get_message(prefix + "report"),
		"%s displays the lightbox heading and action captions" % catalog.locale)
	_check(desk.visible and desk._status.text == catalog.get_message(prefix + "align_prompt"),
		"%s shows the unaligned lightbox prompt" % catalog.locale)
	desk._loupe_button.button_pressed = true
	desk._loupe_button.pressed.emit()
	desk._inspect(desk._paper_point(desk.COPY_NUMBER))
	var north: Vector2 = (desk.NORTH_TAIL + desk.NORTH_TIP) * 0.5
	desk._inspect(desk._plate_point(north.rotated(deg_to_rad(OverlayMath.SOURCE_TILT_DEG))))
	flip.pressed.emit()
	for step in 6:
		rotate_right.pressed.emit()
	desk._inspect(desk._plate_point(OverlayMath.speck_point()))
	_check(desk.aligned and desk._report_button.is_visible_in_tree()
		and desk._status.text == catalog.get_message(prefix + "aligned"),
		"%s mirrors and rotates the tracing to the localized aligned state" % catalog.locale)
	var clues: Array[String] = []
	for id: String in ["mirrored_number", "tilted_arrow", "faint_speck"]:
		clues.append(String(catalog.get_message(prefix + id)))
	_check(desk.speck_found and desk._log.text == "\n".join(clues),
		"%s logs all three localized lightbox clues" % catalog.locale)
	var parent_size: Vector2 = desk.get_parent().size
	for dimensions in [Vector2(1280, 720), Vector2(1920, 1080)]:
		desk.offset_right = dimensions.x - parent_size.x
		desk.offset_bottom = dimensions.y - parent_size.y
		await process_frame
		await process_frame
		var fits: bool = desk.size == dimensions and desk.get_global_rect().encloses(row.get_global_rect())
		for caption: Label in [heading, desk._status, desk._log]:
			fits = fits and caption.get_line_count() == caption.get_visible_line_count() \
				and desk.get_global_rect().encloses(caption.get_global_rect())
		_check(fits, "%s lightbox captions fit at %s with 1.2× text" % [catalog.locale, dimensions])
	desk._report_button.pressed.emit()


func _test_voyage_locale(voyage: Control, catalog: Translation) -> void:
	var next: Button = voyage.get_node("Footer").get_child(1)
	_check(next.text == catalog.get_message("v2.voyage.continue"), "%s localizes the voyage advance button" % catalog.locale)
	var protected_lines: Array = {
		"en": ["Mr Ashby did not come to see us off. The magnifying glass is in my pocket.", "The page Kit dated is still white."],
		"ja": ["アシュビー先生は見送りに来なかった。拡大鏡は私のポケットにある。", "キットが日付を書いたあの頁は、まだ白い。"],
		"zh_TW": ["Ashby 先生沒有來送行。放大鏡在我口袋裡。", "Kit 寫了日期的那一頁，還是白的。"],
		"ko": ["애슈비 선생님은 배웅하러 오지 않으셨다. 돋보기는 내 주머니에 있다.", "키트가 날짜를 적어 둔 그 쪽은 아직 하얗다."],
	}[catalog.locale]
	var pages := ["tribunal", "workbook", "funchal", "principe", "blank_page"]
	var progress: Label = voyage.get_node("Footer").get_child(0)
	var has_five_pages := progress.text == "● ○ ○ ○ ○    1 / 5"
	_check(has_five_pages, "%s starts the voyage on page 1 of 5" % catalog.locale)
	if not has_five_pages:
		return
	var smallest := Vector2(GameSettings.RESOLUTIONS[0])
	var parent_size: Vector2 = voyage.get_parent().size
	voyage.offset_right = smallest.x - parent_size.x
	voyage.offset_bottom = smallest.y - parent_size.y
	var original_scale := GameSettings.text_scale
	var motion := GameSettings.reduced_motion
	GameSettings.reduced_motion = false
	voyage._process(16.0)
	_check(voyage._engraving.scale.x > 1.0, "Voyage plate zooms with motion enabled")
	GameSettings.reduced_motion = true
	voyage._process(16.0)
	_check(voyage._engraving.scale == Vector2.ONE, "Reduced motion suppresses voyage plate zoom")
	GameSettings.reduced_motion = motion
	for index in pages.size():
		var card: String = pages[index]
		var fields: Array[String] = []
		for field: String in ["date", "title", "body"]:
			fields.append(String(catalog.get_message("v2.voyage.%s.%s" % [card, field])))
		var copy := _labels(voyage._card)
		_check(copy == "\n".join(fields) + "\n",
			"%s renders %s as voyage page %d" % [catalog.locale, card, index + 1])
		var dots := progress.text.split(" ", false)
		_check(dots.size() == 8 and dots[index] == "●" and dots.count("○") == 4
			and progress.text.ends_with("%d / 5" % (index + 1)),
			"%s shows five progress dots and the fraction for %s" % [catalog.locale, card])
		if card == "workbook" or card == "blank_page":
			var line: String = protected_lines[0 if card == "workbook" else 1]
			_check(copy.strip_edges().ends_with(line), "%s preserves the last line of %s" % [catalog.locale, card])
		if card == "tribunal" and catalog.locale == "zh_TW":
			_check(copy.contains("條件是繼續做手上的天文工作")
				and copy.strip_edges().ends_with("紙上只准了一年。") and not copy.contains("監獄"),
				"Kit's note ties the one-year exemption to continuing the work")
		for text_scale: float in GameSettings.TEXT_SCALES:
			GameSettings.text_scale = text_scale
			GameSettings.refresh_fonts(self)
			await process_frame
			await process_frame
			var button_rect := next.get_global_rect()
			var bounds := voyage.get_global_rect()
			var fits := bounds.size == smallest and bounds.encloses(button_rect)
			for caption: Label in voyage._card.find_children("*", "Label", true, false):
				var rect := caption.get_global_rect()
				fits = fits and bounds.encloses(rect) and rect.end.y <= button_rect.position.y \
					and caption.get_line_count() == caption.get_visible_line_count()
			_check(fits, "%s %s voyage fits above Continue at %s and %.2f×" %
				[catalog.locale, card, smallest, text_scale])
		GameSettings.text_scale = original_scale
		GameSettings.refresh_fonts(self)
		if card == "funchal":
			var accept := InputEventKey.new()
			accept.keycode = KEY_ENTER
			accept.pressed = true
			root.push_input(accept)
			_check(voyage._turning, "Enter turns the Funchal page")
		else:
			next.pressed.emit()
		if card != "blank_page":
			while voyage._turning:
				await process_frame


func _test_korean_wrap() -> void:
	var original_locale := L.current()
	L.apply("ko")
	var text := "이것은 한국어로"
	var label := V2Palette.make_label(text)
	var rich := V2Palette.make_rich(text)
	var font := label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	var width := ceilf(font.get_string_size("이것은 한", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 1
	for control: Control in [label, rich]:
		root.add_child(control)
		control.size = Vector2(width, 140)
	_check(label.get_line_count() == 2
		and label.get_character_bounds(4).position.y > label.get_character_bounds(0).position.y
		and label.get_character_bounds(4).position.y == label.get_character_bounds(7).position.y,
		"Korean Label wraps the whole second word to the next line")
	_check(rich.get_line_count() == 2 and rich.get_character_line(4) == 1
		and rich.get_character_line(7) == 1,
		"Korean RichTextLabel wraps the whole second word to the next line")
	label.free()
	rich.free()
	L.apply(original_locale)


func _test_principe_locale(game: Control, catalog: Translation, entry: String) -> void:
	var dialogue: Control = game._dialogue
	var camp: Control = game._stage
	var route := "%s %s" % [catalog.locale, entry]
	_check(camp.scene_file_path == "res://scenes/v2/act2_principe.tscn", route + " reaches the camp scene")
	var arrival := "v2.story.principe.arrival."
	var arrival_ids := [arrival + "two_years", arrival + "twice_the_bend"]
	if not game._from_cambridge:
		arrival_ids.append(arrival + "dyson")
	arrival_ids.append(arrival + "clockmaker")
	var previous_size := game.size
	var previous_scale := GameSettings.text_scale
	game.size = Vector2(1280, 720)
	GameSettings.text_scale = 1.2
	GameSettings.refresh_fonts(self)
	var spoken: Array[String] = []
	while dialogue.active:
		dialogue._finish_reveal()
		await process_frame
		await process_frame
		spoken.append(dialogue._body_lbl.text)
		_check(game.get_global_rect().encloses(dialogue._dock.get_global_rect())
			and dialogue._body_lbl.get_visible_line_count() == dialogue._body_lbl.get_line_count(),
			route + " arrival card %d fits at 1280 × 720 and 1.2×" % spoken.size())
		if dialogue._current.t == arrival + "twice_the_bend":
			_check(dialogue._speaker_lbl.text == catalog.get_message(StoryScript.E),
				route + " hears Eddington explain the bend")
		dialogue._advance_or_reveal()
	var localized: Array[String] = []
	for id: String in arrival_ids:
		localized.append(String(catalog.get_message(id)))
	_check(spoken == localized, route + " hears one explanation before Cottingham")
	game.size = previous_size
	GameSettings.text_scale = previous_scale
	GameSettings.refresh_fonts(self)

	var hotspots: Dictionary = camp._camp._hotspots
	_check(hotspots.coelostat.text == "◆ " + String(catalog.get_message("v2.principe.hotspot.coelostat"))
		and hotspots.eddington.text == "◇ " + String(catalog.get_message("v2.principe.hotspot.eddington")),
		route + " localizes the camp hotspots")
	hotspots.eddington.pressed.emit()
	_check(dialogue._body_lbl.text == catalog.get_message(arrival + "shutter_advice"), route + " localizes the shutter advice")
	_finish_dialogue(dialogue)
	var sim: Sim = game._sim
	# Cover both skies across the two existing routes. Generated skies always have gaps.
	if not game._from_cambridge:
		sim.gaps.clear()
		sim._make_clouds()
	hotspots.coelostat.pressed.emit()
	var station: Control = camp._station
	station._begin_hush()
	station._begin_totality()
	var saw_gap := false
	while station._phase == station.Phase.TOTALITY:
		station._advance_totality(0.2)
		saw_gap = saw_gap or sim.cloud_over_sun(station._t_game) < 0.4
	_check(saw_gap == game._from_cambridge and sim.plates.is_empty(),
		route + " finishes with the intended sky and zero exposures")
	while not dialogue.active:
		await process_frame

	var debrief := "v2.story.principe.debrief."
	var sunlight := String(catalog.get_message(debrief + "sunlight"))
	_check(dialogue._body_lbl.text == sunlight, route + " shows the localized return of sunlight")
	dialogue._finish_reveal()
	dialogue._advance_or_reveal()
	var zero_exposures := {
		"zh_TW": "一張都沒拍到。手上沒有底片，今天就沒得量。",
		"en": "We never got a plate. With nothing in hand, there's nothing to measure today.",
		"ja": "一枚も撮れなかった。乾板がなければ、今日は何も測れない。",
		"ko": "한 장도 못 찍었네. 손에 건판이 없으니 오늘은 잴 것도 없어.",
	}
	_check(dialogue._body_lbl.text == zero_exposures[catalog.locale],
		route + " reports zero exposures without making a claim about cloud gaps")
	dialogue._finish_reveal()
	dialogue._advance_or_reveal()
	var prompt := String(catalog.get_message(debrief + ("ask_kit_page" if game._from_cambridge else "ask_workbook")))
	_check(dialogue._body_lbl.text == prompt, route + " asks the localized page question")
	dialogue._finish_reveal()
	# Exact labels ensure every choice stays with the desk, or leaves the page blank.
	var page_lines := {
		"zh_TW": ["「天黑得像有人把蓋子闔上。濕袖口貼著手腕，手背發涼。」", "「我沒抬頭。我看的是星點和雲縫。」", "「先空著。等照片洗出來再寫。」"],
		"en": ["“It went dark as if someone had shut a lid. My wet cuff clung to my wrist, and the back of my hand felt cold.”", "“I didn't look up. I was watching the star and the gaps in the cloud.”", "“Leave it blank for now. I'll write when the photographs are developed.”"],
		"ja": ["「だれかが蓋を閉じたように暗くなった。濡れた袖口が手首に貼りつき、手の甲が冷えた。」", "「顔は上げなかった。見ていたのは、星の点と雲の切れ間。」", "「まだ空けておく。写真が現像できてから書く。」"],
		"ko": ["“누가 뚜껑을 덮은 것처럼 어두워졌다. 젖은 소맷부리가 손목에 달라붙고 손등이 서늘했다.”", "“고개를 들지 않았다. 내가 본 건 별과 구름 틈이다.”", "“일단 비워 둔다. 사진이 현상되면 쓰겠다.”"],
	}
	var choices: Array = page_lines[catalog.locale]
	var pick := 0 if game._from_cambridge else 1 + L.LOCALES.find(catalog.locale) % 2
	var chosen: String = choices[pick]
	for index in choices.size():
		_check(dialogue._choice_buttons[index].text == "%d.  %s" % [index + 1, choices[index]],
			"%s shows truthful localized page choice %d in order" % [route, index + 1])
	dialogue._choice_buttons[pick].pressed.emit()
	dialogue.toggle_log(true)
	var log: String = dialogue._log_rich.get_parsed_text()
	var player := String(catalog.get_message("v2.speaker.player"))
	_check(log.contains(localized[0]) and log.contains(sunlight) and log.contains(prompt) and log.contains(player + "　" + chosen),
		route + " logs the localized arrival, debrief and selected choice")
	dialogue.toggle_log(false)
	_finish_dialogue(dialogue)
	while game._transitioning:
		await process_frame
	var darkroom: Control = game._stage
	_check(game._kit_page == pick and darkroom._kit_page == pick, route + " carries the selected page index into the darkroom")
	_finish_dialogue(dialogue)
	darkroom._choose_wire(Judgment.TELEGRAMS.filter(func(t): return t.id == "none")[0])
	darkroom._choose_reason("uncertain")
	await _send_telegram(darkroom)
	_finish_dialogue(dialogue, {"london_annotation": 0})
	var readback := {
		"zh_TW": ["Kit 把那一頁念了兩遍：%s", "劍橋天文台裡，有人把你工作簿上那一頁念了兩遍：%s"],
		"en": ["Kit read that page aloud twice: %s", "At the Cambridge Observatory, someone read that page of your workbook aloud twice: %s"],
		"ja": ["キットはその頁を二度読み上げた。%s", "ケンブリッジ天文台で、だれかがあなたの作業帳のその頁を二度読み上げた。%s"],
		"ko": ["키트는 그 쪽을 두 번 소리 내어 읽었다. %s", "케임브리지 천문대에서 누군가 당신 작업 공책의 그 쪽을 두 번 소리 내어 읽었다. %s"],
	}
	var expected: String = readback[catalog.locale][int(not game._from_cambridge)] % chosen
	_check(darkroom._stage == darkroom.Stage.EPILOGUE and expected in _labels(darkroom._page).split("\n"),
		route + " renders the full localized London readback line")
	if catalog.locale == "en":
		var cjk := RegEx.create_from_string("[\\p{Han}\\p{Hiragana}\\p{Katakana}\\p{Hangul}]")
		_check(cjk.search(expected) == null, route + " readback contains no CJK text")


func _test_quit_paths() -> void:
	# Each request can terminate its own game process while this suite records the result.
	for entry in ["title menu", "pause menu", "window close"]:
		var output: Array = []
		var status := OS.execute(OS.get_executable_path(), [
			"--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--script", "res://tests/test_v2_slice.gd", "--", entry,
		], output, true)
		var transcript := str(output)
		_check(status == 0 and "Audio drained before exit" in transcript,
			"%s must stop every audio player and wait for the mixer before exit (child exit %d)\n%s" % [entry, status, transcript])


func _test_quit_drain_wait() -> void:
	var output: Array = []
	var status := OS.execute(OS.get_executable_path(), [
		"--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/test_v2_slice.gd", "--", "drain timing",
	], output, true)
	_check(status == 0, "Drain duration regression:\n%s" % str(output))


func _run_drain_timing_case() -> void:
	var audio := preload("res://scripts/v2/audio_director.gd").new()
	root.add_child(audio)
	await process_frame
	var started_frame := Engine.get_process_frames()
	await audio.stop_and_drain()
	var elapsed_frames := Engine.get_process_frames() - started_frame
	_check(elapsed_frames >= 15,
		"Drain must span at least 250 ms at 60 FPS (got %d frames)" % elapsed_frames)
	audio.queue_free()
	await process_frame
	quit(0 if failed == 0 else 1)


func _run_quit_case(entry: String) -> void:
	create_timer(3.0, true, false, true).timeout.connect(func():
		printerr("Timed out waiting for quit: " + entry)
		quit(1)
	)
	var game := (load("res://scenes/v2/game_root.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame

	var players: Array[AudioStreamPlayer] = []
	for child in game._audio.get_children():
		if child is AudioStreamPlayer:
			var player := child as AudioStreamPlayer
			player.stream = game._audio._rain_player.stream
			players.append(player)
			player.play()
	var expect_paused := entry != "title menu"
	if expect_paused:
		game._toggle_pause()
	# Pausing suspends playback but keeps the stream until it is stopped.
	if paused != expect_paused or players.any(func(player: AudioStreamPlayer) -> bool: return not player.has_stream_playback()):
		printerr("Quit case needs the expected pause state and active audio: " + entry)
		quit(1)
		return

	# Check every music and SFX player before the 250 ms drain finishes.
	create_timer(0.20, true, false, true).timeout.connect(func():
		if players.all(func(player: AudioStreamPlayer) -> bool: return not player.has_stream_playback()):
			print("Audio drained before exit")
	)
	match entry:
		"title menu":
			_press_button(game._stage, "離開")
		"pause menu":
			_press_button(game._pause, "離開遊戲")
		"window close":
			root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
			root.close_requested.emit()


func _press_button(menu: Control, caption: String) -> void:
	for button: Button in menu.find_children("*", "Button", true, false):
		if button.text == caption and button.is_visible_in_tree() and button.can_process():
			button.pressed.emit()
			return
	printerr("Could not press menu button: " + caption)
	quit(1)


func _test_zero_fourth_wall_breaks() -> void:
	var banned := ["時間壓縮", "遊戲的曝光模型", "重建場景", "非歷史照片", "示意重建", "推測重建", "這是虛構的"]
	var batches: Array = [
		StoryScript.act1_opening(),
		StoryScript.act1_empty_desk(),
		StoryScript.act1_kit_hint(false, false),
		StoryScript.act1_kit_hint(true, false),
		StoryScript.act1_kit_hint(true, true),
		StoryScript.act1_gramophone(true),
		StoryScript.act1_gramophone(false),
		StoryScript.act1_climax_clash(true),
		StoryScript.act1_climax_clash(false),
		StoryScript.act1_ledger(),
		StoryScript.act2_arrival(true),
		StoryScript.act2_arrival(false),
		StoryScript.act2_post_totality(0, 0, 0, true, false),
		StoryScript.act2_post_totality(3, 2, 0, true, true),
		StoryScript.act2_post_totality(2, 0, 1, false, true),
		StoryScript.act2_post_totality(1, 0, 0, false, false),
		StoryScript.act3_darkroom_intro(0, false),
		StoryScript.act3_darkroom_intro(4, true),
		StoryScript.act3_after_develop(0),
		StoryScript.act3_after_develop(2),
		StoryScript.act3_after_develop(2, 3),
		StoryScript.act3_first_blink(),
		StoryScript.act3_plate_excluded(),
		StoryScript.act3_plate_excluded(1),
		StoryScript.act3_telegram_readers(),
		StoryScript.act3_telegram_readers(1),
		StoryScript.act3_telegram_response({"fit": 2, "clean": true}, "hopeful", 1),
		StoryScript.act3_telegram_response({"fit": 0, "clean": false}, "confirmed", 2),
		StoryScript.act3_telegram_response({"fit": 2, "clean": true}, "undecided", 3),
		StoryScript.act3_telegram_response({"fit": 2, "clean": true}, "none", 0),
	]
	for batch in batches:
		_audit_dialogue(batch, banned)
	var cards := StoryScript.interlude_cards()
	for card in cards:
		var copy := String(ZH_CATALOG.get_message(card.title)) + String(ZH_CATALOG.get_message(card.body))
		for word in banned:
			_check(not copy.contains(word), "Voyage cards avoid " + word)
	for script in ["act1_cambridge", "desk_lightbox", "act2_principe", "desk_eclipse_station", "act3_darkroom"]:
		var source := FileAccess.get_file_as_string("res://scripts/v2/%s.gd" % script)
		_check(not source.is_empty(), "Audit gameplay UI in " + script)
		for word in banned:
			_check(not source.contains(word), "%s UI avoids %s" % [script, word])


## STORY_V3_REVIEW #4 and #8: replies never grade the player, and the words a
## newcomer was never taught stay out of everything except the notes.
func _test_story_language() -> void:
	var grading := ["謹慎", "誠實", "準", "恰如其分", "炸開", "科學該有的樣子"]
	for wire in ["confirmed", "hopeful", "undecided", "none"]:
		for fit in 3:
			for clean in [true, false]:
				for bet in [-1, 0, 1, 2, 3]:
					var reply := StoryScript.act3_telegram_response({"fit": fit, "clean": clean}, wire, bet)
					_check(not reply.is_empty(), "Every telegram gets a reply (%s, fit %d)" % [wire, fit])
					_audit_dialogue(reply, grading)
	var hopeful := StoryScript.act3_telegram_response({"fit": 2, "clean": true}, "hopeful", 1)
	var question := String(ZH_CATALOG.get_message(hopeful[0].t))
	_check(question.contains("隔著雲，有希望") and question.contains("劍橋") and question.contains("問號"),
		"'Through cloud, hopeful' is the Cambridge question mark")
	var no_result := StoryScript.act3_telegram_response({"fit": 2, "clean": true}, "none", 1)
	_check(String(ZH_CATALOG.get_message(no_result[1].t)).contains("空白也是紀錄"),
		"The no-result route keeps 'a blank is a record'")
	_check(String(ZH_CATALOG.get_message(StoryScript.act3_darkroom_intro(0, false, 1)[1].t)).contains("Kit")
		and String(ZH_CATALOG.get_message(StoryScript.act3_after_develop(0, 1).back().t)).contains("Kit"),
		"Empty-handed routes also hear who will read the cable")
	_check(not StoryScript.act3_after_develop(2).reduce(func(all, entry): return all + entry.t, "").contains("Ned")
		and not String(ZH_CATALOG.get_message(StoryScript.act3_telegram_readers()[0].t)).contains("Kit"),
		"Players who skipped Cambridge are not told about people they never met")
	var untaught := ["σ", "誤差棒", "合併", "接觸", "[b]B[/b]", "按 B", "今晚的雲", "Dyson", "Eddington 台長", "Cottingham"]
	for script in ["story_script_zh", "act1_cambridge", "act2_principe", "desk_eclipse_station", "act3_darkroom", "title_screen"]:
		var visible := ""
		for line in FileAccess.get_file_as_string("res://scripts/v2/%s.gd" % script).split("\n"):
			if not line.strip_edges().begins_with("#"):
				visible += line.get_slice("\t# ", 0) + "\n"
		_check(not visible.is_empty(), "Audit story language in " + script)
		for word in untaught:
			_check(not visible.contains(word), "%s avoids '%s'" % [script, word])
	_check(ZH_CATALOG.get_message(StoryScript.E) == "愛丁頓" and ZH_CATALOG.get_message(StoryScript.C) == "科廷漢姆",
		"Historical speakers use the same names as the cards and notes")
	_check(String(ZH_CATALOG.get_message("v2.notes.people.body")).contains("[b]Ned[/b]"), "Ned is listed as a created character")


func _audit_dialogue(entries: Array, banned: Array) -> void:
	for entry in entries:
		var lines: Array = [entry.t] + entry.get("choices", [])
		for message: String in lines:
			var line := String(ZH_CATALOG.get_message(message)) if message.begins_with("v2.") else message
			for word in banned:
				_check(not line.contains(word), "Dialogue must not contain '%s': %s" % [word, line])
		for branch in entry.get("then", []):
			_audit_dialogue(branch, banned)


func _test_opening_pacing() -> void:
	var opening := StoryScript.act1_opening()
	var choice_beats := opening.filter(func(entry): return entry.has("choices"))
	_check(opening.size() + 2 >= 8 and opening.size() + 2 <= 11, "Opening gives 8–11 lines including both replies")
	_check(choice_beats.map(func(entry): return entry.key) == ["opening_tea", "opening_room"], "Two warm choices before light-box work")
	for beat in choice_beats:
		_check(beat.choices.size() == 2 and beat.then.size() == 2, "Each opening choice has two replies")
	_check(StoryScript.act1_empty_desk().size() == 2, "Empty desk is a two-line optional reflection")
	var clash := StoryScript.act1_climax_clash(true)
	var text := "\n".join(clash.map(func(entry): return ZH_CATALOG.get_message(entry.t)))
	_check(text.contains("Ned") and "\n".join(opening.map(func(entry): return ZH_CATALOG.get_message(entry.t))).contains("Ned"),
		"The dead student is named on the required path")
	_check(text.find("海王星") >= 0 and text.find("海王星") < text.find("星光擦過太陽"),
		"Ashby's reason comes before Eddington's question")
	var lines := clash.map(func(entry): return String(entry.t).get_slice(".", 4))
	_check("bending_question" in lines and "bending_starlight" not in lines
		and "coin_at_distance" not in lines and "how_to_see_it" not in lines,
		"The preview takes over the spoken comparison")
	for speck_found in [true, false]:
		var route := StoryScript.act1_climax_clash(speck_found) + StoryScript.act1_ledger()
		var dialogue := "\n".join(route.map(func(entry): return ZH_CATALOG.get_message(entry.t)))
		var heading := "偏折角（角秒，″）"
		var ledger := String(ZH_CATALOG.get_message("v2.story.cambridge.climax.sign_ledger"))
		_check(dialogue.count("角秒") == 1 and ledger.find(heading) >= 0 and ledger.find(heading) < ledger.find("0.87″"),
			"Cambridge names arcseconds once in the ledger before the first figure (speck found: %s)" % speck_found)
	var question: Dictionary = clash.filter(func(entry): return entry.get("key") == "light_question")[0]
	_check(String(ZH_CATALOG.get_message(question.then[0][0].t)).contains("日全食")
		and String(ZH_CATALOG.get_message(question.then[1][0].t)).contains("兩張一疊"),
		"The two questions lead with different plain-language answers")
	for branch: Array in question.then:
		var answers := "\n".join(branch.map(func(entry): return ZH_CATALOG.get_message(entry.t)))
		_check(answers.contains("日全食") and answers.contains("兩張一疊"), "Every question still teaches the eclipse and the two photographs")
	# Eddington never lectures: at most three of his lines between other voices or a player choice.
	for pick in question.choices.size():
		var run := 0
		var longest := 0
		var spoken: Array = []
		for entry: Dictionary in clash:
			spoken.append(entry)
			if entry.get("key") == "light_question":
				spoken.append({"s": StoryScript.YOU})
				spoken.append_array(entry.then[pick])
		for entry: Dictionary in spoken:
			run = run + 1 if entry.s == StoryScript.E else 0
			longest = maxi(longest, run)
		_check(longest <= 3, "Eddington speaks at most three lines in a row (question %d)" % pick)
	var bet: Dictionary = StoryScript.act1_ledger()[0]
	var ledger_rule := String(ZH_CATALOG.get_message(bet.t))
	_check(bet.s == StoryScript.A and ledger_rule.contains("簽") and ledger_rule.contains("不能擦") and ledger_rule.contains("旁邊補"),
		"Ashby signs the ledger and states its rule")
	_check(bet.choices.size() == 4 and bet.then.size() == 4, "The ledger keeps its four entries")
	_audit_dialogue(opening + clash + StoryScript.act1_ledger() + StoryScript.act2_arrival(true) + StoryScript.act3_after_develop(2),
		["星場複核", "經典微粒", "定天鏡", "時鐘驅動", "閃爍比對", "測微旋鈕", "誤差棒"])


func _send_telegram(darkroom: Control) -> void:
	darkroom._send.pressed.emit()
	# Let the pause-aware reply timer finish before advancing the dialogue.
	await create_timer(2.1, false).timeout


func _finish_dialogue(dialogue: Control, choices: Dictionary = {}) -> String:
	var spoken := ""
	while dialogue.active:
		spoken += dialogue._body_lbl.text + "\n"
		dialogue._finish_reveal()
		if dialogue._current.has("choices"):
			dialogue._pick_choice(choices[dialogue._current.key])
		else:
			dialogue._advance_or_reveal()
	return spoken


func _labels(scope: Node) -> String:
	var text := ""
	for label: Label in scope.find_children("*", "Label", true, false):
		text += label.text + "\n"
	return text


## Plays a darkroom from the red lamp to the London page and returns its text.
func _to_london(root_scene: Node, sim, value: float, wire: String, reason: String, bet: int, page: int, note := 0) -> Dictionary:
	var dialogue: Control = root_scene._dialogue
	var darkroom := (load("res://scenes/v2/act3_darkroom.tscn") as PackedScene).instantiate()
	root.add_child(darkroom)
	await process_frame
	darkroom.start_act(sim, dialogue, root_scene._audio, bet, page)
	_finish_dialogue(dialogue)
	if not sim.plates.is_empty():
		darkroom._skip_develop()
		_finish_dialogue(dialogue)
		darkroom._dial.value = value
		darkroom._record_reading()
		darkroom._lock_result()
		_finish_dialogue(dialogue)
	darkroom._choose_wire(Judgment.TELEGRAMS.filter(func(t): return t.id == wire)[0])
	darkroom._choose_reason(reason)
	await _send_telegram(darkroom)
	var reply := _finish_dialogue(dialogue, {"london_annotation": note})
	await process_frame
	await process_frame
	var text := _labels(darkroom._page)
	_check(darkroom._stage == darkroom.Stage.EPILOGUE and darkroom._page.get_node("LondonActions").visible, "London completed (%s, bet %d)" % [wire, bet])
	await _check_darkroom_layout(darkroom, "%s London (%s)" % [L.current(), wire])
	darkroom.queue_free()
	return {"ledger": text, "reply": reply}


func _test_station_clarity() -> void:
	var original_locale := L.current()
	var settings := preload("res://scripts/settings.gd")
	var speed := Sim.TIME_SCALE * (0.5 if settings.slower_totality else 1.0)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	var exchange := InputEventKey.new()
	exchange.keycode = KEY_R
	exchange.pressed = true
	var dialogue := preload("res://scenes/v2/dialogue_bar.tscn").instantiate()
	root.add_child(dialogue)
	for locale in ["zh_TW", "en"]:
		L.apply(locale)
		var debriefs: Array[String] = []
		for route in ["no swap", "swap only", "swap and shoot"]:
			var sim := Sim.new(74526)
			var camp := preload("res://scenes/v2/act2_principe.tscn").instantiate()
			root.add_child(camp)
			var sink := StationSink.new()
			camp.add_child(sink)
			camp._sim = sim
			camp._audio = sink
			camp._dialogue = dialogue
			camp._from_cambridge = true
			camp._on_hotspot("coelostat")
			var station: Control = camp._station
			station.set_process(false)
			station._begin_totality()
			var advance := func(seconds: float):
				while seconds - station._t_game > 0.5:
					station._process(0.5 / speed)
				station._process((seconds - station._t_game) / speed)
			advance.call(1.0 / 6.0)
			station._input(space)
			advance.call(26.0 / 6.0)
			station._input(space)
			if route == "no swap":
				var gap_ids := ["first_gap", "second_gap", "third_gap", "fourth_gap"]
				for i in sim.gaps.size():
					var gap: Dictionary = sim.gaps[i]
					advance.call(float(gap.t) - 7.9)
					_check(station._callout_line.text == L.t("v2.station.callout." + gap_ids[i]),
						locale + " spent holder still gets the distinct sky forecast")
					_check(station._shutter_status.text == L.t("v2.station.plates.exchange"),
						locale + " change-plate status stays up across forecasts")
				station._callout_tween.custom_step(3.0)
				station._input(space)
				station._callout_tween.custom_step(0.18)
				_check(not sim.is_exposing() and station._callout.modulate.a > 0.0
					and station._callout_line.text == L.t("v2.station.callout.shutter_spent"),
					locale + " Space with a spent holder shows feedback and leaves the shutter closed")
				advance.call(292.01)
				_check(station._callout_line.text == L.t("v2.station.callout.ten_seconds_closed"),
					locale + " final countdown leaves out the close instruction when shut")
			else:
				advance.call(220.0)
				station._input(exchange)
				advance.call(225.333333)
				if route == "swap and shoot":
					station._input(space)
					advance.call(237.333333)
					station._input(space)
			advance.call(Sim.TOTALITY_S)
			await station.totality_finished
			dialogue._finish_reveal()
			dialogue._advance_or_reveal()
			debriefs.append(dialogue._body_lbl.text)
			_check(sim.plates.size() == (2 if route == "swap and shoot" else 1) and sim.plates[0].stars == 0
				and (route != "swap and shoot" or sim.plates[1].stars == 9),
				"%s seed 74526 keeps the expected plate count and stars (%s)" % [locale, route])
			_finish_dialogue(dialogue, {"kit_page": 0})
			camp.queue_free()
		_check(debriefs[0] == L.t("v2.story.principe.debrief.holder_unchanged")
			and debriefs[1] == L.t("v2.story.principe.debrief.only_one_plate"),
			locale + " one-plate debrief distinguishes whether the holder changed")
		_check(debriefs[2] == L.t("v2.story.principe.debrief.clouded_plates") % 2,
			locale + " Cottingham reports two plates after a gap-3 exposure")
	dialogue.queue_free()
	L.apply(original_locale)


func _check_totality_callouts(station: Control) -> void:
	var callouts: Array[String] = []
	var presentations := {}
	var capture := func():
		# A fresh tween is a new presentation even if the label text is identical.
		var tween_id: int = station._callout_tween.get_instance_id()
		if not presentations.has(tween_id):
			presentations[tween_id] = true
			callouts.append(station._callout_line.text)
	var delta := 0.2
	for tick in ceili(Sim.TOTALITY_S / (delta * Sim.TIME_SCALE)) + 1:
		match tick:
			1, 3, 18, 20, 40, 42:
				station._lever.pressed.emit()
			4, 21, 43:
				station._exchange.pressed.emit()
		capture.call()
		station._advance_totality(delta)
		capture.call()
		if station._phase == station.Phase.FLASH:
			break
	_check(station._phase == station.Phase.FLASH, "Callout fixture plays the full cloudy totality")
	var adjacent: Array[String] = []
	var over_limit: Array[String] = []
	for i in callouts.size():
		var line := callouts[i]
		if i > 0 and line == callouts[i - 1] and line not in adjacent:
			adjacent.append(line)
		if callouts.count(line) > 2 and line not in over_limit:
			over_limit.append(line)
	_check(adjacent.is_empty(), "Totality callouts never repeat back to back: %s" % ", ".join(adjacent))
	_check(over_limit.is_empty(), "No totality callout plays more than twice: %s" % ", ".join(over_limit))


func _test_drive_drift() -> void:
	var audio := StationSink.new()
	root.add_child(audio)
	var speed := Sim.TIME_SCALE * (0.5 if GameSettings.slower_totality else 1.0)
	var shutter := InputEventKey.new()
	shutter.keycode = KEY_SPACE
	shutter.pressed = true
	var plates: Array[Dictionary] = []
	var glass: Array[PackedByteArray] = []
	var notes: Array[String] = []
	for route in ["centred", "recovered", "after close", "recovered later", "short and cloudy"]:
		var sim := Sim.new(77)
		var station := preload("res://scenes/v2/desk_eclipse_station.tscn").instantiate()
		root.add_child(station)
		station.start_station(sim, audio, true)
		station._begin_totality()
		station.set_process(false)
		var recentre := func():
			station._trim(-signf(sim.drive_error), absf(sim.drive_error) / 0.62)
		recentre.call()
		if route == "short and cloudy":
			station._advance_totality(1.0 / speed)
			station._input(shutter)
			station._advance_totality(4.2 / speed)
			station._input(shutter)
			station._advance_totality(82.0 / speed)
		else:
			# Recover from the two scheduled slips before opening on the late gap.
			station._advance_totality((float(sim.gaps[2].t) + 1.0) / speed)
			recentre.call()
			station._input(shutter)
			station._advance_totality(1.1 / speed)
			if route in ["recovered", "recovered later"]:
				station._gear_slip(-0.38)
			station._advance_totality(8.2 / speed)
			if route == "recovered":
				recentre.call()
			station._advance_totality(2.7 / speed)
			station._input(shutter)
			if route == "after close":
				station._gear_slip(0.32)
		var plate: Dictionary = sim.plates[0]
		var pixels := Plate.render_image(sim, plate).get_data()
		if route == "recovered later":
			var original := plate.duplicate()
			recentre.call()
			_check(plate == original and Plate.render_image(sim, plate).get_data() == pixels,
				"Later recentering preserves the earlier plate and its glass")
		var darkroom := preload("res://scenes/v2/act3_darkroom.tscn").instantiate()
		root.add_child(darkroom)
		darkroom.start_act(sim, audio, audio)
		audio.finished.emit({})
		darkroom._agitate.button_down.emit()
		darkroom._process(2.3)
		plates.append(plate)
		glass.append(pixels)
		notes.append(darkroom._develop_label.text)
		if route == "short and cloudy":
			darkroom._next_plate.pressed.emit()
			audio.finished.emit({})
			_check(is_equal_approx(plate.duration, 4.2) and plate.stars == 0
				and darkroom._stage == darkroom.Stage.TELEGRAPH and not plate.read
				and notes.back().contains(L.t("v2.darkroom.plates.note").get_slice("\n", 0) % 0),
				"The 4.2-second cloudy plate shows no stars and proceeds without a reading")
			audio.finished.emit({})
		darkroom.free()
		station.free()
	audio.free()

	var centred := plates[0]
	var recovered := plates[1]
	_check(centred.usable and centred.quality == "good" and notes[0].contains(L.t("v2.darkroom.plates.no_streaks")),
		"The late clear exposure is usable and clean after the earlier slips")
	_check(recovered.fog == centred.fog and recovered.stars == centred.stars,
		"The matched exposures collect the same light and fog")
	_check(is_equal_approx(recovered.trail - centred.trail, 8.2 * 0.038 * 0.38)
		and glass[1] != glass[0] and notes[1].contains(L.t("v2.darkroom.plates.streaked"))
		and recovered.sigma > centred.sigma,
		"A slip followed by an open-shutter recovery leaves a visible streak and widens the measurement")
	_check(plates[2] == centred and glass[2] == glass[0] and notes[2] == notes[0],
		"A slip after closing leaves the plate, glass, note and measurement identical")


func _test_station_locales(audio: Node) -> void:
	var original_locale := L.current()
	var original_scale := GameSettings.text_scale
	for scale in [1.0, 1.2]:
		GameSettings.text_scale = scale
		await _test_station_locales_at_scale(audio)
	L.apply(original_locale)
	GameSettings.text_scale = original_scale


func _test_station_locales_at_scale(audio: Node) -> void:
	var settings := preload("res://scripts/settings.gd")
	var speed := Sim.TIME_SCALE * (0.5 if settings.slower_totality else 1.0)
	for locale: String in L.LOCALES:
		L.apply(locale)
		var catalog := load("res://locale/%s.po" % locale) as Translation
		var message := func(id: String) -> String: return catalog.get_message("v2.station." + id)
		var station := preload("res://scenes/v2/desk_eclipse_station.tscn").instantiate()
		root.add_child(station)
		var sim := Sim.new(77)
		station.start_station(sim, audio)
		station.set_process(false)
		var press := func(key: Key):
			var event := InputEventKey.new()
			event.keycode = key
			event.pressed = true
			station._input(event)
		var advance := func(seconds: float):
			station._process((seconds - station._t_game) / speed)
		var callout := func(id: String, speaker: String):
			var expected: String = message.call("callout." + id)
			var speaker_caption := String(catalog.get_message(speaker)) if not speaker.is_empty() else ""
			_check(not expected.is_empty() and station._callout_line.text == expected
				and station._callout_speaker.text == speaker_caption, "%s station callout %s" % [locale, id])
			if locale == "zh_TW":
				for word in ["接觸", "走速", "拉板", "遮光板", "定天鏡", "匣", "綠區", "白點"]:
					_check(not station._callout_line.text.contains(word), "Eclipse callout %s avoids '%s'" % [id, word])

		callout.call("warmup_rule", StoryScript.C)
		var drive: VBoxContainer = station._gauge.get_parent()
		var shutter: VBoxContainer = station._stopwatch.get_parent()
		var holders: VBoxContainer = station._rack.get_parent()
		var skip: Button = station._warmup_actions.get_child(1)
		if locale == "en":
			_check(skip.text == "Skip calibration · Stars may blur", "The skip choice names the cost before selection")
		for caption in [
			[station._clock, "clock.warmup"], [station._drive_note, "drive.keys"],
			[drive.get_child(0), "drive.title"], [shutter.get_child(0), "shutter.title"],
			[holders.get_child(0), "plates.title"], [skip, "warmup.skip"],
			[station._slower, "drive.slower"], [station._faster, "drive.faster"],
			[station._exposure_note, "shutter.closed"], [station._exchange, "plates.exchange"],
			[station._shutter_status, "status.standby"], [station._ready_button, "warmup.ready"],
		]:
			_check(caption[0].text == message.call(caption[1]), "%s station caption %s" % [locale, caption[1]])
		var space: String = message.call("key.space")
		_check(station._holder_label.text == (message.call("plates.count") % [1, 8])
			and station._lever.text == (message.call("shutter.open") % space), "%s first plate and Space hint" % locale)
		station._trim(-1.0, 0.48 / 0.62)
		station._process(1.5)
		callout.call("warmup_rule", StoryScript.C)
		_check(station._ready_button.visible and station._callout.modulate.a > 0.0,
			"%s rule is visible before finishing calibration" % locale)
		await _check_station_layout(station, "warmup")
		press.call(KEY_ENTER)
		callout.call("totality_start", StoryScript.E)
		station._contact_tween.custom_step(2.25)
		_check(station._clock.text == (message.call("clock.remaining") % [5, 2]), "%s shows 05:02" % locale)
		press.call(KEY_SPACE)
		callout.call("shutter_open", StoryScript.C)
		advance.call(5.25)
		callout.call("cold", "")
		advance.call(8.25)
		_check(station._lever.text == (message.call("shutter.close") % space)
			and station._shutter_status.text == message.call("status.close_on_cloud")
			and station._exposure_note.text == (message.call("exposure.readout") % [8.25, message.call("exposure.risk")]),
			"%s open shutter shows elapsed time only below and a cloud cue above" % locale)
		await _check_station_layout(station, "exposing")
		press.call(KEY_SPACE)
		press.call(KEY_SPACE)
		callout.call("shutter_spent", StoryScript.E)
		_check(station._shutter_status.text == message.call("plates.exchange")
			and station._exposure_note.text == (message.call("plates.exposed") % 8.25),
			"%s spent plate puts the exchange action in the status slot" % locale)
		await _check_station_layout(station, "spent plate")
		press.call(KEY_R)
		callout.call("exchange", StoryScript.E)
		var changing: String = message.call("status.changing")
		_check(station._shutter_status.text == changing and station._exposure_note.text == changing
			and station._exchange.text == (message.call("plates.exchange_timer") % 4.0),
			"%s plate exchange shows four seconds" % locale)
		await _check_station_layout(station, "exchange")
		advance.call(12.5)
		callout.call("birds", StoryScript.C)
		_check(station._holder_label.text == (message.call("plates.count") % [2, 8])
			and station._exchange.text == message.call("plates.exchange"), "%s second plate and R hint" % locale)

		var beats := [[82.0, "gear_slip", StoryScript.C], [192.0, "drift", StoryScript.C],
			[272.0, "thirty_seconds", StoryScript.E]]
		var gap_ids := ["first_gap", "second_gap", "third_gap", "fourth_gap"]
		for i in sim.gaps.size():
			beats.append([sim.gaps[i].t - 8.0, gap_ids[i], StoryScript.E])
		beats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for beat in beats:
			advance.call(beat[0] + 0.01)
			callout.call(beat[1], beat[2])
			if beat[1] == "gear_slip":
				advance.call(88.25)
				_check(station._drive_note.text == message.call("drive.recenter"),
					"%s recenter guidance outlasts the gear-slip warning" % locale)
				station._trim(-1.0, sim.drive_error / 0.62)
				station._process(0.0)
				_check(station._drive_note.text == message.call("drive.keys"),
					"%s centring the drive clears the recenter guidance" % locale)
		advance.call(291.9)
		press.call(KEY_SPACE)
		advance.call(292.01)
		callout.call("ten_seconds", StoryScript.C)
		press.call(KEY_SPACE)
		_check(station._callout_line.text != message.call("callout.ten_seconds"),
			"%s close-shutter call clears when the shutter closes" % locale)
		advance.call(302.01)
		_check(station._phase == station.Phase.FLASH and station._clock.text == (message.call("clock.remaining") % [0, 0]),
			"%s expiry shows 00:00" % locale)
		station.free()

		var skipped := preload("res://scenes/v2/desk_eclipse_station.tscn").instantiate()
		root.add_child(skipped)
		skipped.start_station(Sim.new(77), audio)
		skipped.set_process(false)
		skipped._process(4.0)
		_check(skipped._callout_line.text == message.call("callout.warmup_rule")
			and skipped._callout.modulate.a > 0.0, "%s rule is visible before skipping calibration" % locale)
		skipped._warmup_actions.get_child(1).pressed.emit()
		_check(skipped._phase == skipped.Phase.HUSH, "%s skip still enters the hush" % locale)
		skipped.free()


func _check_station_layout(station: Control, state: String) -> void:
	for dimensions in [Vector2(1280, 720), Vector2(1920, 1080)]:
		station.size = dimensions
		await process_frame
		await process_frame
		var locale := L.current()
		var context := "%s %s at %.1fx, %s" % [locale, state, GameSettings.text_scale, dimensions]
		var hud: Control = station.get_node("SkyViewport/ObservationHUD")
		var clipped: Array[String] = []
		for caption in station.find_children("*", "Label", true, false) + station.find_children("*", "Button", true, false):
			if not caption.is_visible_in_tree() or caption.text.is_empty():
				continue
			if not Rect2(station.global_position, dimensions).encloses(caption.get_global_rect()) \
					or not caption.get_parent().get_global_rect().encloses(caption.get_global_rect()) \
					or (caption is Label and caption.get_visible_line_count() < caption.get_line_count()):
				clipped.append(caption.text)
		_check(clipped.is_empty() and not hud.get_global_rect().intersects(station._callout.get_global_rect()),
			"%s has no clipped or overlapping captions: %s" % [context, clipped])
		if state == "spent plate" and locale in ["ja", "zh_TW", "ko"]:
			var label: Label = station._callout_line
			var end := label.text.strip_edges(false).length() - 1
			var last_y := label.get_character_bounds(end).position.y
			var start := end
			while start > 0 and label.get_character_bounds(start - 1).position.y == last_y:
				start -= 1
			var last_line := label.text.substr(start, end - start + 1).strip_edges()
			_check(label.get_line_count() == 1 or last_line.length() >= 3,
				"%s shutter_spent has no orphan last line: '%s'" % [context, last_line])
		if state == "exchange" and locale == "en":
			_check(station._exposure_note.get_line_count() == 1,
				"%s exchange readout stays on one line" % context)


func _test_darkroom_locales(audio: Node, dialogue: Control) -> void:
	var original_locale := L.current()
	# Shortcut, inclusion, failed tray, cable reason, and the wider cable range.
	var copy := {
		"en": ["Finish developing now", "Include in result", "There aren't five stars to measure.",
			"We couldn't find five star images to measure.", "twice the bench's margin"],
		"ja": ["現像をすぐ終える", "結果に含める", "測るのに要る星が五つそろわない。",
			"測るのに要る星像が五つそろいませんでした。", "測定の倍の幅"],
		"zh_TW": ["直接完成顯影", "納入結果", "五顆星都湊不齊。這裡量不出數字。",
			"找不齊五顆星，沒有足夠的星點可量。", "兩倍的量測餘地"],
		"ko": ["현상 바로 마치기", "결과에 포함", "잴 수 있는 별이 다섯 개가 안 되는군.",
			"측정에 필요한 별 다섯 개를 찾지 못했습니다.", "측정할 때의 두 배"],
	}
	var plate_copy := {
		"en": ["Stars to measure: 1\nVeiled glass · Streaked stars", "Clear glass · No streaks",
			"No second exposure to check it against.", "The brightest star jumps outward. I'll line it up with the loupe."],
		"ja": ["測れる星：1個\nかすみあり・星に筋あり", "かすみなし・筋なし",
			"照らし合わせる乾板はもう一枚もない。", "いちばん明るい星が外にずれた。拡大鏡で印を合わせよう。"],
		"zh_TW": ["可量的星點：1 顆\n底片有霧・星點拖長", "底片清晰・星點無拖痕",
			"沒有第二張可以核對。", "最亮的那顆星往外跳了。用放大鏡把刻線對上它。"],
		"ko": ["잴 수 있는 별: 1개\n뿌연 유리 · 길게 늘어진 별", "맑은 유리 · 늘어진 별 없음",
			"대조할 두 번째 건판이 없네.", "가장 밝은 별이 바깥으로 움직였어요. 확대경으로 눈금을 맞춰 볼게요."],
	}
	var blank_blink := {
		"en": "No stars on this plate. Choose a plate that caught enough stars.",
		"ja": "この乾板には星が写っていない。星が十分に写った乾板を選ぼう。",
		"zh_TW": "這張沒有星點。換一張拍到夠多星點的底片。",
		"ko": "이 건판엔 별이 안 찍혔네. 별이 충분히 찍힌 건판을 골라 보게.",
	}
	for locale: String in L.LOCALES:
		L.apply(locale)
		var catalog := load("res://locale/%s.po" % locale) as Translation
		var expected: Array = copy[locale]
		var plate_text: Array = plate_copy[locale]
		var ui := func(id: String) -> String: return catalog.get_message("v2.darkroom." + id)
		var story := func(id: String) -> String: return catalog.get_message("v2.story.darkroom." + id)
		var darkroom := preload("res://scenes/v2/act3_darkroom.tscn").instantiate()
		root.add_child(darkroom)
		var sim := Sim.new(77)
		sim.drive_wound = true
		sim.drive_error = 0.0
		sim.open_shutter(0.0)
		sim.accumulate(12.5, 0.0)
		var clear := sim.close_shutter()
		sim.drive_error = 1.0
		sim.open_shutter(20.0)
		sim.accumulate(9.0, 0.78)
		var clouded := sim.close_shutter()
		sim.drive_error = 0.0
		sim.drive_rate_checked = true
		darkroom.start_act(sim, dialogue, audio, 2)
		var intro := _finish_dialogue(dialogue)
		_check(intro.contains(story.call("intro.multiple_plates") % 2)
			and intro.contains(story.call("intro.developer")), "%s development instructions" % locale)
		var shortcut: Button = darkroom._page.find_children("*", "Button", true, false).back()
		_check(darkroom._develop_label.text == (ui.call("develop.progress") % [1, 2])
			and darkroom._agitate.text == ui.call("develop.agitate")
			and darkroom._next_plate.text == ui.call("develop.next")
			and shortcut.visible and shortcut.text == expected[0], "%s first tray captions" % locale)
		await _check_darkroom_layout(darkroom, "%s tray" % locale)
		darkroom._agitate.button_down.emit()
		darkroom._process(2.3)
		_check(darkroom._develop_label.text.contains(plate_text[1])
			and not darkroom._next_plate.disabled and shortcut.visible, "%s developed plate with another to go" % locale)
		darkroom._next_plate.pressed.emit()
		_check(darkroom._develop_label.text == (ui.call("develop.progress") % [2, 2])
			and darkroom._next_plate.text == ui.call("develop.finish")
			and shortcut.visible, "%s unfinished last tray" % locale)
		shortcut.grab_focus()
		darkroom._agitate.button_down.emit()
		darkroom._process(2.3)
		_check(not shortcut.visible and not darkroom._next_plate.disabled and darkroom._next_plate.has_focus(),
			"%s hides the shortcut after the last plate and passes focus to Finish" % locale)
		darkroom._next_plate.pressed.emit()
		var ledger := _finish_dialogue(dialogue)
		var full := String(catalog.get_message("v2.ledger.full"))
		_check(ledger.contains(plate_text[2]) and ledger.contains(story.call("ledger.player") % full)
			and ledger.contains(story.call("develop.oxford_ned"))
			and not ledger.contains("″"), "%s Oxford instructions avoid repeating the unit" % locale)
		_check(darkroom._stage == darkroom.Stage.MEASURE
			and darkroom._select_buttons[0].text == (ui.call("plates.exposure") % [clear.number, clear.duration])
			and darkroom._statuses[0].text == ui.call("plates.unmeasured")
			and darkroom._inclusions[1].disabled and darkroom._inclusions[1].text == ui.call("plates.include"),
			"%s plate list distinguishes the clouded plate" % locale)
		darkroom._select_buttons[1].pressed.emit()
		var notes: Label = darkroom._plate_notes
		var notes_button: Button = notes.get_parent().get_child(notes.get_index() - 1)
		notes_button.button_pressed = true
		_check(notes_button.text == ui.call("plates.notes") and notes.visible
			and notes.text == plate_text[0],
			"%s exposure notes report the veiled, streaked plate after the drive was checked" % locale)
		await _check_darkroom_layout(darkroom, "%s open exposure notes" % locale)
		darkroom._select_buttons[0].pressed.emit()
		_check(notes.text != plate_text[0] and notes.text.contains(plate_text[1]),
			"%s selecting the clear plate changes the exposure notes" % locale)

		var blank_first := Sim.new(77)
		blank_first.drive_wound = true
		blank_first.drive_error = 0.0
		blank_first.open_shutter(0.0)
		blank_first.accumulate(0.2, 1.0)
		blank_first.close_shutter()
		blank_first.open_shutter(20.0)
		blank_first.accumulate(12.5, 0.0)
		blank_first.close_shutter()
		darkroom.start_act(blank_first, dialogue, audio, 2)
		_finish_dialogue(dialogue)
		shortcut = darkroom._page.find_children("*", "Button", true, false).back()
		shortcut.pressed.emit()
		_finish_dialogue(dialogue)
		_check(darkroom._stage == darkroom.Stage.MEASURE and darkroom._select_buttons[0].button_pressed,
			"%s opens the bench on the blank first exposure" % locale)
		darkroom._blink.button_pressed = true
		darkroom._blink.button_pressed = false
		_check(_finish_dialogue(dialogue) == blank_blink[locale] + "\n",
			"%s first blink on blank glass directs the player to another plate" % locale)
		darkroom._select_buttons[1].pressed.emit()
		darkroom._blink.button_pressed = true
		darkroom._blink.button_pressed = false
		_check(_finish_dialogue(dialogue).begins_with(plate_text[3]),
			"%s blinking the star-bearing plate still gives the loupe instruction" % locale)

		sim.plates = [clear]
		darkroom.start_act(sim, dialogue, audio, 2)
		_finish_dialogue(dialogue)
		shortcut = darkroom._page.find_children("*", "Button", true, false).back()
		_check(shortcut.visible and not shortcut.disabled, "%s shortcut is available for one usable plate" % locale)
		shortcut.pressed.emit()
		_check(not shortcut.visible, "%s shortcut disappears when it finishes the only usable plate" % locale)
		_finish_dialogue(dialogue)
		_check(darkroom._stage == darkroom.Stage.MEASURE, "%s shortcut reaches the measurement desk" % locale)
		_check(darkroom._select_buttons[0].button_pressed and darkroom._plate_notes.text.contains(plate_text[1]),
			"%s reopening with one exposure selects and describes the available plate" % locale)
		_check(darkroom._inclusions[0].text == expected[1], "%s use this plate's reading" % locale)
		darkroom._blink.button_pressed = true
		_check(darkroom._blink.text == ui.call("viewer.oxford") and darkroom._zoom.text == ui.call("viewer.zoom"),
			"%s Oxford reference and loupe captions" % locale)
		await _check_darkroom_layout(darkroom, "%s measuring bench" % locale)
		darkroom._blink.button_pressed = false
		var blink := _finish_dialogue(dialogue)
		_check(darkroom._blink.text == ui.call("viewer.blink") and blink.begins_with(plate_text[3])
			and blink.contains(story.call("blink.ruler")), "%s return to the eclipse plate and Ned's line" % locale)
		darkroom._dial.value = 1.74
		_check(darkroom._dial_label.text == (ui.call("viewer.dial") % 1.74), "%s live micrometer value" % locale)
		darkroom._record_reading()
		var total := sim.combined()
		var value := "%.2f″ ± %.2f″" % [total.value, total.sigma]
		var combined: String = ui.call("chart.combined")
		var summary: String = ui.call("chart.summary")
		_check(darkroom._statuses[0].text == ui.call("plates.measured")
			and darkroom._summary.text == (summary % [combined, value]), "%s measured caption and combined value" % locale)
		await _check_darkroom_layout(darkroom, "%s combined result" % locale)
		var captions: Dictionary = darkroom._chart_captions([clear])
		var references := [String(catalog.get_message("v2.ledger.no_bend")),
			String(ui.call("chart.newton")), String(ui.call("chart.einstein"))]
		_check(captions.references == references and captions.ticks == ["0.0″", "0.87″", "1.75″", "2.6″"]
			and captions.rows == ["#1"] and captions.combined == combined, "%s canvas text and numeric ticks" % locale)
		for i in captions.references.size():
			var caption: String = captions.references[i]
			var width: int = darkroom.PREDICTION_LABEL_WIDTHS[i]
			_check(V2Palette.sans_font().get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x <= width,
				"%s chart reference fits its %d px slot: %s" % [locale, width, caption])
		for symbol in "″±σ→←✓×":
			_check(V2Palette.sans_font().has_char(symbol.unicode_at(0)) and V2Palette.serif_font().has_char(symbol.unicode_at(0)),
				"%s darkroom fonts cover %s" % [locale, symbol])
		darkroom._inclusions[0].button_pressed = false
		var excluded := _finish_dialogue(dialogue)
		_check(excluded.contains(story.call("exclude.cambridge"))
			and darkroom._summary.text == ui.call("chart.no_selected"), "%s exclusion and empty chart" % locale)
		darkroom._inclusions[0].button_pressed = true
		darkroom._lock_result()
		_check(_finish_dialogue(dialogue) == String(catalog.get_message("v2.story.telegram.readers.cambridge")) + "\n",
			"%s tells the Cambridge player who reads the cable" % locale)
		var bounds := Judgment.interval_bounds(sim)
		var recap: String = (ui.call("result.principe") % value) + "     " + (ui.call("result.bounds") % [bounds.lo, bounds.hi])
		_check(_labels(darkroom._page).contains(recap) and recap.contains(expected[4]),
			"%s measurement recap and interval explain the wider range" % locale)

		sim.plates = [clouded]
		darkroom.start_act(sim, dialogue, audio, 2)
		_finish_dialogue(dialogue)
		shortcut = darkroom._page.find_children("*", "Button", true, false).back()
		darkroom._agitate.button_down.emit()
		darkroom._process(2.3)
		_check(darkroom._develop_label.text == String(plate_text[0]).replace("\n", " · "),
			"%s no-measure route reports the developed glass in the tray" % locale)
		await _check_darkroom_layout(darkroom, "%s developed no-measure tray" % locale)
		_check(not shortcut.visible, "%s shortcut disappears after developing the only unusable plate" % locale)
		darkroom._next_plate.pressed.emit()
		var empty := _finish_dialogue(dialogue)
		var empty_recap: String = ui.call("result.principe") % ui.call("result.no_usable")
		_check(empty.contains(expected[2]) and empty.contains(story.call("develop.no_figure"))
			and darkroom._stage == darkroom.Stage.TELEGRAPH and _labels(darkroom._page).contains(empty_recap),
			"%s clouded plate reaches the localized no-usable-plates result" % locale)
		var reason_buttons: Array[Node] = darkroom._page.find_children("*", "Button", true, false)
		_check(reason_buttons[7].text == expected[3], "%s no-reading cable gives the observed star shortfall" % locale)

		darkroom.start_act(sim, dialogue, audio, 2)
		_finish_dialogue(dialogue)
		shortcut = darkroom._page.find_children("*", "Button", true, false).back()
		shortcut.pressed.emit()
		_check(darkroom._develop_label.text == String(plate_text[0]).replace("\n", " · "),
			"%s development shortcut reports the glass before the no-measure handoff" % locale)
		_finish_dialogue(dialogue)
		await _check_telegram_replies(darkroom, dialogue, audio, catalog, clear, clouded)
		if locale in ["en", "ja"]:
			await _check_full_darkroom_chart(darkroom, dialogue, audio, locale)
		darkroom.free()
	L.apply(original_locale)


func _check_full_darkroom_chart(darkroom: Control, dialogue: Control, audio: Node, locale: String) -> void:
	var sim := FullChart.make_sim()
	var original_scale := GameSettings.text_scale
	GameSettings.text_scale = 1.2
	darkroom.size = Vector2(1280, 720)
	darkroom.start_act(sim, dialogue, audio, 1)
	_finish_dialogue(dialogue)
	darkroom._skip_develop()
	_finish_dialogue(dialogue)
	darkroom._blink.button_pressed = true
	darkroom._blink.button_pressed = false
	_finish_dialogue(dialogue)
	GameSettings.refresh_fonts(self)
	await process_frame
	await process_frame
	var state := "%s full chart at 1280x720, 1.2x" % locale
	var first: Dictionary = sim.measurement(sim.plates[0])
	var x: float = darkroom._chart_x(first.value + first.sigma)
	_check(sim.plates.size() == FullChart.Station.MAX_HOLDERS and sim.plates.all(func(p): return p.read)
		and sim.combined().n == FullChart.Station.MAX_HOLDERS / 2.0
		and first.value - first.sigma < darkroom.AXIS_END and first.value > darkroom.AXIS_END
		and is_equal_approx(x, darkroom._chart_x(darkroom.AXIS_END)),
		state + " has the full set, mixed inclusion, and a whisker pinned at the right edge")
	_check(darkroom.get_global_rect().encloses(darkroom._chart.get_global_rect()), state + " fits the bench")
	_check_darkroom_drawing(darkroom, state)
	GameSettings.text_scale = original_scale
	GameSettings.refresh_fonts(self)


func _check_telegram_replies(darkroom: Control, dialogue: Control, audio: Node, catalog: Translation, clear: Dictionary, clouded: Dictionary) -> void:
	var message := func(id: String) -> String: return catalog.get_message("v2.story.telegram." + id)
	var caption := func(id: String) -> String: return catalog.get_message("v2.telegram.reason." + id)
	var readable := clear.duplicate()
	readable.sigma = sqrt(0.265 * 0.265 - Sim.SET_SIGMA * Sim.SET_SIGMA)
	readable.trail = 0.05
	readable.quality = "good"
	readable.read = false
	readable.included = false
	var second := readable.duplicate()
	second.number = 2
	var streaked := readable.duplicate()
	streaked.trail = 0.50
	streaked.quality = "poor"
	# Plates, micrometer settings, enabled evidence rows, uncertainty, chosen wire and basis, reply.
	for test: Array in [
		["no plate", [], [], [1, 2], "no_plate", 0, 2, ["confirmed.overclaim", "basis.corona"]],
		["clouded", [clouded], [], [1, 2, 3], "no_usable", 3, 3, ["none.fit", "none.blank_record"]],
		["unread", [readable], [], [1, 2], "unread", 3, 1, ["none.underclaim", "basis.uncertain"]],
		["excluded", [readable], [1.72], [1, 2], "excluded", 3, 1, ["none.underclaim", "basis.uncertain"]],
		["one plate", [readable], [1.72], [0, 1, 2], "uncertain", 1, 0, ["hopeful.cambridge", "hopeful.one_plate", "basis.measured"]],
		["two plates", [readable, second], [1.72, 1.72], [0, 1, 2], "uncertain", 1, 1, ["hopeful.cambridge", "basis.uncertain"]],
		["low and trailed", [streaked], [0.87], [0, 1, 2, 4], "uncertain", 2, 4, ["undecided.fit", "basis.trailed"]],
		["low only", [readable], [0.87], [0, 1, 2, 4], "uncertain", 2, 4, ["undecided.fit", "basis.trailed"]],
		["trailed only", [streaked], [1.90], [0, 1, 2, 4], "uncertain", 1, 4, ["hopeful.cambridge", "hopeful.one_plate", "hopeful.selection", "basis.trailed"]],
	]:
		var context := "%s %s" % [catalog.locale, test[0]]
		var sim := Sim.new(77)
		sim.plates.assign(test[1].map(func(p): return p.duplicate()))
		sim.drive_rate_checked = true
		if test[0] == "low and trailed":
			sim.rule_id = "strict"
		darkroom.start_act(sim, dialogue, audio, 2)
		_finish_dialogue(dialogue)
		if not sim.plates.is_empty():
			_press_button(darkroom._page, L.t("v2.darkroom.develop.skip"))
			_finish_dialogue(dialogue)
		if darkroom._stage == darkroom.Stage.MEASURE:
			for i in test[2].size():
				darkroom._select_buttons[i].pressed.emit()
				darkroom._dial.value = test[2][i]
				_press_button(darkroom._page, L.t("v2.darkroom.viewer.record"))
			if test[0] == "excluded":
				darkroom._inclusions[0].button_pressed = false
				_finish_dialogue(dialogue)
			_press_button(darkroom._page, L.t("v2.darkroom.chart.lock"))
			_finish_dialogue(dialogue)
		var buttons: Array[Node] = darkroom._page.find_children("*", "Button", true, false)
		_check(darkroom._stage == darkroom.Stage.TELEGRAPH and buttons.size() == 10, context + " reaches the complete form")
		for i in Judgment.TELEGRAMS.size():
			_check(not buttons[i].disabled and buttons[i].text == Judgment.telegram_choices()[i], context + " keeps wire %d available" % i)
		for i in 5:
			_check(buttons[4 + i].disabled == (i not in test[3]), context + " evidence row %d availability" % i)
		_check(buttons[5].text == caption.call(test[4]) and not buttons[5].text.is_empty(), context + " says what is missing")
		if sim.combined().n == 0:
			_check(buttons[4].text == caption.call("measured_unavailable"), context + " explains the absent range")
		else:
			var bounds := Judgment.interval_bounds(sim)
			_check(buttons[4].text.contains("%.2f″" % bounds.lo) and buttons[4].text.contains("%.2f″" % bounds.hi),
				context + " quotes both ends of the recorded range")
		if test[0] == "one plate":
			_check(buttons[4].text.contains("1.19″") and buttons[4].text.contains("2.25″"), context + " carries the Route 1 range")
		if 3 not in test[3]:
			var key := "nostars_no_plate" if sim.plates.is_empty() else "nostars_unavailable"
			_check(buttons[7].text == caption.call(key), context + " explains why it cannot claim too few stars")
		if 4 in test[3]:
			var key := "low" if test[0] == "low only" else "trailed"
			_check(buttons[8].text == caption.call(key), context + " names what the plates actually show")
		else:
			var key := "trailed_no_reading" if sim.combined().n == 0 else "trailed_unavailable"
			_check(buttons[8].text == caption.call(key), context + " explains why it cannot claim a low reading or streaks")
		await _check_darkroom_layout(darkroom, context + " telegram")
		buttons[test[5]].pressed.emit()
		_check(darkroom._send.disabled, context + " still needs a basis")
		var basis: Button = buttons[4 + test[6]]
		_check(not basis.disabled, context + " has a supported basis to send")
		if basis.disabled:
			continue
		basis.pressed.emit()
		_check(not darkroom._send.disabled, context + " can send its chosen pair")
		await _send_telegram(darkroom)
		var expected: Array = test[7].map(message)
		var reply := _finish_dialogue(dialogue, {"london_annotation": 0})
		_check(not expected.has("") and reply.begins_with("\n".join(expected) + "\n"),
			context + " gets the matching Eddington reply")

	# The grading table never awards fit 2 to "confirmed". Render that authored reply directly.
	darkroom._narrate(StoryScript.act3_telegram_response({"fit": 2}, "confirmed", -1))
	_check(_finish_dialogue(dialogue) == message.call("confirmed.fit") + "\n",
		"%s renders the confirmed best-fit reply" % catalog.locale)


func _check_darkroom_layout(darkroom: Control, state: String) -> void:
	var original_scale := GameSettings.text_scale
	for dimensions in [Vector2(1280, 720), Vector2(1920, 1080)]:
		darkroom.size = dimensions
		GameSettings.text_scale = 1.2 if dimensions.x == 1280 else 1.0
		GameSettings.refresh_fonts(self)
		await process_frame
		await process_frame
		var clipped: Array[String] = []
		for caption in darkroom._page.find_children("*", "Label", true, false) + darkroom._page.find_children("*", "Button", true, false):
			if not caption.is_visible_in_tree() or caption.text.is_empty():
				continue
			if not darkroom.get_global_rect().encloses(caption.get_global_rect()) \
					or not caption.get_parent().get_global_rect().encloses(caption.get_global_rect()) \
					or (caption is Label and caption.get_visible_line_count() < caption.get_line_count()):
				clipped.append(caption.text)
		_check(clipped.is_empty(), "%s at %s has no clipped captions: %s" % [state, dimensions, clipped])
		if dimensions.x == 1280 and state.ends_with("combined result"):
			_check_darkroom_drawing(darkroom, state)
	GameSettings.text_scale = original_scale
	GameSettings.refresh_fonts(self)


func _check_darkroom_drawing(darkroom: Control, state: String) -> void:
	var viewer: Control = darkroom._viewer
	var holder: Rect2 = darkroom._plate_square().grow(darkroom.Engraving.HOLDER_RIM)
	holder.position += viewer.global_position
	holder.size.y += darkroom.Engraving.HOLDER_SHADOW
	var tools: Control = darkroom._blink.get_parent()
	var desk: Control = viewer.get_parent().get_parent().get_parent()
	var divider: Control = desk.get_child(desk.get_child_count() - 2)
	_check(holder.position.y > divider.get_global_rect().end.y and holder.end.y < tools.global_position.y,
		state + " plate frame clears the header divider and Blink/Loupe row")

	var readings: Array = darkroom._sim.plates.filter(func(p): return p.read)
	var total: Dictionary = darkroom._sim.combined()
	var lanes: Dictionary = darkroom._chart_lanes(readings.size())
	var captions: Dictionary = darkroom._chart_captions(readings)
	var chart: Control = darkroom._chart
	var labels: Array[Rect2] = []
	var ink: Array[Rect2] = []
	for i in lanes.names.size():
		var x: float = darkroom._chart_x(darkroom.PREDICTIONS[i])
		var label := _chart_text_rect(captions.references[i], Vector2(x, lanes.names[i]), 14)
		label.position.x -= label.size.x * 0.5
		labels.append(label)
	for i in captions.ticks.size():
		var x: float = darkroom._chart_x((darkroom.PREDICTIONS + [darkroom.AXIS_END])[i])
		var tick := _chart_text_rect(captions.ticks[i], Vector2(x, lanes.axis + 18.0), 14)
		tick.position.x -= tick.size.x - 11.0 if i == captions.ticks.size() - 1 else tick.size.x * 0.5
		ink.append(tick)
	for i in readings.size():
		var y: float = lanes.rows[i]
		labels.append(_chart_text_rect(captions.rows[i], Vector2(3, y + 5.0), 15))
		var measurement: Dictionary = darkroom._sim.measurement(readings[i])
		var lo: float = darkroom._chart_x(measurement.value - measurement.sigma)
		var hi: float = darkroom._chart_x(measurement.value + measurement.sigma)
		ink.append(Rect2(lo - 4.0, y - 4.0, hi - lo + 8.0, 8.0))
	labels.append(_chart_text_rect(captions.combined, Vector2(3, lanes.combined_label), 15))
	var lo: float = darkroom._chart_x(total.value - 2.0 * total.sigma)
	var hi: float = darkroom._chart_x(total.value + 2.0 * total.sigma)
	ink.append(Rect2(lo - 5.0, lanes.combined_whisker - lanes.combined_rise - 5.0,
		hi - lo + 10.0, lanes.combined_rise + 10.0))
	var bounds := Rect2(Vector2.ZERO, chart.size)
	var clear := true
	for i in labels.size():
		var caption := labels[i]
		clear = clear and bounds.encloses(caption)
		for j in range(i):
			clear = clear and not caption.intersects(labels[j])
		for mark in ink:
			clear = clear and not caption.intersects(mark)
	for i in ink.size():
		clear = clear and bounds.encloses(ink[i])
		for j in range(i):
			clear = clear and not ink[i].intersects(ink[j])
	_check(clear, state + " chart captions, numbers, and whiskers stay separate")


func _chart_text_rect(caption: String, baseline: Vector2, font_size: int) -> Rect2:
	var font := V2Palette.sans_font()
	return Rect2(baseline - Vector2(0, font.get_ascent(font_size)),
		font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size))


func _test_zero_exposure_darkroom(dialogue: Control, audio: Node) -> void:
	var station_scene := preload("res://scenes/v2/desk_eclipse_station.tscn")
	var darkroom_scene := preload("res://scenes/v2/act3_darkroom.tscn")
	for has_gaps in [true, false]:
		var sim := Sim.new(77)
		if not has_gaps:
			# Every generated seed has gaps today. Rebuild the sky without its scheduled thinning.
			sim.gaps.clear()
			sim._make_clouds()
		_check(not sim.gaps.is_empty() == has_gaps, "Zero-exposure fixture has the intended sky")
		var station := station_scene.instantiate()
		root.add_child(station)
		station.start_station(sim, audio)
		station._begin_totality()
		var settings := preload("res://scripts/settings.gd")
		var speed := Sim.TIME_SCALE * (0.5 if settings.slower_totality else 1.0)
		for _tick in ceili(Sim.TOTALITY_S / (0.2 * speed)) + 1:
			station._advance_totality(0.2)
			if station._phase == station.Phase.FLASH:
				break
		var finished_sim: Sim = await station.totality_finished
		_check(sim.plates.is_empty(), "The shutter stays closed through totality")
		station.queue_free()

		var darkroom := darkroom_scene.instantiate()
		root.add_child(darkroom)
		darkroom.start_act(finished_sim, dialogue, audio)
		var expected := "紅燈亮著，顯影盤卻是空的。雲開過一會兒，快門一直闔著，底片還是空白。" if has_gaps else "紅燈亮著，顯影盤卻是空的。今天我們沒能從雲後面搶下一張底片。"
		_check(dialogue._body_lbl.text == expected,
			"Zero-exposure darkroom tells the truth about gaps (%s): %s" % [has_gaps, dialogue._body_lbl.text])
		_finish_dialogue(dialogue)
		darkroom.queue_free()


func _test_full_scene_boot_and_flow() -> void:
	# Verify all v2 scenes load cleanly.
	var scene_paths := [
		"res://scenes/v2/game_root.tscn",
		"res://scenes/v2/title_screen.tscn",
		"res://scenes/v2/dialogue_bar.tscn",
		"res://scenes/v2/historical_notes.tscn",
		"res://scenes/v2/act1_cambridge.tscn",
		"res://scenes/v2/desk_lightbox.tscn",
		"res://scenes/v2/interlude_voyage.tscn",
		"res://scenes/v2/act2_principe.tscn",
		"res://scenes/v2/desk_eclipse_station.tscn",
		"res://scenes/v2/act3_darkroom.tscn",
	]
	for p in scene_paths:
		var packed := load(p) as PackedScene
		_check(packed != null, "Scene loads: " + p)

	# Boot main scene (game_root).
	var root_scene := (load("res://scenes/v2/game_root.tscn") as PackedScene).instantiate()
	root.add_child(root_scene)
	await process_frame
	await process_frame
	_check(root_scene._on_title == true, "GameRoot starts on TitleScreen")
	await _test_station_locales(root_scene._audio)
	await _test_darkroom_locales(root_scene._audio, root_scene._dialogue)

	# Drive the Cambridge opening through the actual room and light-box.
	var cambridge := (load("res://scenes/v2/act1_cambridge.tscn") as PackedScene).instantiate()
	root.add_child(cambridge)
	var dialogue: Control = root_scene._dialogue
	await _test_zero_exposure_darkroom(dialogue, root_scene._audio)
	cambridge.start_act(dialogue, root_scene._audio)
	var hotspots: Dictionary = cambridge._stage._hotspots
	var empty_desk: Button = hotspots["empty_desk"]
	_check(not empty_desk.is_visible_in_tree(), "Room opens only after the intro")
	_finish_dialogue(dialogue, {"opening_tea": 1, "opening_room": 0})
	_check(empty_desk.is_visible_in_tree(), "Optional empty desk appears after the intro")
	empty_desk.pressed.emit()
	_check(dialogue.active and dialogue._current == StoryScript.act1_empty_desk()[0], "Empty desk opens its reflection")
	_finish_dialogue(dialogue)
	hotspots.kit.pressed.emit()
	_check(dialogue.active, "Kit is available before the desk")
	_finish_dialogue(dialogue)
	hotspots.lightbox.pressed.emit()
	var desk: Control = cambridge._desk
	_check(desk.visible and desk._status.text == ZH_CATALOG.get_message("v2.cambridge.lightbox.align_prompt"),
		"Light-box opens with the localized alignment controls")
	_check(not OverlayMath.alignment(false, 0.0, Vector2.ZERO), "Unflipped tracing is not aligned")
	_check(OverlayMath.alignment(true, OverlayMath.SOURCE_TILT_DEG, Vector2.ZERO), "Flipped + 3.2 deg tracing aligns all 17 stars")
	desk._flip()
	_check(desk._status.text == ZH_CATALOG.get_message("v2.cambridge.lightbox.flipped_prompt"),
		"Flipped tracing gives localized angle guidance")
	desk._leave_button.pressed.emit()
	_check(not desk.visible and hotspots.kit.is_visible_in_tree(), "Leaving the light-box restores the Kit hotspot")
	hotspots.kit.pressed.emit()
	_check(dialogue._body_lbl.text == L.t("v2.story.cambridge.kit_hint.mirrored_number"),
		"Kit gives the flip hint before the tracing is aligned")
	_finish_dialogue(dialogue)
	hotspots.lightbox.pressed.emit()
	_check(desk.visible and desk.flipped, "Reopening the light-box preserves the tracing")
	var reduced_motion := GameSettings.reduced_motion
	GameSettings.reduced_motion = false
	desk._rotate(3.0)
	_check(desk.aligned and desk._report_button.is_visible_in_tree()
		and desk._status.text == "十七顆星已重合", "Alignment confirms the match and unlocks the report to Kit")
	_check(desk._align_progress == 0.0 and desk._align_tween.is_running(), "Alignment starts a sequential shimmer")
	desk._align_tween.custom_step(0.55)
	_check(desk._align_progress > 0.0 and desk._align_progress < 1.0, "Alignment shimmer progresses through the plate")
	desk._align_tween.custom_step(0.55)
	_check(is_equal_approx(desk._align_progress, 1.0), "Alignment shimmer reaches all stars")
	desk._rotate(5.0)
	_check(not desk.aligned and desk._align_progress == 0.0 and desk._status.text.begins_with("已翻面"),
		"Losing alignment clears the shimmer and restores angle guidance")
	desk._reset()
	_check(desk._align_progress == 0.0 and desk._status.text == ZH_CATALOG.get_message("v2.cambridge.lightbox.align_prompt"),
		"Reset restores the initial alignment prompt")
	GameSettings.reduced_motion = true
	desk._flip()
	desk._rotate(3.0)
	_check(desk.aligned and desk._align_progress == 1.0, "Reduced motion shows the solved alignment immediately")
	GameSettings.reduced_motion = reduced_motion
	var bets: Array[int] = []
	cambridge.act_finished.connect(func(bet: int): bets.append(bet))
	desk._report_button.pressed.emit()
	_finish_dialogue(dialogue, {"light_question": 1})
	_press_button(desk._preview_row, L.t("v2.cambridge.deflection.continue"))
	_finish_dialogue(dialogue, {"bet_1917": 2})
	_check(bets == [2], "Climax choices preserve the recorded bet index")
	cambridge.queue_free()

	# STORY_V3_REVIEW #6 and #5: the island morning and Kit's page, in the real camp.
	for from_cambridge in [true, false]:
		var camp := (load("res://scenes/v2/act2_principe.tscn") as PackedScene).instantiate()
		root.add_child(camp)
		var camp_sim := Sim.new(74526)
		camp.start_act(camp_sim, dialogue, root_scene._audio, from_cambridge)
		var telescope: Button = camp._camp._hotspots["coelostat"]
		_check(not telescope.is_visible_in_tree(), "The camp waits for the arrival lines")
		var arrival := _finish_dialogue(dialogue)
		_check(telescope.is_visible_in_tree() and arrival.count("\n") <= 4,
			"Control within four lines of arriving (from Cambridge: %s)" % from_cambridge)
		_check(arrival.begins_with("兩年，兩片海，換五分鐘") and arrival.contains("我修了一輩子的鐘"),
			"The morning opens on the cost, and Cottingham speaks as a clockmaker")
		if from_cambridge:
			_check(not arrival.contains("戴森") and not arrival.contains("角秒"),
				"Players from Cambridge skip the observing brief")
		else:
			_check(arrival.contains("星光就多彎一倍") and arrival.contains("空間彎曲") and arrival.contains("角秒（″）")
				and arrival.count("角秒") == 1
				and arrival.contains("皇家天文學家戴森在倫敦等") and arrival.contains("一個字也不能多")
				and not arrival.contains("Kit") and not arrival.contains("Ashby") and not arrival.contains("劍橋"),
				"A direct start hears what the five minutes decide, the unit, and who waits for the cable")
		telescope.pressed.emit()
		var post: Control = camp._station
		await process_frame
		post._begin_hush()
		post._begin_totality()
		var pages: Array[int] = []
		camp.act_finished.connect(func(_sim, page: int): pages.append(page))
		if from_cambridge:
			_check_totality_callouts(post)
		else:
			post._t_game = 11.9
			post._advance_totality(0.1)
			_check(post._callout_line.text == "……鳥不叫了。", "Totality has a line that is not an order")
			post._t_game = 271.9
			post._advance_totality(0.1)
			_check(post._callout_line.text.contains("別看我，看雲"), "The last thirty seconds point at the sky")
			post._t_game = Sim.TOTALITY_S - 0.1
			post._advance_totality(0.1)
		await post.totality_finished
		_check(dialogue._body_lbl.text == "陽光回來了。你聽見海，然後才聽見自己的呼吸。", "Sunlight returns without fireworks")
		var asked: Array[String] = []
		dialogue.line_shown.connect(func(entry: Dictionary):
			if entry.has("choices"):
				asked.append_array(dialogue._choice_labels)
		)
		var debrief := _finish_dialogue(dialogue, {"kit_page": 1})
		_check(asked == ["「天黑得像有人把蓋子闔上。濕袖口貼著手腕，手背發涼。」", "「我沒抬頭。我看的是星點和雲縫。」", "「先空著。等照片洗出來再寫。」"],
			"After totality Eddington offers three true lines for the page")
		_check(debrief.contains("我沒看到日食") and debrief.contains("桌邊") and debrief.contains("你要寫什麼") and debrief.contains("你能如實說的那一點"),
			"Eddington asks for the page and takes any answer the same way")
		_check(debrief.contains("Kit 那一頁") == from_cambridge and debrief.contains("Kit") == from_cambridge,
			"Only players who met Kit are asked for Kit's page")
		_audit_dialogue([{"t": debrief}], ["炸回", "湧回", "真準", "該死"])
		_check(pages == [1], "The chosen line leaves the island with the plates")
		camp.queue_free()
	# Verify Act 2 Eclipse Station full simulation integration (seed 77).
	var sim := Sim.new(77)
	sim.apply_live_drift_disturbance(-0.48)
	_check(absf(sim.drive_error - 0.52) < 0.001, "apply_live_drift_disturbance adjusts drive_error")
	var station := (load("res://scenes/v2/desk_eclipse_station.tscn") as PackedScene).instantiate()
	root.add_child(station)
	await process_frame
	station.start_station(sim, root_scene._audio)
	for dimensions in [Vector2(1280, 720), Vector2(1600, 900)]:
		station.size = dimensions
		await process_frame
		await process_frame
		var console: PanelContainer = station._console
		_check(console.get_rect().end.x <= dimensions.x and console.get_rect().end.y <= dimensions.y,
			"Eclipse instruments fit at %s" % dimensions)
	_check(station._clock.text == "調整定天鏡" and station._drive_note.text.contains("Shift 微調"), "Warmup shows the drive controls")
	station._begin_hush()
	# Wait for 2.2s hush tween or advance totality directly in headless verification.
	_check(station._phase == station.Phase.HUSH, "Station enters 2nd-contact hush")
	station._begin_totality()
	_check(station._phase == station.Phase.TOTALITY, "Station enters active totality")

	# Trim drive into deadband, expose during the late clear gap, close, and exchange holder.
	sim.drive_error = 0.0
	sim.drive_rate_checked = true
	var late_gap: Dictionary = sim.gaps[2]
	station._t_game = float(late_gap.t) + 1.0
	station._toggle_shutter()
	_check(sim.is_exposing(), "Shutter opens during totality")
	for _i in 32:
		station._advance_totality(0.1)
	station._toggle_shutter()
	_check(not sim.is_exposing(), "Shutter closes cleanly")
	_check(sim.plates.size() == 1, "First plate developed into sim.plates")
	_check(sim.plates[0].usable, "Exposure during late clear gap yields usable stars")
	_check(station._holder_spent, "Holder is marked spent after closing shutter")

	# Trying to reopen before exchanging holder must be blocked.
	station._toggle_shutter()
	_check(not sim.is_exposing(), "Cannot reopen shutter before exchanging spent holder")
	station._change_holder()
	_check(station._change_left > 0.0, "Plate exchange starts 4-second timer")
	for _i in 25:
		station._advance_totality(0.1)
	_check(not station._holder_spent and station._change_left == 0.0, "Fresh plate holder loaded after exchange")
	station._t_game = 291.9
	station._advance_totality(0.1)
	station._callout_tween.custom_step(0.18)
	_check(station._callout.modulate.a > 0.0 and station._callout_line.text == L.t("v2.station.callout.ten_seconds_closed"),
		"Third-contact countdown with a closed shutter leaves out the close instruction")
	station._t_game = Sim.TOTALITY_S - 0.1
	station._advance_totality(0.1)
	_check(station._phase == station.Phase.FLASH and station._callout.modulate.a == 0.0
		and not station._callout_tween.is_running(), "Third contact clears the countdown and stops its tween")
	station.queue_free()

	# Verify Act 3 Darkroom flow (develop -> measure -> telegraph -> epilogue).
	var darkroom := (load("res://scenes/v2/act3_darkroom.tscn") as PackedScene).instantiate()
	root.add_child(darkroom)
	await process_frame
	darkroom.start_act(sim, root_scene._dialogue, root_scene._audio, 2, 1)
	await process_frame
	_check(darkroom._stage == darkroom.Stage.DEVELOP, "Act 3 starts in red-light developing tray")
	_check(darkroom._develop_label.text.contains("在盤上來回移動"), "Developing tray explains how to reveal the stars")
	_finish_dialogue(dialogue)
	darkroom._skip_develop()
	var ledger := _finish_dialogue(dialogue)
	_check(ledger.contains("帳本") and ledger.contains("你寫的是「彎足」") and ledger.contains("Ned")
		and ledger.find("帳本") < ledger.find("先別量"), "The ledger and Ned's sheet come back before any measuring")
	_check(ledger.count("這張是牛津參考片") == 1 and ledger.contains("那時太陽還不在旁邊"),
		"The Oxford plate is introduced once as the same stars photographed away from the Sun")
	_check(not ledger.contains("[b]B[/b]"), "Spoken lines name no keys")
	_check(darkroom._stage == darkroom.Stage.MEASURE, "Developed plates reach the measurement desk")
	_check(not dialogue.active, "The desk is quiet until the plates are compared")
	darkroom._blink.button_pressed = true
	_check(darkroom._plate_view.text == ZH_CATALOG.get_message("v2.darkroom.viewer.showing_oxford")
		and darkroom._blink.text == ZH_CATALOG.get_message("v2.darkroom.viewer.oxford"),
		"Bench names the displayed Oxford plate and Blink offers the eclipse plate")
	_check(not dialogue.active, "Nothing is said until the player comes back to the eclipse plate")
	darkroom._blink.button_pressed = false
	_check(dialogue.active and darkroom._locked, "The first back-and-forth stops the desk for the outward jump")
	var jump := _finish_dialogue(dialogue)
	_check(jump.contains("往外跳") and jump.contains("我想起 Ned") and jump.contains("半格") and jump.contains("一格") and jump.contains("尺在你手上"),
		"The jump hands half-or-whole to the player")
	darkroom._blink.button_pressed = true
	darkroom._blink.button_pressed = false
	_check(not dialogue.active and not darkroom._locked, "The jump is spoken once")
	darkroom._dial.value = sim.plates[0].value
	darkroom._record_reading()
	var comb := sim.combined()
	_check(comb.n == 1 and darkroom._summary.text == (String(ZH_CATALOG.get_message("v2.darkroom.chart.summary")) % [
		ZH_CATALOG.get_message("v2.darkroom.chart.combined"), "%.2f″ ± %.2f″" % [comb.value, comb.sigma]]),
		"Combined measurement includes player's read plate")
	_check(darkroom._last_recorded_plate == sim.plates[0].number, "Measurement reveal tracks the recorded plate number")
	darkroom._inclusions[0].button_pressed = false
	_check(sim.combined().n == 0 and dialogue.active, "Leaving a plate out draws Eddington's remark")
	var excluded := _finish_dialogue(dialogue)
	_check(excluded.contains("問號") and excluded.contains("劍橋"), "Exclusion is the Cambridge question mark")
	darkroom._inclusions[0].button_pressed = true
	darkroom._inclusions[0].button_pressed = false
	_check(not dialogue.active, "The question-mark remark is spoken once")
	darkroom._inclusions[0].button_pressed = true
	_check(sim.combined().n == 1, "The plate can be counted again")
	darkroom._lock_result()
	_check(darkroom._stage == darkroom.Stage.TELEGRAPH and dialogue.active, "The telegraph form opens with a word about its readers")
	var readers := _finish_dialogue(dialogue)
	_check(readers.contains("戴森") and readers.contains("Kit") and readers.contains("Ashby"), "The telegram has named readers")
	var recap := ""
	for label: Label in darkroom.find_children("*", "Label", true, false):
		recap += label.text + "\n"
	_check(recap.contains("發電報求個穩妥，留兩倍的量測餘地") and not recap.contains("σ"),
		"The form explains the wider range in plain words")
	var morse := MorseSink.new()
	var expected_patterns := [
		". ..", ".... ---", "..- -.", "-.-. .-..",
	]
	darkroom._choose_wire(Judgment.TELEGRAMS[1])
	darkroom._choose_reason("measured")
	_check(not darkroom._send.disabled, "Telegraph can be sent after choosing a wire and a reason")
	var epilogue_signals: Array[bool] = []
	darkroom.epilogue_reached.connect(func(): epilogue_signals.append(true))
	darkroom._audio = morse
	await _send_telegram(darkroom)
	darkroom._audio = root_scene._audio
	_check(morse.pattern == expected_patterns[1], "Telegraph plays the Morse pattern for hopeful")
	var reply := _finish_dialogue(dialogue, {"london_annotation": 0})
	_check(reply.contains("留在帳本上的「彎足」") and reply.contains("簽名"), "The ledger closes on both the entry and Ashby's signature")
	_check(reply.contains("這次它要發到倫敦去") and reply.contains("把這個範圍寫進本子"), "The reply addresses both the wire and its basis")
	_check(darkroom._stage == darkroom.Stage.EPILOGUE, "Telegraph reaches the London epilogue")
	_check(epilogue_signals == [true], "Entering the epilogue signals journey completion once")
	await process_frame
	await process_frame

	# STORY_V3_REVIEW #3 and #5: Ashby adds to his own line, Kit reads the page.
	var london := _labels(darkroom._page)
	_check(sim.evidence_class() == "favors_e", "Fixture: one clear plate read at its true value separates the two answers")
	_check(london.contains("Kit 把那一頁念了兩遍：「我沒抬頭。我看的是星點和雲縫。」"), "London reads back the chosen line word for word")
	_check(london.contains("筆停在「彎一半」旁邊") and london.contains("讓原來那行字留著，在旁邊寫下") and london.contains("「我押錯了。照片是你拍的，我用那支放大鏡看過了。」"),
		"Ashby keeps his line and adds beside it")
	_check(london.contains("從雨開始講") and london.contains("問號還在"), "Kit asks to hear it from the rain; Ned's question mark stays")
	_check(london.contains("愛丁頓和科廷漢姆在普林西比的量測")
		and london.contains("都比「彎一半」更靠近「彎足」") and london.contains("遠征隊在倫敦公布的量測")
		and london.contains("普林西比遠征隊　1.61″ ± 0.30″")
		and london.contains("你在普林西比的讀數　%.2f″ ± %.2f″" % [comb.value, comb.sigma]),
		"London says what happened in plain words, then the numbers")
	_check(not london.contains("勝出") and not london.contains("宣告"), "Nobody announces a winner")
	_check(reply.contains("那一行就留在電報旁邊。") and not reply.contains("索布拉爾量出的數字更接近") and london.contains("你那一行　彎足（1.75″）")
		and london.contains("你補的一行　我在普林西比量到的，偏向「彎足」。"),
		"A full reading and correct bet can be annotated without erasing the bet")
	for i in [0, 2, 3]:
		darkroom._show_telegraph()
		var wire: Dictionary = Judgment.TELEGRAMS[i]
		darkroom._choose_wire(wire)
		darkroom._choose_reason("measured")
		_check(not darkroom._send.disabled, "Telegraph can send %s with a reason" % wire.id)
		darkroom._audio = morse
		await _send_telegram(darkroom)
		darkroom._audio = root_scene._audio
		_check(morse.pattern == expected_patterns[i], "Telegraph plays the Morse pattern for %s" % wire.id)
		_finish_dialogue(dialogue, {"london_annotation": 0})
		_check(darkroom._stage == darkroom.Stage.EPILOGUE, "Telegraph reaches the London epilogue")
	morse.free()
	darkroom.queue_free()

	var unsure := await _to_london(root_scene, sim, (Sim.HALF + Sim.EINSTEIN) * 0.5, "undecided", "uncertain", 2, 0)
	_check(sim.evidence_class() == "ambiguous", "Fixture: a reading between the two answers cannot tell them apart")
	_check(unsure.ledger.contains("「你的照片還說不準。巴西的說得準。兩個地方指著同一邊。我改。」") and unsure.ledger.contains("天黑得像有人把蓋子闔上"),
		"Plates that cannot tell: Ashby changes on Brazil's")
	_check(unsure.ledger.contains("你那一行　彎足（1.75″）") and unsure.ledger.contains("你補的一行　我在普林西比的讀數，還不足以定下彎了多少。"),
		"An ambiguous reading stays inconclusive even when the bet agrees with the expedition")
	var half := await _to_london(root_scene, sim, Sim.HALF, "undecided", "uncertain", 1, 0)
	_check(sim.evidence_class() == "favors_half" and half.reply.contains("你寫的是「彎一半」。索布拉爾量出的數字更接近「彎足」。")
		and half.ledger.contains("你那一行　彎一半（0.87″）") and half.ledger.contains("你補的一行　我在普林西比量到的，偏向「彎一半」。"),
		"A half reading matching the bet can be recorded alongside the expedition's full result")
	var direct := await _to_london(root_scene, sim, Sim.EINSTEIN, "hopeful", "measured", -1, 2)
	_check(direct.ledger.contains("「我押錯了。照片是你拍的，我一張一張看過了。」") and direct.ledger.contains("念了兩遍：「先空著。等照片洗出來再寫。」")
		and not direct.ledger.contains("Kit") and not direct.ledger.contains("Ned") and not direct.ledger.contains("放大鏡")
		and not direct.ledger.contains("你補的一行"),
		"A direct start gets the same close without people or things from Cambridge")
	var clouded := await _to_london(root_scene, Sim.new(77), 0.0, "none", "uncertain", 0, 1)
	_check(clouded.ledger.contains("「你把『無結果』發了回來。巴西的照片我看了。我改。」") and clouded.ledger.contains("我沒抬頭"),
		"No plates: Ashby names the wire the player sent and the photographs that changed his line")
	_check(clouded.reply.contains("你寫的是「不彎」。索布拉爾量出的數字更接近「彎足」。"),
		"Ashby addresses the zero wager and invites another line beside it")
	_check(clouded.ledger.contains("你那一行　不彎（0″）") and clouded.ledger.contains("你補的一行　我在普林西比沒有量出讀數。")
		and clouded.ledger.contains("你在普林西比的讀數　沒有讀數") and not clouded.reply.contains("星點與雲"),
		"Without plates, the player can record no result beside the original bet")
	var blank := await _to_london(root_scene, Sim.new(77), 0.0, "none", "uncertain", 3, 0, 1)
	_check(blank.reply.contains("註明「已公布」。另起一行。") and blank.ledger.contains("你那一行　留白未押")
		and blank.ledger.contains("你補的一行　遠征隊公布的結果，較靠近「彎足」。"),
		"A player who left the bet blank can write the published result beside it")
	var additions := {}
	for evidence in ["favors_e", "ambiguous", "none", "favors_half"]:
		additions[StoryScript.london_ashby_addition(evidence, "none", 1)] = true
	_check(additions.size() == 4, "Each evidence state gets its own addition")
	var records := {
		"zh_TW": "索布拉爾 4 吋鏡底片　1.98″ ± 0.12″\n普林西比遠征隊　1.61″ ± 0.30″",
		"en": "Sobral 4-inch telescope  1.98″ ± 0.12″\nPríncipe expedition  1.61″ ± 0.30″",
		"ja": "ソブラルの4インチ望遠鏡　1.98″ ± 0.12″\nプリンシペ遠征隊　1.61″ ± 0.30″",
		"ko": "소브랄 4인치 망원경　1.98″ ± 0.12″\n프린시페 원정대　1.61″ ± 0.30″",
	}
	var own_labels := {
		"zh_TW": "你在普林西比的讀數　%s",
		"en": "Your Príncipe reading: %s",
		"ja": "プリンシペであなたが得た値　%s",
		"ko": "프린시페에서 당신이 읽은 값　%s",
	}
	for locale: String in L.LOCALES:
		L.apply(locale)
		var catalog := load("res://locale/%s.po" % locale) as Translation
		var measured := await _to_london(root_scene, sim, 1.72, "hopeful", "measured", 0, 1)
		var total: Dictionary = sim.combined()
		var value := "%.2f″ ± %.2f″" % [total.value, total.sigma]
		var own: String = own_labels[locale] % value
		var note := String(catalog.get_message("v2.story.london.annotation.full"))
		var annotation := String(catalog.get_message("v2.london.ledger.annotation")) % note
		_check(total.n > 0 and measured.ledger.contains(records[locale]) and measured.ledger.contains(own),
			"%s London identifies the published plates and the player's reading" % locale)
		_check(measured.reply.contains(catalog.get_message("v2.story.london.annotation.prompt"))
			and measured.ledger.contains(annotation), "%s London keeps the usable-plate annotation" % locale)
		var response := String(catalog.get_message("v2.story.london.annotation.reply_wrong")) % catalog.get_message("v2.ledger.no_bend")
		_check(measured.reply.contains(response), "%s Ashby addresses the zero wager on the measured route" % locale)
		var workbook := await _to_london(root_scene, sim, 1.72, "hopeful", "measured", -1, 2)
		var readback := String(catalog.get_message("v2.story.london.page_read.workbook")) % catalog.get_message(StoryScript.KIT_PAGE_LINES[2])
		_check(workbook.ledger.contains(records[locale]) and workbook.ledger.contains(own)
			and workbook.ledger.contains(catalog.get_message("v2.london.report")) and workbook.ledger.contains(readback),
			"%s direct start separates the readings and keeps the workbook close" % locale)
	L.apply("zh_TW")
	# Tear down this in-process fixture. Quit requests run in child processes.
	await root_scene._audio.stop_and_drain()
	root_scene.queue_free()
	await process_frame


func _test_checkpoint_continue() -> void:
	var previous_path := OS.get_environment("EDD_SETTINGS_PATH")
	var dir := "res://.godot/checkpoint-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_check(DirAccess.make_dir_absolute(dir) == OK, "Checkpoint fixture directory is created")
	OS.set_environment("EDD_SETTINGS_PATH", dir.path_join("settings.cfg"))
	Checkpoint.force_enabled = true
	Checkpoint.clear()

	var scene := load("res://scenes/v2/game_root.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	var title: Control = game._stage
	_check(not title.find_children("*", "Button", true, false).any(
		func(button: Button) -> bool: return button.text.begins_with("繼續旅程")),
		"Fresh title has no Continue button")
	var focus := root.gui_get_focus_owner() as Button
	_check(focus != null and focus.text == "開始旅程　·　劍橋 1917", "Fresh title focuses Cambridge")

	game._start_game(true)
	while game._transitioning:
		await process_frame
	game._stage.act_finished.emit(2)
	while game._transitioning:
		await process_frame
	game._stage.finished.emit()
	while game._transitioning:
		await process_frame
	_check(Checkpoint.peek() == "principe", "Arriving in Príncipe saves a checkpoint")
	var saved_seed: int = game._sim.run_seed
	await _free_game(game)

	game = scene.instantiate()
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	game.size = Vector2(1280, 720)
	await process_frame
	await process_frame
	focus = root.gui_get_focus_owner() as Button
	_check(game.size == Vector2(1280, 720) and focus != null and focus.text == "繼續旅程　·　普林西比"
		and game.get_global_rect().encloses(focus.get_global_rect()),
		"Relaunched title focuses the Príncipe Continue button within the 1280 × 720 layout")
	_press_button(game._stage, "繼續旅程　·　普林西比")
	while game._transitioning:
		await process_frame
	_check(game._stage.scene_file_path == "res://scenes/v2/act2_principe.tscn", "Príncipe resume skips the voyage")
	_check(game._bet_1917 == 2 and game._from_cambridge, "Príncipe restores the Cambridge prediction and route")
	var sim: Sim = game._sim
	_check(sim.run_seed == saved_seed, "Príncipe restores the same sky")
	sim.open_shutter(220.0)
	sim.accumulate(5.0, 0.0)
	var plate := sim.close_shutter()
	_check(plate.usable, "The checkpoint fixture exposes a usable plate")
	game._on_principe_finished(sim, 1)
	while game._transitioning:
		await process_frame
	_check(Checkpoint.peek() == "darkroom", "Entering the darkroom saves the exposed plate")
	await _free_game(game)
	await _standalone_run_keeps_journey(scene)

	game = scene.instantiate()
	root.add_child(game)
	_press_button(game._stage, "繼續旅程　·　暗房測微")
	while game._transitioning:
		await process_frame
	_check(game._stage.scene_file_path == "res://scenes/v2/act3_darkroom.tscn", "Continue opens the darkroom")
	_check(game._bet_1917 == 2 and game._from_cambridge and game._sim.run_seed == saved_seed,
		"Darkroom restores the Cambridge prediction, route, and sky")
	_check(game._sim.plates.size() == 1 and game._sim.plates[0] == plate, "Darkroom restores the original plate")
	_check(game._stage._kit_page == 1, "Darkroom restores the chosen page for the London readback")
	game._stage.epilogue_reached.emit()
	_check(Checkpoint.peek().is_empty(), "Finishing the Cambridge journey clears Continue")
	await _free_game(game)

	await _test_legacy_darkroom_continue(scene)

	Checkpoint.clear()
	Checkpoint.force_enabled = false
	DirAccess.remove_absolute(dir)
	OS.set_environment("EDD_SETTINGS_PATH", previous_path)


func _test_legacy_darkroom_continue(scene: PackedScene) -> void:
	var sim := Sim.new(1919)
	sim.drive_wound = true
	sim.drive_error = 0.0
	sim.drive_rate_checked = true
	sim.open_shutter(220.0)
	sim.accumulate(5.0, 0.0)
	var plate := sim.close_shutter()
	plate.erase("drive_trail")
	plate.erase("signed_drive_trail")
	var story = root.get_node("Story")
	story.reset()
	var saved_story: Dictionary = story.to_save()
	for key in ["v2_bet", "v2_run_seed", "v2_from_cambridge"]:
		saved_story.erase(key)
	for from_departure: bool in [true, false]:
		saved_story["bet_1917"] = {"pick": 2, "sure": 1} if from_departure else {}
		Checkpoint._write({
			"version": 1, "chapter": "darkroom", "story": saved_story,
			"darkroom": {
				"seed": sim.run_seed, "sim": Checkpoint.darkroom_state(sim),
				"from_departure": from_departure, "plate_changed": true,
				"comparison_fetched": false, "workbook_seen": false, "blink_hint_seen": false,
			},
		})
		var game := scene.instantiate()
		root.add_child(game)
		_press_button(game._stage, "繼續旅程　·　暗房測微")
		while game._transitioning:
			await process_frame
		var route := "journey" if from_departure else "standalone"
		_check(game._sim.run_seed == sim.run_seed and game._sim.plates == [plate],
			"Legacy %s Continue restores the original seed and plate" % route)
		_check(game._from_cambridge == from_departure and game._bet_1917 == (2 if from_departure else -1),
			"Legacy %s Continue restores the route and prediction" % route)
		var darkroom: Control = game._stage
		_finish_dialogue(game._dialogue)
		_press_button(darkroom._page, L.t("v2.darkroom.develop.skip"))
		_finish_dialogue(game._dialogue)
		var note: Label = darkroom._plate_notes
		_check(darkroom._stage == darkroom.Stage.MEASURE and note.text ==
			L.t("v2.darkroom.plates.note") % [plate.stars, L.t("v2.darkroom.plates.clear"), L.t("v2.darkroom.plates.no_streaks")],
			"Legacy %s Continue describes the saved glass without claiming the drive was checked" % route)
		if darkroom._stage == darkroom.Stage.MEASURE:
			_press_button(darkroom._page, L.t("v2.darkroom.chart.lock"))
			_finish_dialogue(game._dialogue)
		var buttons: Array[Node] = darkroom._page.find_children("*", "Button", true, false)
		_check(darkroom._stage == darkroom.Stage.TELEGRAPH and buttons[4].disabled and not buttons[5].disabled,
			"Legacy %s Continue reaches a valid telegram with no recorded reading" % route)
		buttons[3].pressed.emit()
		buttons[5].pressed.emit()
		await _send_telegram(darkroom)
		_finish_dialogue(game._dialogue, {"london_annotation": 0})
		_check(Checkpoint.peek().is_empty(), "Completing the legacy %s clears its checkpoint" % route)
		await _free_game(game)


## A journey checkpoint is waiting; the player tries the standalone 1919 option,
## quits mid-way, relaunches, plays it to London. Continue still offers the journey.
func _standalone_run_keeps_journey(scene: PackedScene) -> void:
	var game := scene.instantiate()
	root.add_child(game)
	_press_button(game._stage, "直入日全食　·　普林西比 1919")
	while game._transitioning:
		await process_frame
	_check(game._stage.scene_file_path == "res://scenes/v2/act2_principe.tscn" and not game._from_cambridge,
		"Standalone option opens Príncipe outside the journey")
	_check(Checkpoint.peek() == "darkroom", "Standalone Príncipe leaves the journey checkpoint in place")
	await _free_game(game)

	game = scene.instantiate()
	root.add_child(game)
	_check(game._stage.find_children("*", "Button", true, false).any(
		func(button: Button) -> bool: return button.text == "繼續旅程　·　暗房測微"),
		"Relaunch after quitting a standalone run still offers the journey")
	_press_button(game._stage, "直入日全食　·　普林西比 1919")
	while game._transitioning:
		await process_frame
	var sim: Sim = game._sim
	sim.open_shutter(220.0)
	sim.accumulate(5.0, 0.0)
	sim.close_shutter()
	game._on_principe_finished(sim, 2)
	while game._transitioning:
		await process_frame
	_check(game._stage.scene_file_path == "res://scenes/v2/act3_darkroom.tscn", "Standalone run reaches the darkroom")
	game._stage.epilogue_reached.emit()
	_check(Checkpoint.peek() == "darkroom", "Finishing a standalone run to London keeps the journey checkpoint")
	await _free_game(game)


func _test_video_settings_persistence() -> void:
	var previous_path := OS.get_environment("EDD_SETTINGS_PATH")
	var path := "res://.godot/video-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	OS.set_environment("EDD_SETTINGS_PATH", path)
	var cfg := ConfigFile.new()
	cfg.set_value("ui", "text_scale", 1.2)
	cfg.set_value("video", "width", 1024)
	cfg.set_value("video", "height", 768)
	_check(cfg.save(path) == OK, "Video fixture settings are saved")
	var calls: Array = []
	GameSettings.video_call = func(method: StringName, args: Array) -> void: calls.append([method, args])
	GameSettings._video_applied = false

	var scene := load("res://scenes/v2/game_root.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	game.size = Vector2(1280, 720)
	game._open_settings()
	await process_frame
	await process_frame
	var frame := game.get_node("SettingsOverlay/Center").get_child(0) as PanelContainer
	_check(game.size == Vector2(1280, 720) and game.get_global_rect().encloses(frame.get_global_rect()),
		"Settings fit at 1280 × 720 and 1.2x text scale")
	_check(GameSettings.resolution == Vector2i(1600, 900), "Unsupported saved resolution falls back to 1600 × 900")
	calls.clear()
	var resolutions: OptionButton = game._resolution_option
	var display_mode: OptionButton = game._display_mode_option
	resolutions.select(0)
	resolutions.item_selected.emit(0)
	display_mode.select(1)
	display_mode.item_selected.emit(1)
	_check([&"window_set_size", [Vector2i(1280, 720)]] in calls, "Resolution selection requests 1280 × 720")
	_check([&"window_set_mode", [DisplayServer.WINDOW_MODE_FULLSCREEN]] in calls, "Fullscreen selection requests fullscreen")
	game._close_settings()
	await _free_game(game)

	GameSettings.fullscreen = false
	GameSettings.resolution = Vector2i(1600, 900)
	GameSettings._video_applied = false
	game = scene.instantiate()
	root.add_child(game)
	game._open_settings()
	resolutions = game._resolution_option
	display_mode = game._display_mode_option
	_check(GameSettings.fullscreen and GameSettings.resolution == Vector2i(1280, 720),
		"Fullscreen and 1280 × 720 survive relaunch")
	_check(display_mode.get_item_text(display_mode.selected) == "全螢幕"
		and resolutions.get_item_text(resolutions.selected) == "1280 × 720",
		"Relaunched controls show the saved fullscreen mode and resolution")
	calls.clear()
	display_mode.select(0)
	display_mode.item_selected.emit(0)
	resolutions.select(2)
	resolutions.item_selected.emit(2)
	_check([&"window_set_mode", [DisplayServer.WINDOW_MODE_WINDOWED]] in calls, "Windowed selection requests a window")
	_check([&"window_set_size", [Vector2i(1920, 1080)]] in calls, "Resolution selection requests 1920 × 1080")
	game._close_settings()
	await _free_game(game)

	GameSettings.fullscreen = true
	GameSettings.resolution = Vector2i(1600, 900)
	GameSettings._video_applied = false
	game = scene.instantiate()
	root.add_child(game)
	game._open_settings()
	resolutions = game._resolution_option
	display_mode = game._display_mode_option
	_check(not GameSettings.fullscreen and GameSettings.resolution == Vector2i(1920, 1080),
		"Windowed mode and 1920 × 1080 survive relaunch")
	_check(display_mode.get_item_text(display_mode.selected) == "視窗"
		and resolutions.get_item_text(resolutions.selected) == "1920 × 1080",
		"Third launch shows the saved windowed mode and resolution")
	game._close_settings()
	await _free_game(game)

	GameSettings.video_call = GameSettings._window_call
	GameSettings._video_applied = false
	DirAccess.remove_absolute(path)
	OS.set_environment("EDD_SETTINGS_PATH", previous_path)
	GameSettings.load_settings()


func _free_game(game: Node) -> void:
	await game._audio.stop_and_drain()
	game.queue_free()
	await process_frame
