extends "res://v3/tests/e2e/test_input_full_loop.gd"

const SaveState := preload("res://v3/director/scripts/save_state.gd")
const JournalTest := preload("res://v3/journal/tests/test_recorded_journal.gd")
const BOOK := "ExpeditionJournal"
const LEFT := "View/World/PaperLeft/Ink"
const RIGHT := "View/World/PaperRight/Ink"
const LEAF := "View/World/Book/Binding/TurnLeaf"

var _quit_from_journal := false
var _darkroom_reading := ""


func _run() -> void:
	Engine.max_fps = 60
	_quit_from_journal = OS.get_cmdline_user_args().has("--quit-from-journal")
	if _quit_from_journal:
		_route = "quit from journal"
		await _journey()
		quit(1)
		return
	await _check_relaunch()
	await super._run()


func _arrive(index: int) -> bool:
	if index == 0:
		return await super._arrive(index)
	var director := current_scene
	if not await _until(func() -> bool: return director.has_node(BOOK),
			"Continue opens the journal after Act %d" % index, 4.0):
		return false
	var book := director.get_node(BOOK)
	_expect(book.is_open and book.spread_index == index - 1 and director.current_act == index - 1
		and not director.get_node("%PreviewCard").visible, "the last act opens before the next card")
	_expect(book.get_node("BookAction").has_focus(), "Close journal starts focused")
	_expect(book.reduced_motion == director.state.reduced_motion, "the journal follows the saved motion setting")
	_expect(SaveState.new(director.save_path).last_act == index, "the next act is saved before Close")
	if _quit_from_journal:
		if _failed == 0:
			root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
			await process_frame
		return false

	var first := index - 1
	var other := first - 1 if index == 4 else first + 1
	if not await _turn(book, first, other) or not await _turn(book, other, first):
		return false
	_expect(book.get_node("BookAction").has_focus(), "page turns keep focus on Close")
	if index == 4:
		_darkroom_reading = book.get_node(RIGHT).note()
		_expect(_darkroom_reading == "1.57″", "the Act IV journal shows the measured limb reading")
	var cards := []
	var card := director.get_node("%PreviewCard") as Control
	var record_card := func() -> void: cards.append(card.visible)
	card.visibility_changed.connect(record_card)
	if index % 2 == 1:
		_press(KEY_ENTER, JOY_BUTTON_A)
	else:
		_press(KEY_ESCAPE, JOY_BUTTON_B)
	# A second cancel during the transition may not reach the next act.
	_press(KEY_ESCAPE, JOY_BUTTON_B)
	var arrived := await super._arrive(index)
	card.visibility_changed.disconnect(record_card)
	_expect(cards == [true, false] and not director.has_node(BOOK), "Close advances through one card")
	return arrived


func _turn(book: Node, from: int, to: int) -> bool:
	var forward := to > from
	_press(KEY_RIGHT if forward else KEY_LEFT, JOY_BUTTON_DPAD_RIGHT if forward else JOY_BUTTON_DPAD_LEFT)
	_expect(book.get_node(LEAF).visible == not book.reduced_motion
		and book.spread_index == (to if book.reduced_motion else from),
		"reduced motion cuts and full motion turns the leaf")
	return await _until(func() -> bool: return book.spread_index == to, "the requested spread settles")


func _screen(name_: String, needs_focus := true) -> void:
	await super._screen(name_, needs_focus)
	if name_ == "London ending":
		await _check_coda(_darkroom_reading)


