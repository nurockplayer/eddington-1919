extends Control

signal replay_requested(same_sky: bool)
signal notes_requested
signal title_requested
signal epilogue_reached

const Actions := preload("res://scripts/v2/input_actions.gd")
const Engraving := preload("res://scripts/v2/darkroom_engraving.gd")
const P := preload("res://scripts/v2/theme_palette.gd")
const StageView := preload("res://scripts/v2/stage_view.gd")
const ScriptZH := preload("res://scripts/v2/story_script_zh.gd")
const Sim := preload("res://scripts/eclipse_sim.gd")
const Plate := preload("res://scripts/plate_render.gd")
const Judgment := preload("res://scripts/judgment.gd")
const DevelopShader := preload("res://shaders/v2/plate_develop.gdshader")
const BENCH := "res://assets/art/stages/darkroom_bench.jpg"
const TRAY_ART := "res://assets/art/stages/darkroom_tray.jpg"
# The full engraving is pinned to the viewport. Plate and hit area use 256 × 144 design coordinates.
const TRAY_CLOSEUP := Rect2(0, 0, 1672, 941)
const TRAY_LAYOUT := Vector2(256, 144)
const PLATE_ORIGIN := Vector2(13, 63)
const PLATE_RIGHT := Vector2(143, -12)
const PLATE_DOWN := Vector2(78, 52)
const TRAY_BASIN := [Vector2(8, 47), Vector2(152, 34), Vector2(246, 84), Vector2(87, 100)]

const PREDICTIONS := [0.0, Sim.HALF, Sim.EINSTEIN]
const PREDICTION_LABEL_WIDTHS := [74, 74, 116]
const HOLDER_CLEARANCE := Engraving.HOLDER_RIM + Engraving.HOLDER_SHADOW + 4.0
const AXIS_END := 2.6
const REFERENCE_INK := Color("#274451")
const MICROMETER_INK := Color("#6d331c")
const LOUPE_TICKS := ["0″", "0.87″", "1.75″", "2.6″"]
const LOUPE_MARGIN := 14.0
const LOUPE_SECONDS := 1.2
const DIAL_REPEAT_DELAY := 0.25
const DIAL_REPEAT_INTERVAL := 0.03
const TELEGRAM_MORSE := {
	"confirmed": ". .. -. ... - . .. -.",
	"hopeful": ".... --- .--. . ..-. ..- .-..",
	"undecided": "..- -. -.-. .-.. . .- .-.",
	"none": "-.-. .-.. --- ..- -..",
}

enum Stage { DEVELOP, MEASURE, TELEGRAPH, EPILOGUE }

var _sim
var _dialogue
var _audio
var _bet: int
var _kit_page: int
var _backdrop: V2StageView
var _page: Control
var _phase_focus: Control
var _prompt: Label
var _prompt_gamepad := false
var _stage := Stage.DEVELOP
var _locked := true
var _prints: Dictionary = {}

var _develop_index := 0
var _developer: ShaderMaterial
var _tray: Node2D
var _tray_print: TextureRect
var _develop_label: Label
var _agitate: Button
var _next_plate: Button
var _shortcut: Button
var _agitate_held := false
var _motion_time := 0.0
var _progress := 0.0
var _energy := 0.0
var _phase := 0.0
var _slosh_wait := 0.0

var _selected := 0
var _oxford: Texture2D
var _viewer: Control
var _plate_view: Label
var _chart: Control
var _summary: Label
var _reading_note: Label
var _contemplation: CenterContainer
var _plate_notes: Label
var _select_buttons: Array[Button] = []
var _statuses: Array[Label] = []
var _inclusions: Array[CheckBox] = []
var _blink: Button
var _zoom: Button
var _dial: HSlider
var _dial_label: Label
var _dial_hold_action := &""
var _dial_repeat := 0.0
var _blink_spoken := false
var _blink_from := -1
var _loupe_plate := -1
var _loupe: Panel
var _loupe_legend: Label
var _loupe_negatives: Array[Panel] = []
var _loupe_ticks: Array[Label] = []
var _loupe_overflow: Label
var _loupe_progress := 1.0
var _blank_blink_spoken := false
var _exclusion_spoken := false
var _plot_anim := 1.0
var _plot_tween: Tween
var _last_recorded_plate := -1

var _telegram: Dictionary
var _reason_id: String
var _send: Button
var _english_wire: Label
var _tape: Control
var _tape_text: Label
var _london_folios: HBoxContainer
var _open_folio: PanelContainer
var _folio_opener: Button


func _ready() -> void:
	_backdrop = StageView.new()
	add_child(_backdrop)
	_backdrop.set_hotspots_interactive(false)


func start_act(p_sim, p_dialogue: Node, p_audio: Node, p_bet_1917: int = -1, p_kit_page: int = 2) -> void:
	_sim = p_sim
	_dialogue = p_dialogue
	_audio = p_audio
	_bet = p_bet_1917
	_kit_page = p_kit_page
	_prints.clear()
	_blink_spoken = false
	_blink_from = -1
	_loupe_plate = -1
	_blank_blink_spoken = false
	_exclusion_spoken = false
	_backdrop.set_atmosphere(0.55, Color(0.18, 0.03, 0.025, 0.56), Vector2(0.28, 0.35), Color(0.95, 0.32, 0.22), 0.55, 0.08)
	_audio.set_mood("darkroom")
	if _sim.plates.is_empty():
		_show_telegraph()
	else:
		_show_develop()
	_narrate(ScriptZH.act3_darkroom_intro(_sim.plates.size(), not _sim.gaps.is_empty(), _bet))


func _open_page(stage: Stage) -> void:
	if _plot_tween:
		_plot_tween.kill()
		_plot_tween = null
	if is_instance_valid(_page):
		remove_child(_page)
		_page.queue_free()
	_stage = stage
	_phase_focus = null
	_prompt = null
	if stage == Stage.DEVELOP:
		_backdrop.set_stage_texture(TRAY_ART, TRAY_CLOSEUP)
	elif stage == Stage.MEASURE or stage == Stage.TELEGRAPH:
		_backdrop.set_stage_texture(BENCH)
	_page = Control.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_page)


func _set_locked(locked: bool) -> void:
	_locked = locked
	if locked:
		_dial_hold_action = &""
	var focused := get_viewport().gui_get_focus_owner()
	if locked and focused != null and _page.is_ancestor_of(focused):
		_phase_focus = focused
		focused.release_focus()
	_page.process_mode = Node.PROCESS_MODE_DISABLED if locked else Node.PROCESS_MODE_INHERIT
	if not locked and _phase_focus != null:
		_phase_focus.grab_focus()


func _focus_phase(control: Control) -> void:
	_phase_focus = control
	if not _locked:
		control.grab_focus()


func _narrate(lines: Array, next: Callable = Callable()) -> void:
	_set_locked(true)
	_dialogue.finished.connect(func(_answers):
		_set_locked(false)
		if next.is_valid():
			next.call()
	, CONNECT_ONE_SHOT)
	_dialogue.play(lines)


