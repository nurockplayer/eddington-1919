extends Control
## Standalone 《史料與考據手記》 (Historical Notes Codex).
## Preserves complete historical honesty & provenance WITHOUT breaking immersion
## inside title screens, character portraits, or dialogue lines.

const P := preload("res://scripts/v2/theme_palette.gd")
const Actions := preload("res://scripts/v2/input_actions.gd")

signal closed

const TABS := [
	{
		"title": "v2.notes.expedition.title",
		"plate": "res://assets/art/plates/title_totality.jpg",
		"body": "v2.notes.expedition.body",
	},
	{
		"title": "v2.notes.results.title",
		"plate": "res://assets/art/vignettes/plate_box_loupe.jpg",
		"body": "v2.notes.results.body",
	},
	{
		"title": "v2.notes.people.title",
		"plate": "res://assets/art/plates/cambridge_exterior.jpg",
		"body": "v2.notes.people.body",
	},
	{
		"title": "v2.notes.reconstruction.title",
		"plate": "res://assets/art/plates/burlington_house.jpg",
		"body": "v2.notes.reconstruction.body",
	},
]

var _tab_buttons: Array[Button] = []
var _plate_rect: TextureRect
var _body_rich: RichTextLabel
var _scroll: ScrollContainer
var _active_tab := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.035, 0.03, 0.80)
	add_child(backdrop)

	var frame := PanelContainer.new()
	frame.anchor_left = 0.09
	frame.anchor_right = 0.91
	frame.anchor_top = 0.07
	frame.anchor_bottom = 0.93
	frame.add_theme_stylebox_override("panel", P.panel_box(P.PAPER, P.INK, 2, 28, 22, 4, 24))
	add_child(frame)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 14)
	frame.add_child(root_v)

	# Header
	var top := HBoxContainer.new()
	root_v.add_child(top)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_box)
	title_box.add_child(P.make_label("v2.notes.heading", 28, P.INK, true))
	title_box.add_child(P.make_label("v2.notes.subtitle", 15, P.INK_MUTED, false))

	var close_btn := P.make_button("v2.notes.back", "primary", 18, Vector2(120, 42))
	close_btn.pressed.connect(close)
	top.add_child(close_btn)

	# Tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	root_v.add_child(tab_row)
	for i in TABS.size():
		var btn := P.make_button(TABS[i].title, "paper", 17, Vector2(0, 40))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_select_tab.bind(i))
		tab_row.add_child(btn)
		_tab_buttons.append(btn)

	root_v.add_child(P.make_divider())

	# Content split: left plate illustration, right scrollable notes.
	var body_h := HBoxContainer.new()
	body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_theme_constant_override("separation", 22)
	root_v.add_child(body_h)

	var plate_panel := PanelContainer.new()
	plate_panel.custom_minimum_size = Vector2(350, 0)
	plate_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plate_panel.add_theme_stylebox_override("panel", P.panel_box(P.PAPER_DARK, P.BRASS_DARK, 2, 8, 8, 3, 6))
	body_h.add_child(plate_panel)

	_plate_rect = TextureRect.new()
	_plate_rect.custom_minimum_size = Vector2(334, 224)
	_plate_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate_panel.add_child(_plate_rect)

	_scroll = ScrollContainer.new()
	_scroll.focus_mode = Control.FOCUS_ALL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.gui_input.connect(_scroll_input)
	body_h.add_child(_scroll)

	_body_rich = P.make_rich("", 21, P.INK, true)
	_body_rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_body_rich)

	for tab in _tab_buttons:
		tab.focus_neighbor_top = tab.get_path_to(close_btn)
		tab.focus_neighbor_bottom = tab.get_path_to(_scroll)

	_select_tab(0)


func open(tab_index: int = 0) -> void:
	_select_tab(clampi(tab_index, 0, TABS.size() - 1))
	visible = true
	_tab_buttons[_active_tab].grab_focus.call_deferred()


func close() -> void:
	visible = false
	closed.emit()


func _select_tab(idx: int) -> void:
	_active_tab = idx
	for i in _tab_buttons.size():
		P.style_button(_tab_buttons[i], "primary" if i == idx else "paper", 17)
	var item: Dictionary = TABS[idx]
	_plate_rect.texture = P.load_tex(item.plate)
	P._set_wrap(_body_rich)
	_body_rich.add_theme_font_override("normal_font", P.serif_font())
	_body_rich.add_theme_font_override("bold_font", P.bold_font())
	_body_rich.add_theme_font_override("italics_font", P.serif_font())
	_body_rich.text = L.t(item.body)
	_scroll.scroll_vertical = 0
	_scroll.focus_neighbor_left = _scroll.get_path_to(_tab_buttons[idx])


func _scroll_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_down", true):
		_scroll.scroll_vertical += 48
	elif event.is_action_pressed("ui_up", true):
		if _scroll.scroll_vertical == 0:
			_tab_buttons[_active_tab].grab_focus()
		else:
			_scroll.scroll_vertical -= 48
	else:
		return
	_scroll.accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(Actions.CANCEL):
		close()
		get_viewport().set_input_as_handled()
