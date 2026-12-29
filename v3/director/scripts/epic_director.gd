extends Node

const SaveState := preload("res://v3/director/scripts/save_state.gd")
const MANIFEST := preload("res://v3/director/data/acts_manifest.json")
const STRINGS := preload("res://v3/director/data/title_strings.json")
const CaptionStack := preload("res://v3/director/scripts/caption_stack.gd")
const JOURNAL := preload("res://v3/journal/scenes/expedition_journal.tscn")
const JournalCopy := preload("res://v3/journal/journal_copy.gd")
const SETTINGS_CASE := "res://v3/settings/scenes/settings_case.tscn"
const CAPTION_THEME := preload("res://v3/director/scenes/caption_theme.tres")
const LATIN_TITLE_FONT := preload("res://assets/fonts/LibreBaskerville-Regular.ttf")
const NUMERALS := ["I", "II", "III", "IV", "V"]
const LANGUAGE_NAMES := ["EN", "JA", "繁中", "KO"]
const IVORY := Color("#e6e2d8")
const SILVER := Color("#a5afc2")
const GOLD := Color("#f2cc94")
const CODA_INSET := 50.0

enum Phase { TITLE, INTERLUDE, ACT, PREVIEW, CODA, JOURNAL }

@export var fade_seconds := 0.42
@export var card_seconds := 1.65
# GameSettings honors EDD_SETTINGS_PATH for isolated developer and test runs.
var save_path := GameSettings.settings_path()
var acts: Array = MANIFEST.data.duplicate(true)
var state: SaveState
var phase := Phase.TITLE
var current_act := -1
var active_scene: Node

var _time := 0.0
var _theme := Theme.new()
var _latin_title_font := FontVariation.new()
var _menu: VBoxContainer
var _heading: Label
var _year: Label
var _subtitle: Label
var _options: VBoxContainer
var _picker: VBoxContainer
var _act_buttons: Array[Button] = []
var _language_buttons: Array[Button] = []
var _language: Label
var _begin: Button
var _continue: Button
var _select: Button
var _motion: Button
var _back: Button
var _card: ColorRect
var _card_title: Label
var _coordinates: Label
var _preview_note: Label
var _preview_actions: HBoxContainer
var _preview_next: Button
var _preview_title: Button
var _act_actions: HBoxContainer
var _act_next: Button
var _act_title: Button
var _act_journal: Button
var _slide_prompt: Label
var _slide_number: Label
var _coda: Label
var _veil: ColorRect
var _pause_menu: VBoxContainer
var _resume: Button
var _settings: Button
var _settings_case: Node3D
var _paused_focus: Control
var _paused_camera: Camera3D
var _act_canvases: Array[CanvasLayer] = []

@onready var _camera: Camera3D = %ObservatoryCamera
@onready var _instrument: Node3D = %TitleInstrument
@onready var _observatory: WorldEnvironment = %Observatory
@onready var _sky: Environment = _observatory.environment
@onready var _camera_rest: Vector3 = _camera.rotation


func _ready() -> void:
	# Progress made through the old epic launcher is read once; the next save writes the default path.
	# Preserve progress from the old epic launcher until the next write migrates it.
	state = SaveState.new(save_path, "user://epic_v3_progress.cfg" if save_path == GameSettings.settings_path() else "")
	GameSettings.load_settings(save_path)
	var locale_override := OS.get_environment("EDD_LOCALE")
	if not locale_override.is_empty():
		state.locale = L.resolve(locale_override)
	L.apply(state.locale)
	GameSettings.reduced_motion = state.reduced_motion
	# The original camera 1 still uses this pose of the four graduated rings.
	%Armillary.get_node("Horizon").rotation = Vector3(-0.1912, 0.4172, 0.2084)
	%Armillary.get_node("Meridian").rotation = Vector3(0.6052, -0.8484, -0.3884)
	%Armillary.get_node("Equatorial").rotation = Vector3(-0.8836, 0.3332, 1.0472)
	%Armillary.get_node("Declination").rotation = Vector3(0.2872, 1.2784, -0.7368)
	_build_interface()
	_refresh_menu()
	_focus_title_menu()
	if "--package-smoke" in OS.get_cmdline_user_args():
		_smoke_title_to_cambridge.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()