func _box(parent: Control, gap := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	parent.add_child(v)
	return v


func _folio(parent: Control, paper := P.PAPER, border := P.BRASS_DARK, pad := 16) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", P.panel_box(paper, border, 2, pad, pad, 4, 6))
	parent.add_child(panel)
	return _box(panel)


func _button(parent: Control, title: String, action: Callable, style := "paper", px := 18) -> Button:
	var b := P.make_button(title, style, px, Vector2(0, 38))
	parent.add_child(b)
	if action.is_valid():
		b.pressed.connect(action)
	return b


func _centered() -> CenterContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.add_child(center)
	return center


func _print(index: int) -> Texture2D:
	if not _prints.has(index):
		_prints[index] = Plate.render(_sim, _sim.plates[index])
	return _prints[index]


func _show_develop() -> void:
	_open_page(Stage.DEVELOP)
	_tray = Node2D.new()
	_page.add_child(_tray)
	_tray_print = TextureRect.new()
	_tray_print.size = Vector2.ONE * Plate.SIZE
	_tray_print.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tray_print.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_developer = ShaderMaterial.new()
	_developer.shader = DevelopShader
	_tray_print.material = _developer
	_tray.add_child(_tray_print)
	_page.resized.connect(_position_tray)
	_position_tray()

	var footer := CenterContainer.new()
	_page.add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -146
	footer.offset_bottom = -8
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var controls := _folio(footer, P.SAFELIGHT_BG, P.SAFELIGHT_RED, 8)
	controls.add_theme_constant_override("separation", 4)
	controls.add_child(P.make_label("v2.darkroom.develop.title", 24, P.SAFELIGHT_TXT, true, HORIZONTAL_ALIGNMENT_CENTER))
	_develop_label = P.make_label("", 16, P.SAFELIGHT_TXT, false, HORIZONTAL_ALIGNMENT_CENTER)
	controls.add_child(_develop_label)
	_prompt = P.make_label("", 15, P.SAFELIGHT_TXT, false, HORIZONTAL_ALIGNMENT_CENTER)
	P.bind_caption(_prompt, P.sans_font, func(): return L.t(
		"v2.darkroom.develop.pad" if Actions.gamepad else "v2.darkroom.develop.keys"))
	controls.add_child(_prompt)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 8)
	controls.add_child(buttons)
	_agitate = _button(buttons, "v2.darkroom.develop.agitate", Callable(), "safelight")
	_agitate.button_down.connect(func(): _agitate_held = true)
	_agitate.button_up.connect(func(): _agitate_held = false)
	_next_plate = _button(buttons, "", _advance_plate, "safelight")
	_shortcut = _button(controls, "v2.darkroom.develop.skip", _skip_develop, "safelight", 15)
	_shortcut.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_develop_index = 0
	P.bind_caption(_develop_label, P.sans_font, _tray_caption)
	P.bind_caption(_next_plate, P.serif_font, func():
		return L.t("v2.darkroom.develop.next" if _develop_index + 1 < _sim.plates.size() else "v2.darkroom.develop.finish"))
	_load_tray()
	_focus_phase(_agitate)


func _position_tray() -> void:
	var scale := _page.size / TRAY_LAYOUT
	_tray.transform = Transform2D(PLATE_RIGHT * scale / Plate.SIZE, PLATE_DOWN * scale / Plate.SIZE,
		PLATE_ORIGIN * scale)


func _load_tray() -> void:
	_tray_print.texture = _print(_develop_index)
	_developer.set_shader_parameter("plate_fog", _sim.plates[_develop_index].fog)
	_progress = 0.0
	_energy = 0.0
	_phase = 0.0
	_slosh_wait = 0.0
	_motion_time = 0.0
	_agitate_held = false
	_update_developer()
	P.refresh_caption(_develop_label)
	_agitate.disabled = false
	P.refresh_caption(_next_plate)
	_next_plate.disabled = true


func _process(delta: float) -> void:
	if _prompt_gamepad != Actions.gamepad:
		_prompt_gamepad = Actions.gamepad
		if _prompt != null:
			P.refresh_caption(_prompt)
	if _stage == Stage.MEASURE and not _locked:
		_repeat_dial(delta)
	if _stage != Stage.DEVELOP or _locked:
		return
	var moving := _agitate_held or _motion_time > 0.0 or Input.is_action_pressed(Actions.DR_AGITATE)
	_motion_time = maxf(0.0, _motion_time - delta)
	moving = moving and _progress < 1.0
	_energy = move_toward(_energy, 1.0 if moving else 0.0, delta * 4.0)
	_phase += delta * _energy
	if moving:
		_slosh_wait -= delta
		if _slosh_wait <= 0.0:
			_audio.play_sfx("slosh")
			_slosh_wait = 0.62
		_progress = minf(1.0, _progress + delta / 2.2)
		if _progress >= 1.0:
			_audio.play_sfx("settle")
			_describe_tray_plate()
			_next_plate.disabled = false
			if _agitate.has_focus() or (_develop_index + 1 == _sim.plates.size() and _shortcut.has_focus()):
				_next_plate.grab_focus()
			_agitate.disabled = true
			if _develop_index + 1 == _sim.plates.size():
				_shortcut.hide()
	_update_developer()


func _update_developer() -> void:
	_developer.set_shader_parameter("develop_progress", _progress)
	_developer.set_shader_parameter("slosh_energy", _energy)
	_developer.set_shader_parameter("slosh_phase", _phase)


func _advance_plate() -> void:
	if _develop_index + 1 == _sim.plates.size():
		_finish_develop()
	else:
		_develop_index += 1
		_load_tray()
		_focus_phase(_agitate)


func _skip_develop() -> void:
	if _progress < 1.0 or _develop_index + 1 < _sim.plates.size():
		_progress = 1.0
		_energy = 0.0
		_update_developer()
		_audio.play_sfx("settle")
	_describe_tray_plate()
	_finish_develop()


func _describe_tray_plate() -> void:
	P.refresh_caption(_develop_label)


func _tray_caption() -> String:
	if _progress >= 1.0:
		return _plate_description(_sim.plates[_develop_index]).replace("\n", " · ")
	return L.t("v2.darkroom.develop.progress") % [_develop_index + 1, _sim.plates.size()]


func _plate_description(p: Dictionary) -> String:
	var glass := L.t("v2.darkroom.plates.veiled") if p.fog >= 0.25 else L.t("v2.darkroom.plates.clear")
	var streaked: bool = p.stars > 0 and (p.trail >= 0.2 or p.get("drive_trail", 0.0) > 0.0)
	var stars := L.t("v2.darkroom.plates.streaked") if streaked else L.t("v2.darkroom.plates.no_streaks")
	return L.t("v2.darkroom.plates.note") % [p.stars, glass, stars]


func _finish_develop() -> void:
	_shortcut.hide()
	var usable: int = _sim.plates.filter(func(p): return p.usable).size()
	_narrate(ScriptZH.act3_after_develop(usable, _bet), _show_measure if usable > 0 else _show_telegraph)


func _show_measure() -> void:
	_open_page(Stage.MEASURE)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8 if side in ["top", "bottom"] else 16)
	_page.add_child(margin)
	var desk := _folio(margin, Color.TRANSPARENT, Color.TRANSPARENT, 12)
	desk.add_theme_constant_override("separation", 5)
	desk.draw.connect(Engraving.bench.bind(desk))
	var title := P.make_label("v2.darkroom.measure.title", 27, P.PAPER)
	desk.add_child(title)
	desk.add_child(P.make_label("v2.darkroom.measure.purpose", 16, P.PAPER, false))
	desk.add_child(P.make_label("v2.darkroom.measure.steps", 16, P.PAPER, false))
	_prompt = P.make_label("", 15, P.PAPER, false)
	P.bind_caption(_prompt, P.sans_font, func(): return L.t(
		"v2.darkroom.measure.pad" if Actions.gamepad else "v2.darkroom.measure.keys"))
	desk.add_child(_prompt)
	desk.add_child(P.make_divider(Engraving.METAL_LIGHT))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desk.add_child(columns)
	_selected = 0
	_build_plate_list(columns)
	_build_viewer(columns)
	_build_chart(columns)
	# Left and right turn the dial, so Up and Down reach every desk control.
	var focus_order: Array[Control] = []
	for control: Control in columns.find_children("*", "Control", true, false):
		if control.focus_mode == FOCUS_ALL and not (control is BaseButton and control.disabled):
			focus_order.append(control)
	for i in focus_order.size():
		var control := focus_order[i]
		control.focus_neighbor_top = control.get_path_to(focus_order[i - 1])
		control.focus_neighbor_bottom = control.get_path_to(focus_order[(i + 1) % focus_order.size()])
	_select_plate(_selected)
	_focus_phase(_dial)


