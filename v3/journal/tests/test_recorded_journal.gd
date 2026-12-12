extends SceneTree

const SaveState := preload("res://v3/director/scripts/save_state.gd")
const Ink := preload("res://v3/journal/page_ink.gd")
const PAGE_SHADER := preload("res://v3/journal/page_turn.gdshader")
const SCENE := "res://v3/journal/scenes/standalone.tscn"
const LEAF := "View/World/Book/Binding/TurnLeaf"
const LEFT := "View/World/PaperLeft/Ink"
const RIGHT := "View/World/PaperRight/Ink"
const READING := 1.624875
const FIGURE_FONT := preload("res://v3/journal/assets/JournalFigures-Regular.ttf")

var _checks := 0
var _failures := 0


class FontProbe extends Ink:
	var drawn_faces: Dictionary[String, Font] = {}
	var drawn_paragraphs: Dictionary[String, TextParagraph] = {}

	func draw_text(value: String, position: Vector2, size: int, color: Color, font: Font, language: String) -> TextParagraph:
		var paragraph := super.draw_text(value, position, size, color, font, language)
		drawn_faces[value] = font
		drawn_paragraphs[value] = paragraph
		return paragraph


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

	await _mouse_aspects(standalone)

	save.unlock_act(3)
	save.record_deflection(READING)
	var recorded := standalone.instantiate()
	journal = recorded.get_node("ExpeditionJournal")
	var page := journal.get_node(RIGHT) as Node2D
	page.set_script(FontProbe)
	var probe := page as FontProbe
	root.add_child(recorded)
	_press_key(KEY_J)
	_check(_left_note(journal) == "The observatory dome opened.", "Act I shows the saved completion fact")
	_press_key(KEY_RIGHT)
	_check(_right_note(journal) == "Newton 0.87″     Einstein 1.75″", "Act II shows the comparison made in the cabin")
	_press_key(KEY_RIGHT)
	_check(_left_note(journal) == "Totality ended at third contact.", "Act III shows the saved completion fact")
	_check(journal.get_node(RIGHT).plate_row(0)[1].is_empty(), "No Act III plate reading was recorded")
	_press_key(KEY_RIGHT)
	_check(_right_note(journal) == "1.62″", "Act IV writes the saved reading to two decimals")
	_check(SaveState.new(path).deflection_arcsec == READING, "The saved reading keeps its full precision")
	var observations := {
		"en": "The plates are measured. The stars have moved.",
		"ja": "乾板の測定を終えた。星の位置がずれていた。",
		"zh_TW": "底片量畢，星光確實偏移了。",
		"ko": "건판 측정을 마쳤다. 별의 위치가 달라졌다.",
	}
	for locale: String in observations:
		probe.drawn_faces.clear()
		probe.drawn_paragraphs.clear()
		journal.set_locale(locale)
		_check(_left_note(journal) == observations[locale], "%s has the Act IV observation" % locale)
		_check(_right_note(journal) == "1.62″", "%s writes the same reading" % locale)
		await process_frame
		_check_page_fonts(probe, locale)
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
	var turn_started_usec := Time.get_ticks_usec()
	_check(journal.get_node(LEAF).visible and journal.spread_index == 0,
		"With motion enabled the page curls before the spread changes")
	var turn: Tween = journal._turn_tween
	turn.pause()
	turn.custom_step(0.32)
	var leaf := journal.get_node(LEAF) as MeshInstance3D
	var has_surface := leaf.mesh != null and leaf.mesh.get_surface_count() > 0
	_check(has_surface and leaf.is_visible_in_tree() and journal.spread_index == 0,
		"A leaf mesh is visible before the spread changes")
	var material := leaf.get_active_material(0) as ShaderMaterial if has_surface else null
	_check(material != null and material.shader == PAGE_SHADER
		and material.get_shader_parameter("turning") == true
		and absf(float(material.get_shader_parameter("progress")) - 0.5) < 0.01,
		"The visible leaf uses the turning shader at mid-turn")
	var front := journal.get_node("View/World/PaperRight") as SubViewport
	var back := journal.get_node("View/World/IncomingLeft") as SubViewport
	_check(material != null and material.get_shader_parameter("front_ink") == front.get_texture()
		and material.get_shader_parameter("back_ink") == back.get_texture(),
		"The forward-turn leaf uses the outgoing right and incoming left ink")
	var lamp := journal.get_node("View/World/Lamp") as SpotLight3D
	_check(leaf.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and lamp.shadow_enabled and is_equal_approx(lamp.shadow_opacity, 1.0),
		"The midpoint leaf and lamp keep full shadow casting enabled")
	turn.play()
	var elapsed := float(Time.get_ticks_usec() - turn_started_usec) / 1_000_000.0
	await create_timer(maxf(0.0, 0.72 - elapsed)).timeout
	_check(not journal.get_node(LEAF).visible and journal.spread_index == 1,
		"The animated turn settles on the next spread")
	journal.reduced_motion = true
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_check(_right_note(journal) == "0.00″", "A recorded zero stays visible with two decimals")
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
	_click(_book_pixel(journal, point), journal.get_viewport())