func _smoke_title_to_cambridge() -> void:
	print("PACKAGE_SMOKE v3_title")
	print("PACKAGE_SMOKE v3_begin=", _begin.text)
	await enter_act(0)
	if phase != Phase.ACT or active_scene.scene_file_path != "res://v3/acts/act1_cambridge/act1_dome.tscn":
		push_error("Package smoke did not reach Act I Cambridge")
		get_tree().quit(1)
		return
	print("PACKAGE_SMOKE cambridge")
	get_tree().quit()


func _process(delta: float) -> void:
	if phase == Phase.TITLE and not state.reduced_motion:
		_time += delta
		_camera.rotation = _camera_rest + Vector3(sin(_time * 0.18), sin(_time * 0.11), 0) * 0.0014


func _unhandled_input(event: InputEvent) -> void:
	var back := event.is_action_pressed("ui_cancel")
	if phase == Phase.ACT and (back or event.is_action_pressed("pause")):
		if _pause_menu.visible:
			_resume_act()
		elif _settings_case == null:
			_pause_act()
	elif back and phase == Phase.CODA:
		show_title()
	elif back and phase == Phase.TITLE and _picker.visible:
		_show_picker(false)
	else:
		return
	get_viewport().set_input_as_handled()


func _pause_act() -> void:
	_paused_focus = get_viewport().gui_get_focus_owner()
	if _paused_focus == null:
		_paused_focus = _act_title
	_paused_camera = get_viewport().get_camera_3d()
	active_scene.process_mode = Node.PROCESS_MODE_DISABLED
	_act_actions.hide()
	_show_pause_menu(_resume)


func _show_pause_menu(focus: Button) -> void:
	_veil.color.a = 0.75
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_menu.show()
	focus.grab_focus()


func _resume_act() -> void:
	_pause_menu.hide()
	_veil.color.a = 0.0
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_scene.process_mode = Node.PROCESS_MODE_INHERIT
	_act_actions.show()
	_paused_focus.grab_focus()


func _open_settings() -> void:
	_pause_menu.hide()
	_veil.color.a = 0.0
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(active_scene as Node3D).hide()
	var canvases := active_scene.find_children("*", "CanvasLayer", true, false)
	var act_caption := get_node_or_null("/root/Soundscape/CinemaCaptions")
	if act_caption:
		canvases.append(act_caption)
	for canvas in canvases:
		if canvas.visible:
			canvas.hide()
			_act_canvases.append(canvas)
	_settings_case = (load(SETTINGS_CASE) as PackedScene).instantiate()
	_settings_case.preferences_path = save_path
	_settings_case.initial_locale = state.locale
	# The paused act still owns the viewport's world and compositor.
	var case_world := _settings_case.get_node("WorldEnvironment") as WorldEnvironment
	var case_camera := _settings_case.get_node("Camera3D") as Camera3D
	case_camera.environment = case_world.environment
	case_camera.compositor = Compositor.new()
	case_world.environment = null
	(_settings_case.get_node("HUD/Close") as Button).focus_mode = Control.FOCUS_ALL
	var selected_rim: StandardMaterial3D = _settings_case._selected_brass
	selected_rim.emission_enabled = true
	selected_rim.emission = GOLD
	selected_rim.emission_energy_multiplier = 0.55
	_settings_case.settings_changed.connect(func(prefs: Dictionary) -> void:
		state.locale = prefs.locale
		state.reduced_motion = prefs.reduced_motion
		_refresh_menu())
	_settings_case.case_closed.connect(_close_settings)
	add_child(_settings_case)
	case_camera.make_current()


func _close_settings() -> void:
	_settings_case.queue_free()
	_settings_case = null
	(active_scene as Node3D).show()
	_paused_camera.make_current()
	for canvas in _act_canvases:
		canvas.show()
	_act_canvases.clear()
	_show_pause_menu(_settings)


func set_locale(locale: String) -> void:
	state.set_locale(locale)
	L.apply(locale)
	_refresh_menu()


func set_reduced_motion(enabled: bool) -> void:
	state.set_reduced_motion(enabled)
	GameSettings.reduced_motion = enabled
	_refresh_menu()