func _check_coda(reading: String) -> void:
	var director := current_scene
	var return_button: Button = director._act_next
	var board := director.active_scene.get_node("Board/Results") as Label3D
	var board_reading := board.text.get_slice("\n", 4)
	_expect(return_button.has_focus(), "Return to Title starts focused in the coda")
	_press(KEY_LEFT, JOY_BUTTON_DPAD_LEFT)
	_expect(root.gui_get_focus_owner() == director._act_journal, "Left reaches Field Journal")
	_press(KEY_ENTER, JOY_BUTTON_A)
	var book := director.get_node_or_null(BOOK)
	if not _expect(book != null and book.is_open and book.spread_index == 4, "the coda opens Act V"):
		return
	var page := book.get_node(RIGHT)
	_expect(page.note().contains(board_reading) and board_reading.ends_with(reading),
		"the Act V journal and London board show the same limb reading")
	for figure in ["0.87″", "1.75″", "1.98″ ± 0.12″", "1.61″ ± 0.30″"]:
		_expect(page.note().contains(figure), "the verdict includes " + figure)
	await _turn(book, 4, 3)
	await _turn(book, 3, 4)
	for path in [LEFT, RIGHT]:
		var ink := book.get_node(path)
		ink.set_script(JournalTest.FontProbe)
		ink.set_page(4, path == RIGHT, director.state.locale, book._record)
		await process_frame
		for value: String in ink.note().split("\n"):
			var paragraph := ink.drawn_paragraphs.get(value) as TextParagraph
			if _expect(paragraph != null, "the verdict line is drawn: " + value):
				if path == RIGHT:
					_expect(paragraph.get_size().y <= 70.0, "the verdict line fits before the next row: " + value)
				var glyphs := TextServerManager.get_primary_interface().shaped_text_get_glyphs(paragraph.get_rid())
				var missing := PackedStringArray()
				var rendered := 0
				for glyph in glyphs:
					if glyph.flags & TextServer.GRAPHEME_IS_VIRTUAL:
						continue
					rendered += 1
					var characters := value.substr(glyph.start, glyph.end - glyph.start)
					if not characters.strip_edges().is_empty() and (not glyph.font_rid.is_valid() or glyph.index == 0):
						missing.append(characters)
				_expect(rendered > 0 and missing.is_empty(),
					"the verdict shapes without missing glyphs: %s (%s)" % [value, ", ".join(missing)])
		_check_glyphs(ink.heading(), ink.FONTS[director.state.locale], "Verdict", ink)
	_press(KEY_ESCAPE, JOY_BUTTON_B)
	await process_frame
	_expect(director.phase == director.Phase.CODA and return_button.has_focus(),
		"closing the verdict restores Return to Title")


func _check_relaunch() -> void:
	_route = "save and relaunch"
	var settings := FileAccess.create_temp(FileAccess.WRITE, "edd-journal-flow", "cfg")
	var path := settings.get_path_absolute()
	var progress := path.get_basename() + "_progress.cfg"
	OS.set_environment("EDD_SETTINGS_PATH", path)
	OS.set_environment("EDD_LOCALE", "en")
	SaveState.new(path).set_reduced_motion(true)
	var output: Array = []
	var result := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", ".",
		"--script", get_script().resource_path, "--", "--quit-from-journal"], output, true)
	if _expect(result == 0, "the game quits from the open journal: %s" % str(output)):
		await _resume_saved_act(1)

	var legacy := FileAccess.open(progress, FileAccess.WRITE)
	legacy.store_string("[expedition]\n\nunlocked_act=4\ndeflection_arcsec=0.0\n")
	legacy.close()
	await _resume_saved_act(4)
	_press(KEY_ENTER, JOY_BUTTON_A)
	if await _until(func() -> bool: return current_scene.phase == current_scene.Phase.CODA, "legacy save reaches coda"):
		await _check_coda("0.00″")
	DirAccess.remove_absolute(progress)


func _resume_saved_act(index: int) -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var director := current_scene
	director.fade_seconds = 0.025
	director.card_seconds = 0.1
	_expect(director.get_node("%Continue").has_focus(), "the relaunched title focuses Continue")
	_press(KEY_ENTER, JOY_BUTTON_A)
	var arrived := func() -> bool:
		return director.phase == director.Phase.ACT and director.current_act == index and not director.has_node(BOOK)
	await _until(arrived, "Continue starts the saved act without reopening the journal")