func _build_plate_list(columns: HBoxContainer) -> void:
	var left := _box(columns)
	left.custom_minimum_size.x = 330
	left.draw.connect(Engraving.plate_envelope.bind(left))
	left.add_child(P.make_label("v2.darkroom.plates.title", 21))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	left.add_child(scroll)
	var cards := _box(scroll, 6)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var group := ButtonGroup.new()
	_select_buttons.clear()
	_statuses.clear()
	_inclusions.clear()
	for i in _sim.plates.size():
		var p: Dictionary = _sim.plates[i]
		var card := _folio(cards, P.PAPER_CARD, P.PAPER_DARK, 6)
		card.get_parent().add_theme_stylebox_override("panel", P.panel_box(P.PAPER_CARD, Engraving.METAL_SHADE, 1, 6, 6, 0, 2))
		var pick := _button(card, "", _select_plate.bind(i), "compact", 16)
		P.bind_caption(pick, P.sans_font, func(): return L.t("v2.darkroom.plates.exposure") % [p.number, p.duration])
		Engraving.face(pick)
		pick.toggle_mode = true
		pick.button_group = group
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.icon = _print(i)
		pick.add_theme_constant_override("icon_max_width", 44)
		_select_buttons.append(pick)
		var detail := HFlowContainer.new()
		card.add_child(detail)
		var status := P.make_label("", 14, P.INK_SOFT, false)
		P.bind_caption(status, P.sans_font, func():
			return L.t("v2.darkroom.plates.measured" if p.read else "v2.darkroom.plates.unmeasured"))
		status.autowrap_mode = TextServer.AUTOWRAP_OFF
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail.add_child(status)
		_statuses.append(status)
		var include := CheckBox.new()
		include.text = "v2.darkroom.plates.include"
		P.style_button(include, "compact", 14)
		P.bind_caption(include, P.sans_font)
		include.disabled = not p.usable
		include.button_pressed = p.included
		include.toggled.connect(_include_plate.bind(i))
		detail.add_child(include)
		_inclusions.append(include)
	left.add_child(P.make_divider())
	var notes := _button(left, "v2.darkroom.plates.notes", Callable(), "compact", 16)
	Engraving.face(notes)
	notes.toggle_mode = true
	_plate_notes = P.make_label("", 15, P.INK_SOFT, false)
	P.bind_caption(_plate_notes, P.sans_font, func(): return _plate_description(_sim.plates[_selected]))
	_plate_notes.hide()
	left.add_child(_plate_notes)
	notes.toggled.connect(_plate_notes.set_visible)
	_reading_note = P.make_label("", 15, P.INK, false)
	_reading_note.name = "ReadingNote"
	P.bind_caption(_reading_note, P.sans_font, _reading_caption)
	left.add_child(_reading_note)