func record_deflection(arcsec: float) -> void:
	state.record_deflection(arcsec)


func _new_game() -> void:
	state.start_new_game()
	enter_act(0)


func _continue_game() -> void:
	enter_act(state.last_act)


func enter_act(index: int, journal_previous := false) -> void:
	if phase in [Phase.INTERLUDE, Phase.JOURNAL] or index > state.unlocked_act:
		return
	if phase == Phase.ACT and acts[current_act].id == "act4_darkroom" and index == current_act + 1:
		phase = Phase.INTERLUDE
		var bench := active_scene.get_node("BenchMount/Bench")
		await bench.finish_ledger_ink()
	await _fade_to_black()
	_camera.clear_current(false)
	_observatory.environment = null
	if journal_previous:
		# A quit from the journal resumes at the next act, even before its card appears.
		state.reach_act(index)
		await _read_journal(current_act)
		phase = Phase.INTERLUDE
		_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	current_act = index
	var act: Dictionary = acts[index]
	var has_scene := ResourceLoader.exists(act.scene, "PackedScene")
	_card_title.text = act.cards[state.locale]
	_coordinates.text = act.coordinates
	_preview_note.visible = not has_scene
	_preview_actions.visible = not has_scene
	_card.show()
	await _fade(0.0)
	if not has_scene:
		phase = Phase.PREVIEW
		_preview_next.grab_focus()
	else:
		await get_tree().create_timer(card_seconds).timeout
		await _fade(1.0)
		_card.hide()
		var scene: PackedScene = load(act.scene)
		active_scene = scene.instantiate()
		_act_next.disabled = false
		_act_next.focus_mode = Control.FOCUS_ALL
		_act_next.mouse_filter = Control.MOUSE_FILTER_STOP
		_act_actions.focus_mode = Control.FOCUS_ALL
		var act_action: Button
		var bench_focus: Control
		if act.id == "act4_darkroom":
			_act_next.disabled = state.unlocked_act == index
			bench_focus = active_scene.get_node_or_null("BenchFocus") as Control
			var optics := active_scene.get_node("BenchMount/Bench/Rig/Camera3D/OpticalComparison")
			optics.connect("comparison_measured",
				func(_reference: int, _difference: int, reading: float) -> void:
					record_deflection(reading)
					if state.unlocked_act == index:
						state.unlock_act(index + 1)
					_act_next.disabled = false
					_act_next.grab_focus())
		elif act.id == "act5_london":
			_act_next.disabled = true
			active_scene.set("deflection_arcsec", state.deflection_arcsec)
			act_action = active_scene.get_node("HUD/BoardAction")
			var bus := active_scene.get_node("EpicEventBus") as EpicEventBus
			bus.act_completed.connect(func(_id: EpicEventBus.Act, _payload: Dictionary) -> void:
				state.complete_journey()
				_show_coda())
		elif active_scene.has_node("EpicEventBus"):
			_act_next.disabled = state.unlocked_act == index
			if act.id == "act2_voyage":
				act_action = active_scene.get_node("HUD/Controls/ChartAction")
			var bus := active_scene.get_node("EpicEventBus") as EpicEventBus
			bus.act_completed.connect(func(id: EpicEventBus.Act, payload: Dictionary) -> void:
				if id == EpicEventBus.Act.PRINCIPE and payload.has("plates"):
					state.record_plates(payload.plates)
				if state.unlocked_act == index:
					state.unlock_act(index + 1)
				_act_title.focus_next = NodePath()
				_act_next.disabled = false
				_act_next.focus_mode = Control.FOCUS_ALL
				_act_next.mouse_filter = Control.MOUSE_FILTER_STOP
				_act_next.grab_focus())
		add_child(active_scene)
		if not journal_previous:
			state.reach_act(index)
		var interaction: Control = act_action if act_action else bench_focus
		if interaction:
			# Explicit links cross the director and act canvas layers.
			_act_title.focus_next = interaction.get_path()
			_act_title.focus_neighbor_bottom = interaction.get_path()
			_act_actions.focus_neighbor_bottom = interaction.get_path()
			interaction.focus_previous = _act_title.get_path()
			interaction.focus_next = (_act_title if _act_next.disabled else _act_next).get_path()
			interaction.focus_neighbor_top = _act_title.get_path()
		if bench_focus:
			bench_focus.focus_neighbor_bottom = _act_title.get_path()
		await _fade(0.0)
		phase = Phase.ACT
		_act_actions.show()
		if act.id == "act5_london":
			act_action.grab_focus()
		elif act.id == "act3_principe":
			if _act_next.disabled:
				_act_next.focus_mode = Control.FOCUS_NONE
				_act_next.mouse_filter = Control.MOUSE_FILTER_IGNORE
			active_scene.dark_slide_availability_changed.connect(_set_slide_available)
			var slide_available: bool = active_scene.can_toggle_dark_slide()
			_set_slide_available(slide_available)
			(_act_actions if slide_available else _act_title).grab_focus()
		else:
			(bench_focus if bench_focus else _act_actions).grab_focus()
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE


func advance(from_continue := false) -> void:
	if phase == Phase.CODA:
		await show_title()
		return
	if phase != Phase.ACT and phase != Phase.PREVIEW:
		return
	if phase == Phase.ACT and _act_next.disabled:
		return
	var next := current_act + 1
	if next == acts.size():
		await show_title()
		return
	if next > state.unlocked_act:
		state.unlock_act(next)
	await enter_act(next, from_continue and phase == Phase.ACT)


func _read_journal(spread: int) -> void:
	phase = Phase.JOURNAL
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var journal := JOURNAL.instantiate()
	journal.spread_index = spread
	journal.reduced_motion = state.reduced_motion
	journal.set_locale(state.locale)
	journal.update_expedition_data({
		"unlocked_act": state.unlocked_act,
		"deflection_arcsec": state.deflection_arcsec,
		"plates": state.plates,
		"journey_completed": state.journey_completed,
	})
	journal.is_open = true
	add_child(journal)
	await journal.closed
	remove_child(journal)
	journal.queue_free()


func _show_coda() -> void:
	phase = Phase.CODA
	_act_title.hide()
	_act_journal.show()
	_act_next.focus_neighbor_left = _act_journal.get_path()
	_act_next.focus_next = _act_journal.get_path()
	_act_next.text = STRINGS.data[state.locale].title
	_act_next.disabled = false
	_act_next.grab_focus()
	_coda.modulate.a = 1.0 if state.reduced_motion else 0.0
	_coda.show()
	if not state.reduced_motion:
		create_tween().tween_property(_coda, "modulate:a", 1.0, fade_seconds)


func _read_coda_journal() -> void:
	_act_actions.hide()
	_veil.color.a = 1.0
	await _read_journal(current_act)
	_veil.color.a = 0.0
	phase = Phase.CODA
	_act_actions.show()
	_act_next.grab_focus()


func show_title() -> void:
	if phase in [Phase.INTERLUDE, Phase.JOURNAL]:
		return
	var cut := phase == Phase.CODA and state.reduced_motion
	await _fade_to_black(cut)
	current_act = -1
	_observatory.environment = _sky
	_camera.make_current()
	_instrument.show()
	_menu.show()
	_picker.hide()
	_options.show()
	_refresh_menu()
	await _fade(0.0, cut)
	phase = Phase.TITLE
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_title_menu()


func _focus_title_menu() -> void:
	(_begin if _continue.disabled else _continue).grab_focus()


func _fade_to_black(cut := false) -> void:
	phase = Phase.INTERLUDE
	var focused := get_viewport().gui_get_focus_owner()
	if focused:
		focused.release_focus()
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	if active_scene:
		active_scene.process_mode = Node.PROCESS_MODE_DISABLED
	await _fade(1.0, cut)
	_instrument.hide()
	_menu.hide()
	_card.hide()
	_preview_note.hide()
	_preview_actions.hide()
	_act_actions.hide()
	_coda.hide()
	_act_title.show()
	_act_journal.hide()
	_act_next.text = STRINGS.data[state.locale].continue
	_act_next.focus_neighbor_left = NodePath()
	_act_next.focus_next = NodePath()
	_act_title.focus_next = NodePath()
	_act_title.focus_neighbor_bottom = NodePath()
	_act_actions.focus_neighbor_bottom = _act_title.get_path()
	if active_scene:
		remove_child(active_scene)
		active_scene.queue_free()
		active_scene = null