func _book_pixel(journal: Node, point: Vector3) -> Vector2:
	var book := journal.get_node("View/World/Book") as Node3D
	var camera := journal.get_node("View/World/Camera") as Camera3D
	var surface := journal.get_node("View") as SubViewportContainer
	var pixel := camera.unproject_position(book.to_global(point))
	return surface.get_global_transform_with_canvas() * (pixel * surface.size / Vector2(camera.get_viewport().size))


func _mouse_aspects(standalone: PackedScene) -> void:
	var viewport := SubViewport.new()
	root.add_child(viewport)
	for size: Vector2i in [Vector2i(1600, 1200), Vector2i(1920, 1080), Vector2i(2560, 1080)]:
		viewport.size = size
		var scene := standalone.instantiate()
		viewport.add_child(scene)
		await process_frame
		var journal := scene.get_node("ExpeditionJournal")
		journal.open_journal()
		var points := [
			_book_pixel(journal, Vector3(0.04, 0.032, -0.10)),
			_book_pixel(journal, Vector3(0.10, 0.032, 0.0)),
			_book_pixel(journal, Vector3(0.18, 0.032, 0.10)),
		]
		if size == Vector2i(1600, 1200):
			points.append(Vector2(1447, 735))
		for point: Vector2 in points:
			_click(point, viewport)
			_check(journal.is_open and journal.spread_index == 1,
				"%s right-page click at %s keeps the book open and turns" % [size, point])
			journal.open_journal()
			journal.turn_prev()
		var action := journal.get_node("BookAction") as Button
		_check(action.is_visible_in_tree() and viewport.get_visible_rect().encloses(action.get_global_rect()),
			"%s Close button is fully visible" % size)
		var spread := Rect2(_book_pixel(journal, Vector3(-0.20, 0.032, -0.143)), Vector2.ZERO)
		for corner in [Vector3(0.20, 0.032, -0.143), Vector3(-0.20, 0.032, 0.143), Vector3(0.20, 0.032, 0.143)]:
			spread = spread.expand(_book_pixel(journal, corner))
		_check(not spread.intersects(action.get_global_rect()), "%s Close button clears both pages" % size)
		_click(action.get_global_rect().get_center(), viewport)
		_check(not journal.is_open, "%s Close button closes the journal" % size)
		scene.free()
	viewport.free()


func _click(position: Vector2, viewport: Viewport = root) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = true
	viewport.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	viewport.push_input(event, true)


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


func _check_page_fonts(page: FontProbe, locale: String) -> void:
	_check(page.drawn_faces.get("08") == FIGURE_FONT, "%s draws page 08 with the figure face" % locale)
	_check(page.drawn_faces.get("1.62″") == FIGURE_FONT, "%s draws 1.62″ with the figure face" % locale)
	_check(page.drawn_faces.get(page.heading()) == Ink.FONTS[locale], "%s draws the heading with its locale face" % locale)
	for value: String in ["08", "1.62″", page.heading()]:
		_check(_uses_only_requested_face(page, value), "%s shapes %s entirely in the requested face" % [locale, value])


func _uses_only_requested_face(page: FontProbe, value: String) -> bool:
	var paragraph := page.drawn_paragraphs.get(value) as TextParagraph
	if paragraph == null:
		return false
	var face_rid := page.drawn_faces[value].get_rids()[0]
	var text_server := TextServerManager.get_primary_interface()
	var glyphs := text_server.shaped_text_get_glyphs(paragraph.get_rid())
	if glyphs.is_empty():
		return false
	for glyph in glyphs:
		if glyph.font_rid != face_rid:
			return false
	return true


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)