func _build_viewer(columns: HBoxContainer) -> void:
	var middle := _box(columns, 5)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_oxford = Plate.render(_sim, null)
	_viewer = Control.new()
	_viewer.custom_minimum_size = Vector2(360, 320)
	_viewer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_viewer.draw.connect(_draw_viewer)
	_viewer.resized.connect(_viewer.queue_redraw)
	middle.add_child(_viewer)
	_plate_view = P.make_label("", 15, P.PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	_plate_view.autowrap_mode = TextServer.AUTOWRAP_OFF
	middle.add_child(_plate_view)
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_theme_constant_override("separation", 8)
	middle.add_child(tools)
	_blink = _button(tools, "", Callable(), "compact")
	Engraving.face(_blink)
	_blink.toggle_mode = true
	P.bind_caption(_blink, P.sans_font, func():
		return L.t("v2.darkroom.viewer.oxford" if _blink.button_pressed else "v2.darkroom.viewer.blink"))
	P.bind_caption(_plate_view, P.sans_font, func():
		return L.t("v2.darkroom.viewer.showing_oxford" if _blink.button_pressed else "v2.darkroom.viewer.showing_eclipse"))
	_blink.toggled.connect(func(oxford: bool):
		P.refresh_caption(_blink)
		P.refresh_caption(_plate_view)
		_audio.play_sfx("blink")
		_viewer.queue_redraw()
		if oxford:
			_blink_from = _selected
			return
		if _loupe_plate < 0 and _blink_from == _selected and _sim.plates[_selected].usable:
			_show_displacement_loupe()
		_blink_from = -1
		if _blink_spoken:
			return
		if _sim.plates[_selected].stars > 0:
			_blink_spoken = true
			_narrate(ScriptZH.act3_first_blink(_bet))
		elif not _blank_blink_spoken:
			_blank_blink_spoken = true
			_narrate([{"s": ScriptZH.E, "t": "v2.story.darkroom.blink.blank"}])
	)
	_zoom = _button(tools, "v2.darkroom.viewer.zoom", Callable(), "compact")
	Engraving.face(_zoom)
	_zoom.toggle_mode = true
	_zoom.toggled.connect(func(_on: bool): _viewer.queue_redraw())

	var dial_row := HBoxContainer.new()
	dial_row.add_theme_constant_override("separation", 10)
	middle.add_child(dial_row)
	_dial_label = P.make_label("", 16, P.PAPER, false)
	_dial_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_dial_label.custom_minimum_size.x = 132
	dial_row.add_child(_dial_label)
	_dial = HSlider.new()
	_dial.focus_mode = FOCUS_ALL
	_dial.min_value = -0.5
	_dial.max_value = 3.0
	_dial.step = 0.02
	_dial.custom_minimum_size.y = 30
	_dial.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Engraving.vernier(_dial)
	_dial.value_changed.connect(func(_value: float):
		_audio.play_sfx("brass_tick")
		_update_dial()
	)
	dial_row.add_child(_dial)
	P.bind_caption(_dial_label, P.sans_font, func(): return L.t("v2.darkroom.viewer.dial") % _dial.value)
	Engraving.face(_button(middle, "v2.darkroom.viewer.record", _record_reading, "brass"))


func _select_plate(index: int) -> void:
	if index != _selected:
		_blink_from = -1
	_selected = index
	if _loupe_plate >= 0:
		_loupe.visible = _selected == _loupe_plate
		_loupe_legend.visible = _loupe.visible
	_select_buttons[index].set_pressed_no_signal(true)
	var p: Dictionary = _sim.plates[index]
	_dial.set_value_no_signal(_sim.reading_value(p) if p.read else 0.0)
	P.refresh_caption(_plate_notes)
	P.refresh_caption(_reading_note)
	_reading_note.visible = p.read
	_update_dial()


func _update_dial() -> void:
	_dial.queue_redraw()
	P.refresh_caption(_dial_label)
	_viewer.queue_redraw()


func _record_reading() -> void:
	var p: Dictionary = _sim.plates[_selected]
	p.reading = _sim.reading_for_value(_dial.value)
	p.read = true
	if p.usable:
		p.included = true
		_inclusions[_selected].set_pressed_no_signal(true)
	P.refresh_caption(_statuses[_selected])
	_audio.play_sfx("settle", -6.0, 1.08)
	_last_recorded_plate = p.number
	if _plot_tween:
		_plot_tween.kill()
	_plot_anim = 1.0 if GameSettings.reduced_motion else 0.0
	if not GameSettings.reduced_motion:
		_plot_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_plot_tween.tween_method(_set_plot_anim, 0.0, 1.0, 0.85)
	_refresh_chart()


func _set_plot_anim(progress: float) -> void:
	_plot_anim = progress
	_chart.queue_redraw()


func _include_plate(included: bool, index: int) -> void:
	_sim.plates[index].included = included
	_refresh_chart()
	if not included and not _exclusion_spoken:
		_exclusion_spoken = true
		_narrate(ScriptZH.act3_plate_excluded(_bet))


func _input(event: InputEvent) -> void:
	Actions.track_family(event)
	if _locked:
		return
	if _stage == Stage.EPILOGUE and _open_folio:
		if event.is_action_pressed(Actions.CANCEL):
			_close_london_folio()
			get_viewport().set_input_as_handled()
			return
		var down := event.is_action_pressed("ui_down", true)
		if down or event.is_action_pressed("ui_up", true):
			var scroll := _open_folio.get_child(0) as ScrollContainer
			scroll.scroll_vertical += 40 if down else -40
			get_viewport().set_input_as_handled()
			return
	if _stage == Stage.DEVELOP and event is InputEventMouseMotion:
		var motion := _page.make_input_local(event) as InputEventMouseMotion
		var point := motion.position / _page.size * TRAY_LAYOUT
		if absf(event.relative.x) >= 1.0 and Geometry2D.is_point_in_polygon(point, PackedVector2Array(TRAY_BASIN)):
			_motion_time = 0.18
	if _stage != Stage.MEASURE:
		return
	if _dial_hold_action != &"" and event.is_action_released(_dial_hold_action):
		_dial_hold_action = &""
	var dial_action := &""
	if event.is_action_pressed(Actions.DR_DIAL_LEFT, true, true):
		dial_action = Actions.DR_DIAL_LEFT
	elif event.is_action_pressed(Actions.DR_DIAL_RIGHT, true, true):
		dial_action = Actions.DR_DIAL_RIGHT
	if dial_action != &"":
		if not Actions.gamepad or _dial_hold_action != dial_action:
			_dial.value += _dial.step * (-1.0 if dial_action == Actions.DR_DIAL_LEFT else 1.0)
			if Actions.gamepad:
				_dial_hold_action = dial_action
				_dial_repeat = DIAL_REPEAT_DELAY
	elif event.is_action_pressed(Actions.DR_BLINK):
		_blink.button_pressed = not _blink.button_pressed
	elif event.is_action_pressed(Actions.DR_ZOOM):
		_zoom.button_pressed = not _zoom.button_pressed
	else:
		return
	get_viewport().set_input_as_handled()


func _repeat_dial(delta: float) -> void:
	if _dial_hold_action == &"":
		return
	if not Input.is_action_pressed(_dial_hold_action):
		_dial_hold_action = &""
		return
	_dial_repeat -= delta
	if _dial_repeat <= 0.0:
		var steps := 1 + floori(-_dial_repeat / DIAL_REPEAT_INTERVAL)
		_dial_repeat += steps * DIAL_REPEAT_INTERVAL
		_dial.value += steps * _dial.step * (-1.0 if _dial_hold_action == Actions.DR_DIAL_LEFT else 1.0)


func _plate_square() -> Rect2:
	var side := minf(420.0, minf(_viewer.size.x, _viewer.size.y) - 2.0 * HOLDER_CLEARANCE)
	return Rect2((_viewer.size - Vector2.ONE * side) * 0.5, Vector2.ONE * side)


func _show_displacement_loupe() -> void:
	_loupe_plate = _selected
	_loupe = Panel.new()
	_loupe.name = "DisplacementLoupe"
	_loupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loupe.add_theme_stylebox_override("panel", P.panel_box(P.PAPER, P.BRASS_DARK, 2, 0, 0, 3, 0))
	var plates := _plate_notes.get_parent() as VBoxContainer
	_loupe_legend = P.make_label("", 15, P.INK, false, HORIZONTAL_ALIGNMENT_CENTER)
	_loupe_legend.name = "LoupeLegend"
	P.bind_caption(_loupe_legend, P.sans_font, func():
		return L.t("v2.darkroom.viewer.legend") % _sim.plates[_loupe_plate].number)
	plates.add_child(_loupe_legend)
	plates.add_child(_loupe)
	var caption := P.make_label("v2.darkroom.viewer.displacement", 16, P.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	caption.offset_top = 9
	_loupe.add_child(caption)

	_loupe_negatives.clear()
	_loupe_ticks.clear()
	var reduced := GameSettings.reduced_motion
	for i in (2 if reduced else 1):
		var frame := Panel.new()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.clip_contents = true
		frame.add_theme_stylebox_override("panel", P.panel_box(P.PAPER_SOFT, P.BRASS_DARK, 1, 0, 0, 0, 0))
		_loupe.add_child(frame)
		frame.draw.connect(_draw_loupe_negative.bind(frame, i == 0 and reduced))
		_loupe_negatives.append(frame)
	for title in LOUPE_TICKS:
		var label := P.make_label(title, 15, P.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_loupe.add_child(label)
		_loupe_ticks.append(label)
	var values := _loupe_values()
	var entries := PackedStringArray()
	var roles := ["●", "|–", "–|"]
	for i in 3:
		var direction := _loupe_overflow_direction(values[i])
		if direction != 0:
			entries.append("%s %s %.2f″" % [roles[i], "←" if direction < 0 else "→", values[i]])
	_loupe.draw.connect(_draw_loupe_ruler)
	_loupe.custom_minimum_size = Vector2(330, 172 + 68 * (_loupe_negatives.size() - 1))
	if not entries.is_empty():
		_loupe_overflow = P.make_label("   ".join(entries), 14, P.BRASS_DARK, true, HORIZONTAL_ALIGNMENT_CENTER)
		_loupe_overflow.name = "LoupeOverflow"
		_loupe_overflow.autowrap_mode = TextServer.AUTOWRAP_OFF
		_loupe.add_child(_loupe_overflow)
		_loupe_overflow.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_loupe_overflow.offset_top = -28
		_loupe_overflow.offset_bottom = -4
		_loupe.custom_minimum_size.y += 46
	_loupe.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_loupe.size = _loupe.custom_minimum_size
	_layout_displacement_loupe()
	if reduced:
		_set_loupe_progress(1.0)
	else:
		_set_loupe_progress(0.0)
		_loupe.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP).tween_method(
			_set_loupe_progress, 0.0, 1.0, LOUPE_SECONDS)


func _layout_displacement_loupe() -> void:
	for i in _loupe_negatives.size():
		var frame := _loupe_negatives[i]
		frame.position = Vector2(LOUPE_MARGIN, 43 + i * 68)
		frame.size = Vector2(_loupe.size.x - 2.0 * LOUPE_MARGIN, 62)
	var values := PREDICTIONS + [AXIS_END]
	for i in _loupe_ticks.size():
		_loupe_ticks[i].size = Vector2(56, 26)
		_loupe_ticks[i].position = Vector2(_loupe_x(values[i]) - 28, _loupe_ruler_y() + 19)


func _loupe_x(value: float) -> float:
	var width := _loupe.size.x - 2.0 * LOUPE_MARGIN
	return LOUPE_MARGIN + width * lerpf(0.15, 0.9, value / AXIS_END)


func _set_loupe_progress(progress: float) -> void:
	_loupe_progress = progress
	if _loupe_overflow != null:
		_loupe_overflow.visible = progress >= 0.88
	_loupe.queue_redraw()
	for image in _loupe_negatives:
		image.queue_redraw()


func _loupe_star(frame: Control) -> Vector2:
	return Vector2(_loupe_marks().x - frame.position.x, frame.size.y * 0.5)


func _draw_loupe_negative(frame: Panel, oxford: bool) -> void:
	var ghost := Vector2(_loupe_x(0.0) - frame.position.x, frame.size.y * 0.5)
	frame.draw_arc(ghost, 9.5, 0.0, TAU, 32, Color(P.INK, 0.42), 1.5, true)
	if not oxford:
		var star := _loupe_star(frame)
		frame.draw_circle(star, 8.5, Color(P.INK, 0.25), true, -1.0, true)
		frame.draw_circle(star, 7.5, P.INK, true, -1.0, true)
		_draw_loupe_arrow(frame, star, _loupe_overflow_direction(_loupe_animated_values().x))


func _loupe_values() -> Vector3:
	var p: Dictionary = _sim.plates[_loupe_plate]
	return Vector3(p.value, p.value - p.sigma, p.value + p.sigma)


func _loupe_animated_values() -> Vector3:
	return _loupe_values() * smoothstep(0.12, 0.88, _loupe_progress)


func _loupe_marks() -> Vector3:
	var values := _loupe_animated_values().clamp(Vector3.ZERO, Vector3.ONE * AXIS_END)
	return Vector3(_loupe_x(values.x), _loupe_x(values.y), _loupe_x(values.z))


func _loupe_overflow_direction(value: float) -> int:
	return int(value > AXIS_END) - int(value < 0.0)


func _draw_loupe_arrow(canvas: Control, position: Vector2, direction: int) -> void:
	if direction != 0:
		var shoulder := position + Vector2(11 * direction, 0)
		var tip := position + Vector2(16 * direction, 0)
		canvas.draw_polyline(PackedVector2Array([shoulder - Vector2(0, 4), tip,
			shoulder + Vector2(0, 4)]), P.BRASS_DARK, 2.0, true)


func _loupe_ruler_y() -> float:
	return _loupe.size.y - (79.0 if _loupe_overflow != null else 51.0)


func _draw_loupe_ruler() -> void:
	var y := _loupe_ruler_y()
	_loupe.draw_line(Vector2(LOUPE_MARGIN, y), Vector2(_loupe.size.x - LOUPE_MARGIN, y), P.INK_SOFT, 1.0, true)
	var values := PREDICTIONS + [AXIS_END]
	for i in values.size():
		var x := _loupe_x(values[i])
		var wager := i == _bet
		var ink := P.BRASS_DARK if wager else P.INK_SOFT
		_loupe.draw_line(Vector2(x, y - 5), Vector2(x, y + 7), ink, 3.0 if wager else 1.0, true)
	var readings := _loupe_animated_values()
	var marks := _loupe_marks()
	var point := Vector2(marks.x, y - (18 if _loupe_overflow != null else 12))
	var lo := Vector2(marks.y, point.y)
	var hi := Vector2(marks.z, point.y)
	_loupe.draw_line(lo, hi, P.INK, 1.5, true)
	for i in [1, 2]:
		var end := Vector2(marks[i], point.y)
		var direction := _loupe_overflow_direction(readings[i])
		# Stagger overflowing caps so each remains visible when marks share an edge.
		var cap := end + Vector2(0, (i * 2 - 3) * 10 if direction != 0 else 0)
		_loupe.draw_line(Vector2(end.x, minf(end.y, cap.y - 4)),
			Vector2(end.x, maxf(end.y, cap.y + 4)), P.INK, 1.5, true)
		_draw_loupe_arrow(_loupe, cap, direction)
	_loupe.draw_circle(point, 4.0, P.INK, true, -1.0, true)
	_draw_loupe_arrow(_loupe, point, _loupe_overflow_direction(readings.x))


func _draw_viewer() -> void:
	var square := _plate_square()
	var side := square.size.x
	var plate_rect := Rect2(Vector2.ZERO, Vector2.ONE * Plate.SIZE)
	var offset: Vector2 = _sim.star_offsets[0]
	var radial := offset.normalized()
	var zero := plate_rect.get_center() + offset * Plate.SUN_PX
	var crop := plate_rect
	if _zoom.button_pressed:
		var zoom_size := plate_rect.size / 2.0
		var pan := (zero - zoom_size / 2.0).clamp(plate_rect.position, plate_rect.end - zoom_size)
		crop = Rect2(pan, zoom_size)
	var scale := side / crop.size.x
	Engraving.holder(_viewer, square)
	_viewer.draw_texture_rect_region(_oxford if _blink.button_pressed else _print(_selected), square, crop)

	var origin := square.position + (zero - crop.position) * scale
	var needle: Vector2 = origin + radial * _sim.reading_for_value(_dial.value) * scale
	var tangent := radial.orthogonal()
	_viewer.draw_dashed_line(origin - tangent * 31, origin + tangent * 31, REFERENCE_INK, 1.5, 4.0, true, true)
	for ink in [P.PAPER, MICROMETER_INK]:
		var width := 3.5 if ink == P.PAPER else 1.5
		_viewer.draw_line(needle - tangent * 22, needle - tangent * 3, ink, width, true)
		_viewer.draw_line(needle + tangent * 3, needle + tangent * 22, ink, width, true)
		_viewer.draw_line(needle - radial * 5, needle + radial * 5, ink, width, true)
	if _blink.button_pressed or _sim.plates[_selected].stars > 0:
		var star := origin
		if not _blink.button_pressed:
			star += radial * float(_sim.reading_for_value(_sim.plates[_selected].value)) * scale
		var tag := Rect2(star + Vector2(16, -10), Vector2(18, 20))
		_viewer.draw_rect(tag, P.PAPER)
		_viewer.draw_rect(tag, P.BRASS_DARK, false, 1.0)
		_viewer.draw_string(P.sans_font(), tag.position + Vector2(0, 15), "A",
			HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 14, P.INK)


func _build_chart(columns: HBoxContainer) -> void:
	var right := _box(columns, 3)
	right.custom_minimum_size.x = 340
	right.draw.connect(Engraving.graph_sheet.bind(right))
	right.add_child(P.make_label("v2.darkroom.chart.title", 21))
	if _bet >= 0 and _bet < PREDICTIONS.size():
		var wager := P.make_label("", 15, P.BRASS_DARK, false)
		P.bind_caption(wager, P.sans_font, func():
			return L.t("v2.darkroom.chart.bet_1917") % _prediction_names()[_bet])
		right.add_child(wager)
	right.add_child(P.make_divider())
	_chart = Control.new()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.draw.connect(_draw_chart)
	_chart.resized.connect(_chart.queue_redraw)
	right.add_child(_chart)
	_contemplation = CenterContainer.new()
	_contemplation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contemplation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chart.add_child(_contemplation)
	_folio(_contemplation, P.PAPER_SOFT).add_child(P.make_label("v2.darkroom.chart.contemplation", 19))
	_contemplation.hide()
	_summary = P.make_label("", 18, P.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	var bold := FontVariation.new()
	bold.variation_embolden = 0.45
	var summary_font := func():
		bold.base_font = P.serif_font()
		return bold
	P.bind_caption(_summary, summary_font, func():
		if _sim.combined().n == 0:
			var has_reading: bool = _sim.plates.any(func(p): return p.usable and p.read)
			return L.t("v2.darkroom.chart.no_selected" if has_reading else "v2.darkroom.chart.no_readings")
		return L.t("v2.darkroom.chart.summary") % [L.t("v2.darkroom.chart.combined"),
			_combined_text("")])
	right.add_child(_summary)
	Engraving.face(_button(right, "v2.darkroom.chart.lock", _lock_result, "primary"))
	_refresh_chart()


func _refresh_chart() -> void:
	P.refresh_caption(_reading_note)
	_reading_note.visible = _sim.plates[_selected].read
	P.refresh_caption(_summary)
	_chart.queue_redraw()


func _reading_caption() -> String:
	var plate: Dictionary = _sim.plates[_selected]
	if not plate.read:
		return ""
	var reading: Dictionary = _sim.measurement(plate)
	var value: float = reading.value
	var sigma: float = reading.sigma
	var near_newton := absf(value - Sim.HALF) <= sigma
	var near_einstein := absf(value - Sim.EINSTEIN) <= sigma
	var meaning := L.t("v2.darkroom.reading.outside")
	if not plate.usable or (near_newton and near_einstein) or (near_newton and absf(value) <= sigma):
		meaning = L.t("v2.darkroom.reading.uncertain")
	elif near_einstein:
		meaning = L.t("v2.darkroom.reading.einstein")
	elif near_newton:
		meaning = L.t("v2.darkroom.reading.newton")
	elif value > Sim.HALF and value < Sim.EINSTEIN:
		meaning = L.t("v2.darkroom.reading.between")
	return L.t("v2.darkroom.reading.note") % [plate.number, value, sigma, meaning]


func _chart_x(value: float) -> float:
	return lerpf(44.0, _chart.size.x - 22.0, clampf(value / AXIS_END, 0.0, 1.0))


## Text handed to the canvas, with numeric ticks and plate numbers kept verbatim.
func _chart_captions(readings: Array) -> Dictionary:
	return {
		"references": _prediction_names(),
		"ticks": ["0.0″", "0.87″", "1.75″", "2.6″"],
		"rows": readings.map(func(p): return "#%d" % p.number),
		"combined": L.t("v2.darkroom.chart.combined"),
	}


func _prediction_names() -> Array[String]:
	return [L.t("v2.ledger.no_bend"), L.t("v2.darkroom.chart.newton"), L.t("v2.darkroom.chart.einstein")]


func _chart_lanes(reading_count: int) -> Dictionary:
	var axis := _chart.size.y - 24.0
	var grid_top := 48.0
	var row_start := grid_top + 1.0
	var spacing := minf(31.0, (axis - 46.0 - row_start) / maxf(1.0, reading_count))
	var rows: Array[float] = []
	for i in reading_count:
		rows.append(row_start + spacing * (i + 0.5))
	return {"grid_top": grid_top, "names": [18.0, 36.0, 18.0], "axis": axis, "rows": rows,
		"combined_label": axis - 29.0, "combined_whisker": axis - 13.0, "combined_rise": 4.0}


func _draw_chart() -> void:
	var readings: Array = _sim.plates.filter(func(p): return p.read)
	var lanes := _chart_lanes(readings.size())
	var bottom: float = lanes.axis
	var top: float = lanes.grid_top
	var grid := Rect2(1, top, _chart.size.x - 2, bottom - top)
	_chart.draw_rect(grid, Color("#f6edda"))
	var ruling := Color(REFERENCE_INK, 0.20)
	for x in range(8, int(grid.end.x), 16):
		_chart.draw_line(Vector2(x, grid.position.y), Vector2(x, bottom), ruling, 1.0)
	for y in range(int(top), int(bottom), 16):
		_chart.draw_line(Vector2(grid.position.x, y), Vector2(grid.end.x, y), ruling, 1.0)
	_chart.draw_rect(grid, Color(REFERENCE_INK, 0.45), false, 1.0)
	var font := P.sans_font()
	var captions := _chart_captions(readings)
	for i in PREDICTIONS.size():
		var x := _chart_x(PREDICTIONS[i])
		var name_width: int = PREDICTION_LABEL_WIDTHS[i]
		_chart.draw_string(font, Vector2(x - name_width * 0.5, lanes.names[i]), captions.references[i],
			HORIZONTAL_ALIGNMENT_CENTER, name_width, 14, P.INK_MUTED)
		_chart.draw_string(font, Vector2(x - 37, bottom + 18), captions.ticks[i], HORIZONTAL_ALIGNMENT_CENTER, 74, 14, P.INK_MUTED)
		var is_bet := _bet == i
		_chart.draw_dashed_line(Vector2(x, top), Vector2(x, bottom), P.BRASS_DARK if is_bet else P.INK_MUTED, 1.6 if is_bet else 1.0, 4.0)
		if is_bet:
			var p := Vector2(x, top - 4.0)
			_chart.draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 4, p + Vector2.RIGHT * 4, p + Vector2.DOWN * 4, p + Vector2.LEFT * 4]), P.BRASS)
	_chart.draw_line(Vector2(_chart_x(0.0), bottom), Vector2(_chart_x(AXIS_END), bottom), P.INK_MUTED, 1.0, true)
	_chart.draw_string(font, Vector2(_chart_x(AXIS_END) - 32, bottom + 18), captions.ticks[3], HORIZONTAL_ALIGNMENT_RIGHT, 43, 14, P.INK_MUTED)

	for i in readings.size():
		var p: Dictionary = readings[i]
		var y: float = lanes.rows[i]
		var ink := P.INK_SOFT if p.included else Color(P.INK_MUTED, 0.48)
		_chart.draw_string(font, Vector2(3, y + 5), captions.rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
		var reading: Dictionary = _sim.measurement(p)
		var reveal := _plot_anim if p.number == _last_recorded_plate else 1.0
		if reveal < 1.0:
			var center := Vector2(_chart_x(reading.value), y)
			_chart.draw_arc(center, lerpf(4.0, 17.0, reveal), 0.0, TAU, 24, Color(P.BRASS_DARK, 1.0 - reveal), 1.5, true)
			ink.a *= reveal
		_draw_error_bar(reading.value, reading.sigma, y, ink, 1.5)
		_draw_chart_point(reading.value, y, ink, 3.1 * reveal)

	var total: Dictionary = _sim.combined()
	if total.n > 0:
		_chart.draw_string(font, Vector2(3, lanes.combined_label), captions.combined, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, P.INK)
		var y: float = lanes.combined_whisker - lanes.combined_rise * (1.0 - _plot_anim)
		var brass := Color(P.BRASS_DARK, _plot_anim)
		_draw_error_bar(total.value, total.sigma * 2.0, y, brass, 1.0)
		_draw_error_bar(total.value, total.sigma, y, brass, 4.0)
		_draw_chart_point(total.value, y, Color(P.INK, _plot_anim), 4.2)


func _draw_error_bar(value: float, sigma: float, y: float, ink: Color, width: float) -> void:
	var a := Vector2(_chart_x(value - sigma), y)
	var b := Vector2(_chart_x(value + sigma), y)
	_chart.draw_line(a, b, ink, width, true)
	if value - sigma >= 0.0 and value - sigma <= AXIS_END:
		_chart.draw_line(a - Vector2(0, 4), a + Vector2(0, 4), ink, 1.0, true)
	if value + sigma >= 0.0 and value + sigma <= AXIS_END:
		_chart.draw_line(b - Vector2(0, 4), b + Vector2(0, 4), ink, 1.0, true)


func _draw_chart_point(value: float, y: float, ink: Color, radius: float) -> void:
	var p := Vector2(_chart_x(value), y)
	if value < 0.0 or value > AXIS_END:
		var inset := Vector2(7 if value < 0.0 else -7, 0)
		_chart.draw_colored_polygon(PackedVector2Array([p, p + inset + Vector2(0, -4), p + inset + Vector2(0, 4)]), ink)
	else:
		_chart.draw_circle(p, radius, ink, true, -1.0, true)


func _lock_result() -> void:
	_set_locked(true)
	_contemplation.show()
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(2.0).timeout
	_set_locked(false)
	_show_telegraph()
	_narrate(ScriptZH.act3_telegram_readers(_bet))


func _combined_text(empty: String) -> String:
	var total: Dictionary = _sim.combined()
	return empty if total.n == 0 else "%.2f″ ± %.2f″" % [total.value, total.sigma]


func _show_telegraph() -> void:
	_open_page(Stage.TELEGRAPH)
	_telegram = {}
	_reason_id = ""
	var form := _folio(_centered(), Color.TRANSPARENT, Color.TRANSPARENT, 23)
	form.get_parent().add_theme_stylebox_override("panel", P.panel_box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 23, 23, 0, 0))
	form.custom_minimum_size.x = 1000
	form.draw.connect(Engraving.telegraph_form.bind(form))
	var heading := P.make_label("v2.telegram.form.heading", 29, Engraving.OXIDE, true, HORIZONTAL_ALIGNMENT_CENTER)
	Engraving.rule(heading, Engraving.OXIDE)
	form.add_child(heading)
	var recap := _folio(form, Color.TRANSPARENT, Engraving.OXIDE, 9)
	recap.get_parent().add_theme_stylebox_override("panel", P.panel_box(Color.TRANSPARENT, Engraving.OXIDE, 2, 9, 9, 0, 0))
	var result := P.make_label("", 18, Engraving.OXIDE, false)
	P.bind_caption(result, P.sans_font, _telegram_recap)
	recap.add_child(result)
	var wire_heading := P.make_label("v2.telegram.form.wire", 20, Engraving.OXIDE)
	Engraving.rule(wire_heading, Engraving.OXIDE)
	form.add_child(wire_heading)
	var messages := GridContainer.new()
	messages.columns = 2
	messages.add_theme_constant_override("h_separation", 16)
	messages.add_theme_constant_override("v_separation", 8)
	form.add_child(messages)
	var wires := ButtonGroup.new()
	for i in Judgment.TELEGRAMS.size():
		var card := _button(messages, "", _choose_wire.bind(Judgment.TELEGRAMS[i]), "compact", 16)
		P.bind_caption(card, P.serif_font, func(): return Judgment.telegram_choices()[i])
		Engraving.form_choice(card)
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.toggle_mode = true
		card.button_group = wires
		if i == 0:
			_focus_phase(card)
	var reason_heading := P.make_label("v2.telegram.form.reason", 20, Engraving.OXIDE)
	Engraving.rule(reason_heading, Engraving.OXIDE)
	form.add_child(reason_heading)
	var lines := _box(form, 0)
	var reason_group := ButtonGroup.new()
	var reasons := Judgment.reasons_for(_sim)
	for i in reasons.size():
		var r: Dictionary = reasons[i]
		var card := _button(lines, "", _choose_reason.bind(r.id), "compact", 16)
		P.bind_caption(card, P.sans_font, func(): return Judgment.reasons_for(_sim)[i].text)
		Engraving.form_choice(card, i + 1)
		card.disabled = r.disabled
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.toggle_mode = true
		card.button_group = reason_group
	var desk := Control.new()
	form.add_child(desk)
	var send := _button(desk, "v2.telegram.form.send", _transmit, "brass", 20)
	_send = send
	send.custom_minimum_size = Vector2(230, 112)
	send.toggle_mode = true
	Engraving.telegraph_key(send)
	send.disabled = true
	var fit_key := func():
		var height := send.get_combined_minimum_size().y
		send.size.y = height
		desk.custom_minimum_size.y = height
	fit_key.call()
	send.minimum_size_changed.connect(fit_key)
	var feed := Control.new()
	feed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	feed.offset_left = 203
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed.clip_contents = true
	desk.add_child(feed)
	_tape = Control.new()
	_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed.add_child(_tape)
	_tape.draw.connect(Engraving.ticker.bind(_tape))
	_tape.hide()
	_tape_text = P.make_label("", 20, P.INK, false)
	_tape_text.add_theme_font_override("font", preload("res://assets/fonts/DejaVuSansMono.ttf"))
	_tape_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tape_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tape_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tape.add_child(_tape_text)