func _fade(alpha: float, cut := false) -> void:
	if cut:
		_veil.color.a = alpha
		return
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_veil, "color:a", alpha, fade_seconds)
	await tween.finished


func _show_picker(open: bool) -> void:
	_options.visible = not open
	_picker.visible = open
	if open:
		_act_buttons[state.unlocked_act].grab_focus()
	else:
		_select.grab_focus()


func _refresh_menu() -> void:
	var strings: Dictionary = STRINGS.data[state.locale]
	_theme.default_font = V2Palette.serif_font()
	var heading_font: Font = _latin_title_font if state.locale == "en" else _theme.default_font
	for line in [_heading, _year, _subtitle, _begin, _continue, _select, _language, _motion] + _language_buttons:
		line.add_theme_font_override("font", heading_font)
	_heading.text = strings.heading
	_subtitle.text = strings.subtitle
	_begin.text = strings.begin
	_continue.text = strings.continue
	_continue.disabled = state.last_act < 0
	_select.text = strings.select
	_language.text = strings.language
	_motion.text = "%s · %s" % [strings.motion, strings.on if state.reduced_motion else strings.off]
	_back.text = strings.back
	_preview_note.text = strings.preview
	_preview_next.text = strings.continue
	_act_next.text = strings.title if phase == Phase.CODA else strings.continue
	_coda.text = strings.coda
	var coda_face := CaptionStack.localized_face(state.locale)
	if coda_face:
		# The Japanese and Traditional Chinese subsets omit 幻.
		coda_face.fallbacks = [V2Palette.NOTO_SERIF]
	_coda.add_theme_font_override("font", coda_face if coda_face else CAPTION_THEME.default_font)
	_preview_title.text = strings.title
	_act_title.text = strings.title
	_act_journal.text = "Field Journal" if state.locale == "en" else JournalCopy.LABELS[state.locale][0]
	_slide_prompt.text = strings.slide
	if _slide_number.is_visible_in_tree():
		_refresh_slide_number()
	_resume.text = strings.resume
	_settings.text = strings.settings
	for index in _language_buttons.size():
		_language_buttons[index].add_theme_color_override("font_color",
			GOLD if SaveState.LOCALES[index] == state.locale else SILVER)
	for index in acts.size():
		var button := _act_buttons[index]
		button.disabled = index > state.unlocked_act
		var text: String = acts[index].cards[state.locale]
		button.text = "%s   %s" % [NUMERALS[index], text.get_slice(" · ", 0)]
		if button.disabled:
			button.text += " · " + strings.locked