func _telegram_recap() -> String:
	var empty := L.t("v2.telegram.form.no_reading" if _sim.plates.any(func(p): return p.usable)
		else "v2.darkroom.result.no_usable")
	var result := L.t("v2.darkroom.result.principe") % _combined_text(empty)
	if _sim.combined().n > 0:
		var bounds := Judgment.interval_bounds(_sim)
		result += "     " + (L.t("v2.darkroom.result.bounds") % [bounds.lo, bounds.hi])
	return result


func _choose_wire(wire: Dictionary) -> void:
	_telegram = wire
	_send.disabled = _reason_id.is_empty()


func _choose_reason(reason: String) -> void:
	_reason_id = reason
	_send.disabled = _telegram.is_empty()


func _transmit() -> void:
	if _locked:
		return
	_set_locked(true)
	_send.disabled = true
	_tape_text.text = _telegram.text
	var font := _tape_text.get_theme_font("font")
	var px := _tape_text.get_theme_font_size("font_size")
	var width := ceilf(font.get_string_size(_tape_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var height := roundf(px * 0.7) + 14.0
	var reduced: bool = GameSettings.reduced_motion
	_tape.size = Vector2(width + 28, height)
	_tape.position = Vector2(0.0 if reduced else -_tape.size.x, 40.0 - height * 0.5)
	_tape_text.position.x = 10
	_tape_text.size = Vector2(width, height)
	_tape.show()

	var pattern: String = TELEGRAM_MORSE[_telegram.id]
	var first_letters := pattern.get_slice(" ", 0) + " " + pattern.get_slice(" ", 1)
	create_tween().tween_callback(func():
		var duration: float = _audio.play_morse_burst(first_letters)
		if not reduced:
			var feed := create_tween()
			feed.tween_property(_tape, "position:x", 0.0, duration)
			await feed.finished
			_send.set_pressed_no_signal(false)
	).set_delay(0.11)
	var grade := Judgment.grade(_sim, _telegram.id, _reason_id)
	await get_tree().create_timer(2.0, false).timeout
	_narrate(ScriptZH.act3_telegram_response(grade, _telegram.id, _bet, _reason_id), _show_epilogue)


func _show_epilogue() -> void:
	_open_page(Stage.EPILOGUE)
	_backdrop.set_stage_texture("res://assets/art/stages/london_press_desk.jpg")
	_backdrop.set_atmosphere(0.28, Color(0.95, 0.88, 0.72, 0.08))
	_audio.set_mood("epilogue")

	_open_folio = null
	_folio_opener = null
	_london_folios = HBoxContainer.new()
	_london_folios.name = "FolioControls"
	_london_folios.anchor_left = 0.04
	_london_folios.anchor_right = 0.04
	_london_folios.anchor_top = 0.04
	_london_folios.anchor_bottom = 0.04
	_london_folios.add_theme_constant_override("separation", 8)
	_page.add_child(_london_folios)

	var news := _press_folio("Newspaper", "v2.london.newspaper_control")
	news.add_child(P.make_label("v2.london.date", 16, P.BRASS_DARK))
	news.add_child(P.make_divider())
	news.add_child(P.make_label("v2.london.report", 19))
	news.add_child(P.make_label("v2.london.published", 16, P.BRASS_DARK))
	var historical := HBoxContainer.new()
	historical.add_theme_constant_override("separation", 12)
	news.add_child(historical)
	var sobral := TextureRect.new()
	sobral.texture = P.load_tex("res://assets/art/plates/sobral_square.jpg")
	sobral.custom_minimum_size = Vector2(108, 68)
	sobral.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sobral.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	historical.add_child(sobral)
	var record := P.make_label("v2.london.record", 17, P.INK_SOFT)
	record.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	historical.add_child(record)
	news.add_child(P.make_divider())
	var count := P.make_label("", 16, P.INK_SOFT)
	P.bind_caption(count, P.serif_font, func():
		var usable: int = _sim.plates.filter(func(plate): return plate.usable).size()
		return L.t("v2.london.own_plates") % [_sim.plates.size(), usable])
	news.add_child(count)
	var own := P.make_label("", 18)
	P.bind_caption(own, P.serif_font, func():
		return L.t("v2.london.own") % _combined_text(L.t("v2.london.no_reading")))
	news.add_child(own)
	var cable := P.make_label("", 16, P.INK_SOFT)
	P.bind_caption(cable, P.serif_font, func():
		return L.t("v2.london.cable") % (_telegram.text if L.current() == "en" else L.t(_telegram.gloss)))
	news.add_child(cable)
	_english_wire = P.make_label(_telegram.text, 17, P.INK_SOFT, false)
	_english_wire.visible = L.current() != "en"
	news.add_child(_english_wire)

	var ledger := _press_folio("Ledger", "v2.london.ledger_control")
	ledger.add_child(P.make_label("v2.london.ledger.heading", 18, P.BRASS_DARK))
	ledger.add_child(P.make_divider())
	if _bet >= 0:
		var bet := P.make_label("", 16, P.INK_SOFT)
		P.bind_caption(bet, P.serif_font, _london_bet_caption)
		ledger.add_child(bet)

	var evidence: String = _sim.evidence_class()
	var ashby_id := ScriptZH.london_ashby_addition(evidence, _telegram.id, _bet)
	var lines := [{"t": "v2.story.london.opening"}]
	if _bet >= 0:
		lines.append({"t": "v2.london.ledger.bet", "args": [_london_prediction]})
	lines.append({"t": "v2.london.ledger.ashby_intro"})
	lines.append({"s": ScriptZH.A, "t": ashby_id})
	ledger.add_child(P.make_label("v2.london.ledger.ashby_intro", 16))
	var ashby := P.make_label("", 18)
	P.bind_caption(ashby, P.serif_font, func():
		return L.t("v2.london.ledger.ashby_quote") % L.t(ashby_id))
	ledger.add_child(ashby)

	var choices: Array = []
	var annotation := P.make_label("", 16, P.INK_SOFT)
	if _bet >= 0:
		if _bet < 2:
			lines.append({"s": ScriptZH.A, "t": "v2.story.london.annotation.reply_wrong",
				"args": [ScriptZH.LEDGER_TERMS[_bet]]})
		var prompt := ScriptZH.london_player_annotation(evidence, Judgment.verdict_truth(_sim))
		choices = prompt.choices
		lines.append(prompt)
		ledger.add_child(annotation)

	var closing := ScriptZH.london_page_read(_kit_page, _bet)
	lines.append_array(closing)
	ledger.add_child(P.make_divider())
	for entry: Dictionary in closing:
		var line := P.make_label("", 17)
		P.bind_caption(line, P.serif_font, func():
			var line_text := L.t(entry.t)
			return line_text % L.t(entry.args[0]) if entry.has("args") else line_text)
		ledger.add_child(line)

	var bar := HBoxContainer.new()
	bar.name = "LondonActions"
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.anchor_left = 0.04
	bar.offset_top = -76
	bar.offset_bottom = -24
	bar.add_theme_constant_override("separation", 8)
	bar.hide()
	_page.add_child(bar)
	var notes := _button(bar, "v2.london.notes", notes_requested.emit, "brass")
	_focus_phase(notes)
	_button(bar, "v2.london.replay_same", func(): replay_requested.emit(true))
	_button(bar, "v2.london.replay_new", func(): replay_requested.emit(false))
	_button(bar, "v2.menu.return_to_title", title_requested.emit)
	_narrate(lines)
	_dialogue.finished.connect(func(answers: Dictionary):
		if _bet >= 0:
			var choice: String = choices[answers["london_annotation"]]
			P.bind_caption(annotation, P.serif_font, func():
				return L.t("v2.london.ledger.annotation") % L.t(choice))
		for opener: Button in _london_folios.get_children():
			opener.disabled = false
		bar.show()
		notes.grab_focus()
		epilogue_reached.emit()
	, CONNECT_ONE_SHOT)


func _london_bet_caption() -> String:
	return L.t("v2.london.ledger.bet") % _london_prediction()


func _london_prediction() -> String:
	var prediction := L.t("v2.london.ledger.bet_blank")
	if _bet >= 0 and _bet < PREDICTIONS.size():
		var value: String = "0″" if _bet == 0 else "%.2f″" % PREDICTIONS[_bet]
		prediction = L.t("v2.london.ledger.bet_value") % [L.t(ScriptZH.LEDGER_TERMS[_bet]), value]
	return prediction


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		if _stage == Stage.EPILOGUE:
			_english_wire.visible = L.current() != "en"
		elif _stage == Stage.MEASURE:
			_chart.queue_redraw()


func _press_folio(folio_name: String, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = folio_name
	panel.anchor_left = 0.04
	panel.anchor_right = 0.46
	panel.anchor_top = 0.12
	panel.anchor_bottom = 0.8
	panel.add_theme_stylebox_override("panel", P.panel_box(P.PAPER_SOFT, P.BRASS_DARK, 2, 16, 16, 4, 6))
	panel.hide()
	_page.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var content := _box(scroll)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var opener := _button(_london_folios, title, Callable(), "compact")
	opener.toggle_mode = true
	opener.disabled = true
	opener.pressed.connect(func():
		if panel == _open_folio:
			_close_london_folio()
		else:
			_close_london_folio()
			_open_folio = panel
			_folio_opener = opener
			opener.set_pressed_no_signal(true)
			opener.grab_focus()
			panel.show())
	return content


func _close_london_folio() -> void:
	if not _open_folio:
		return
	_open_folio.hide()
	_folio_opener.set_pressed_no_signal(false)
	_folio_opener.grab_focus()
	_open_folio = null
	_folio_opener = null