func _build_interface() -> void:
	_latin_title_font.base_font = LATIN_TITLE_FONT
	_latin_title_font.fallbacks = [Fonts.SERIF_FACES["zh_TW"]]
	var ui := Control.new()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	ui.theme = _theme
	%Interface.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_theme.set_color("font_color", "Label", IVORY)
	_theme.set_color("font_color", "Button", IVORY)
	_theme.set_color("font_disabled_color", "Button", Color("#788396"))
	_theme.set_color("font_outline_color", "Button", Color("#090c16"))
	_theme.set_constant("outline_size", "Button", 4)
	for key in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_theme.set_stylebox(key, "Button", StyleBoxEmpty.new())
	var focus_line := CAPTION_THEME.get_stylebox("focus", "Button").duplicate() as StyleBoxFlat
	focus_line.border_width_bottom = 2
	_theme.set_stylebox("focus", "Button", focus_line)
	for key in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		_theme.set_color(key, "Button", GOLD)

	_menu = VBoxContainer.new()
	ui.add_child(_menu)
	_menu.set_anchor_and_offset(SIDE_LEFT, 0.075, 0, true)
	_menu.set_anchor_and_offset(SIDE_TOP, 0.20, 0, true)
	_menu.add_theme_constant_override("separation", 19)
	var heading := VBoxContainer.new()
	heading.add_theme_constant_override("separation", 0)
	_menu.add_child(heading)
	_heading = _label(heading, "", 66)
	_heading.add_theme_constant_override("line_spacing", -9)
	_year = _label(heading, "1919", 66)
	_subtitle = _label(heading, "", 26)
	_heading.add_theme_color_override("font_color", Color("#f4e6cf"))
	_year.add_theme_color_override("font_color", Color("#f4e6cf"))
	_subtitle.add_theme_color_override("font_color", Color("#e1c7a4"))
	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 0)
	_menu.add_child(_options)
	var expedition_actions := HBoxContainer.new()
	expedition_actions.add_theme_constant_override("separation", 24)
	_options.add_child(expedition_actions)
	_begin = _action(expedition_actions, _new_game, 30)
	_begin.name = "Begin"
	_begin.owner = self
	_begin.unique_name_in_owner = true
	_continue = _action(expedition_actions, _continue_game, 30)
	_continue.name = "Continue"
	_continue.owner = self
	_continue.unique_name_in_owner = true
	_select = _action(_options, _show_picker.bind(true), 25)
	_begin.focus_neighbor_right = _continue.get_path()
	_continue.focus_neighbor_left = _begin.get_path()
	_begin.focus_next = _select.get_path()
	_select.focus_previous = _begin.get_path()
	var languages := HBoxContainer.new()
	languages.add_theme_constant_override("separation", 14)
	_options.add_child(languages)
	_language = _label(languages, "", 23)
	for index in SaveState.LOCALES.size():
		var option := _action(languages, set_locale.bind(SaveState.LOCALES[index]), 23)
		option.text = LANGUAGE_NAMES[index]
		_language_buttons.append(option)
	_motion = _action(_options, func() -> void: set_reduced_motion(not state.reduced_motion), 23)
	_begin.focus_neighbor_bottom = _select.get_path()
	_continue.focus_neighbor_bottom = _select.get_path()
	_select.focus_neighbor_top = _begin.get_path()
	_select.focus_neighbor_bottom = _language_buttons[0].get_path()
	for option in _language_buttons:
		option.focus_neighbor_top = _select.get_path()
		option.focus_neighbor_bottom = _motion.get_path()
	_motion.focus_neighbor_top = _language_buttons[0].get_path()
	_motion.focus_next = _continue.get_path()
	_continue.focus_previous = _motion.get_path()
	_continue.focus_next = _begin.get_path()
	for row: Control in _options.get_children():
		# 56 canvas pixels are 67.2 pixels in the 1920×1080 title.
		row.custom_minimum_size.y = 56
	for line in [_heading, _year, _subtitle, _begin, _continue, _select, _language, _motion] + _language_buttons:
		GameSettings.track_font(line, line.get_theme_font_size("font_size"))
	_picker = VBoxContainer.new()
	_picker.add_theme_constant_override("separation", 12)
	_menu.add_child(_picker)
	for index in acts.size():
		_act_buttons.append(_action(_picker, enter_act.bind(index), 25))
	_back = _action(_picker, _show_picker.bind(false), 23)
	_picker.hide()

	_act_actions = HBoxContainer.new()
	# Start traversal here and leave confirm available to the scene.
	_act_actions.focus_mode = Control.FOCUS_ALL
	_act_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_act_actions.alignment = BoxContainer.ALIGNMENT_END
	_act_actions.add_theme_constant_override("separation", 24)
	ui.add_child(_act_actions)
	_act_actions.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_act_actions.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_act_actions.position -= Vector2(38, -30)
	var slide_hint := HBoxContainer.new()
	slide_hint.add_theme_constant_override("separation", 12)
	_act_actions.add_child(slide_hint)
	_slide_number = _label(slide_hint, "", 19)
	_slide_prompt = _label(slide_hint, "", 19)
	slide_hint.hide()
	_act_title = _action(_act_actions, show_title, 19)
	_act_journal = _action(_act_actions, _read_coda_journal, 19)
	_act_journal.name = "FieldJournal"
	_act_journal.hide()
	_act_next = _action(_act_actions, advance.bind(true), 19)
	_act_journal.focus_neighbor_right = _act_next.get_path()
	_act_actions.focus_next = _act_title.get_path()
	_act_actions.focus_neighbor_right = _act_title.get_path()
	_act_actions.focus_neighbor_bottom = _act_title.get_path()
	# Directional focus search skips ancestors, including the act control.
	_act_title.focus_neighbor_left = _act_actions.get_path()
	_act_title.focus_neighbor_top = _act_actions.get_path()
	_act_actions.draw.connect(func() -> void:
		if _act_actions.has_focus():
			_act_actions.draw_style_box(focus_line, Rect2(Vector2(0, 5), _act_actions.size)))
	_act_actions.focus_entered.connect(func() -> void:
		slide_hint.visible = current_act == 2 and active_scene.can_toggle_dark_slide()
		if slide_hint.visible:
			_refresh_slide_number()
		_act_actions.queue_redraw())
	_act_actions.focus_exited.connect(func() -> void:
		slide_hint.hide()
		_act_actions.queue_redraw())
	_act_actions.gui_input.connect(_act_input)
	_act_actions.hide()

	_coda = _label(ui, "", 24)
	_coda.name = "Coda"
	_coda.owner = self
	_coda.unique_name_in_owner = true
	_coda.set_anchor_and_offset(SIDE_RIGHT, 0.39, 0.0)
	_coda.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -CODA_INSET)
	_coda.set_anchor_and_offset(SIDE_TOP, 0.72, 0.0)
	_coda.offset_left = CODA_INSET
	_coda.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_coda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coda.add_theme_color_override("font_shadow_color", Color("#080b12"))
	_coda.add_theme_constant_override("shadow_offset_x", 2)
	_coda.add_theme_constant_override("shadow_offset_y", 2)
	GameSettings.track_font(_coda, 24)
	_coda.hide()

	_card = ColorRect.new()
	_card.name = "PreviewCard"
	_card.color = Color("#080b12")
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_card)
	_card.owner = self
	_card.unique_name_in_owner = true
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card_lines := VBoxContainer.new()
	card_lines.add_theme_constant_override("separation", 14)
	centre.add_child(card_lines)
	_card_title = _label(card_lines, "", 40, HORIZONTAL_ALIGNMENT_CENTER)
	_coordinates = _label(card_lines, "", 21, HORIZONTAL_ALIGNMENT_CENTER)
	_coordinates.add_theme_color_override("font_color", SILVER)
	_preview_note = _label(card_lines, "", 23, HORIZONTAL_ALIGNMENT_CENTER)
	_preview_note.add_theme_color_override("font_color", SILVER)
	_preview_actions = HBoxContainer.new()
	_preview_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_preview_actions.add_theme_constant_override("separation", 32)
	card_lines.add_child(_preview_actions)
	_preview_title = _action(_preview_actions, show_title, 23)
	_preview_next = _action(_preview_actions, advance, 26)
	_card.hide()

	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_pause_menu = VBoxContainer.new()
	_pause_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_pause_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pause_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pause_menu.add_theme_constant_override("separation", 16)
	ui.add_child(_pause_menu)
	_pause_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_resume = _action(_pause_menu, _resume_act, 30)
	_resume.name = "PauseResume"
	_settings = _action(_pause_menu, _open_settings, 30)
	_resume.focus_neighbor_bottom = _settings.get_path()
	_settings.focus_neighbor_top = _resume.get_path()
	for button in [_resume, _settings]:
		button.custom_minimum_size.y = 48
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		GameSettings.track_font(button, 30)
	_pause_menu.hide()


func _set_slide_available(available: bool) -> void:
	if not available and _act_actions.has_focus():
		_act_title.grab_focus()
	_act_actions.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	if available and _act_title.has_focus():
		_act_actions.grab_focus()


func _act_input(event: InputEvent) -> void:
	if phase == Phase.ACT and current_act == 2 and event.is_action_pressed("ui_accept"):
		active_scene.toggle_dark_slide()
		if _slide_number.is_visible_in_tree():
			_refresh_slide_number()
		_act_actions.accept_event()


func _refresh_slide_number() -> void:
	_slide_number.text = "%s %d ·" % [JournalCopy.LABELS[state.locale][1], active_scene.active_plate_number()]


func _action(parent: Control, handler: Callable, size: int) -> Button:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", size)
	button.pressed.connect(handler)
	parent.add_child(button)
	return button


func _label(parent: Control, words: String, size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)
	return label
