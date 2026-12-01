extends Control
## Unified 1919 journal-styled dialogue & choice overlay.
## Displays copperplate portraits cleanly with ZERO disclaimer clutter, smooth
## typewriter reveal, choice cards with 1-4 hotkeys, and a Tab history log drawer.

const P := preload("res://scripts/v2/theme_palette.gd")
const Actions := preload("res://scripts/v2/input_actions.gd")
const Settings := preload("res://scripts/settings.gd")
const StoryScript := preload("res://scripts/v2/story_script_zh.gd")

signal finished(answers: Dictionary)
signal line_shown(entry: Dictionary)

const PORTRAITS := {
	StoryScript.E: "res://assets/art/portraits/eddington_engraving.jpg",
	StoryScript.C: "res://assets/art/portraits/cottingham_engraving.jpg",
	StoryScript.K: "res://assets/art/portraits/kit_engraving.jpg",
	StoryScript.A: "res://assets/art/portraits/ashby_engraving.jpg",
}

const CHARS_PER_SEC := 42.0
const HOVER_INTERVAL_MS := 60

var audio_director: Node
var active := false
var history: Array[Dictionary] = []

var _queue: Array = []
var _answers := {}
var _current: Dictionary = {}
var _full_text := ""
var _reveal := 0.0
var _revealing := false
var _choice_buttons: Array[Button] = []
var _choice_labels: Array[String] = []
var _last_hover_ms := -HOVER_INTERVAL_MS

var _dim: ColorRect
var _dock: PanelContainer
var _portrait_frame: PanelContainer
var _portrait_rect: TextureRect
var _speaker_lbl: Label
var _body_lbl: RichTextLabel
var _choices_box: VBoxContainer
var _continue_lbl: Label
var _log_modal: PanelContainer
var _log_rich: RichTextLabel
var _log_close: Button
var _focus_before_log: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = true

	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.04, 0.035, 0.03, 0.24)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	_dim.gui_input.connect(_on_backdrop_input)
	add_child(_dim)

	# Bottom centered journal card (bottom-aligned, crisp height).
	var margin := MarginContainer.new()
	margin.anchor_left = 0.08
	margin.anchor_right = 0.92
	margin.anchor_top = 1.0
	margin.anchor_bottom = 1.0
	margin.offset_top = -360
	margin.offset_bottom = -22
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	_dock = PanelContainer.new()
	_dock.size_flags_vertical = Control.SIZE_SHRINK_END
	_dock.add_theme_stylebox_override("panel", P.panel_box(Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.97), P.INK_SOFT, 2, 22, 16, 4, 18))
	_dock.visible = false
	_dock.gui_input.connect(_on_backdrop_input)
	margin.add_child(_dock)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	_dock.add_child(hbox)

	# Clean framed copperplate portrait (NO legal disclaimer text underneath!).
	_portrait_frame = PanelContainer.new()
	_portrait_frame.custom_minimum_size = Vector2(156, 156)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_frame.add_theme_stylebox_override("panel", P.panel_box(P.PAPER_DARK, P.BRASS_DARK, 2, 4, 4, 3, 4))
	_portrait_frame.visible = false
	hbox.add_child(_portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.custom_minimum_size = Vector2(148, 148)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_frame.add_child(_portrait_rect)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	hbox.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	_speaker_lbl = P.make_display_label("", 22, P.BRASS_DARK)
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_speaker_lbl)

	var log_hint := P.make_label("v2.dialogue.log_hint", 14, P.INK_MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
	log_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	log_hint.size_flags_horizontal = Control.SIZE_SHRINK_END
	header.add_child(log_hint)

	_body_lbl = P.make_rich("", 22, P.INK, true)
	_body_lbl.custom_minimum_size = Vector2(0, 74)
	_body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_body_lbl)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 6)
	_choices_box.visible = false
	vbox.add_child(_choices_box)

	_continue_lbl = P.make_label("v2.dialogue.continue_hint", 15, P.INK_MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
	vbox.add_child(_continue_lbl)

	_build_log_drawer()


func _build_log_drawer() -> void:
	_log_modal = PanelContainer.new()
	_log_modal.anchor_left = 0.16
	_log_modal.anchor_right = 0.84
	_log_modal.anchor_top = 0.10
	_log_modal.anchor_bottom = 0.86
	_log_modal.add_theme_stylebox_override("panel", P.panel_box(P.PAPER, P.INK, 2, 26, 22, 4, 24))
	_log_modal.visible = false
	add_child(_log_modal)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_log_modal.add_child(v)

	var top := HBoxContainer.new()
	v.add_child(top)
	var title := P.make_display_label("v2.dialogue.log_title", 24, P.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_log_close = P.make_button("v2.dialogue.log_close", "compact", 16, Vector2(110, 36))
	_log_close.pressed.connect(func(): toggle_log(false))
	top.add_child(_log_close)

	v.add_child(P.make_divider())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)

	_log_rich = P.make_rich("", 19, P.INK, true)
	_log_rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_log_rich)


func play(entries: Array) -> void:
	if entries.is_empty():
		finished.emit({})
		return
	_queue = entries.duplicate(true)
	_answers = {}
	active = true
	_dim.visible = true
	_dock.visible = true
	_dock.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_dock, "modulate:a", 1.0, 0.18)
	_show_next()


func is_log_open() -> bool:
	return _log_modal.visible


func log_close_has_focus() -> bool:
	return _log_close.has_focus()


func toggle_log(force_open = null) -> void:
	var next_state: bool = (not _log_modal.visible) if force_open == null else bool(force_open)
	if next_state == _log_modal.visible:
		return
	_log_modal.visible = next_state
	if next_state:
		_focus_before_log = get_viewport().gui_get_focus_owner()
		_log_close.grab_focus()
		_refresh_log_text()
		if audio_director:
			audio_director.play_sfx("ui_click", -11.0)
	else:
		if is_instance_valid(_focus_before_log) and _focus_before_log.is_visible_in_tree():
			_focus_before_log.grab_focus()
		_focus_before_log = null


func _refresh_log_text() -> void:
	var lines: Array[String] = []
	var start := maxi(0, history.size() - 60)
	for i in range(start, history.size()):
		var item: Dictionary = history[i]
		var sp: String = item.get("s", "")
		var txt := _strip_bbcode(item.get("t", ""))
		if sp.is_empty():
			lines.append("[i][color=#5a4d40]%s[/color][/i]" % txt)
		else:
			lines.append("[b][color=#6b4c24]%s[/color][/b]　%s" % [sp, txt])
	_log_rich.text = "\n\n".join(lines)


func _show_next() -> void:
	if _queue.is_empty():
		active = false
		_dim.visible = false
		_dock.visible = false
		var out := _answers.duplicate(true)
		finished.emit(out)
		return

	_current = _queue.pop_front()
	_render_line_text()
	_speaker_lbl.visible = true

	var portrait_key: String = _current.get("portrait", _current.get("s", ""))
	if PORTRAITS.has(portrait_key):
		_portrait_rect.texture = P.load_tex(PORTRAITS[portrait_key])
		_portrait_frame.visible = _portrait_rect.texture != null
	else:
		_portrait_frame.visible = false

	if Settings.reduced_motion:
		_body_lbl.visible_ratio = 1.0
		_revealing = false
	else:
		_body_lbl.visible_characters = 0
		_reveal = 0.0
		_revealing = true

	history.append({"s": _speaker_lbl.text, "t": _full_text})
	_rebuild_choices()
	line_shown.emit(_current)


func refresh_captions() -> void:
	P.refresh_captions(self)
	_log_rich.add_theme_font_override("normal_font", P.serif_font())
	_log_rich.add_theme_font_override("italics_font", P.serif_font())
	_log_rich.add_theme_font_override("bold_font", P.bold_font())
	if not active:
		return

	var visible_ratio := _body_lbl.visible_ratio
	_render_line_text()
	_body_lbl.visible_ratio = visible_ratio
	if _revealing:
		_reveal = visible_ratio * _body_lbl.get_total_character_count()
	history[-1] = {"s": _speaker_lbl.text, "t": _full_text}
	for i in _choice_buttons.size():
		var label := _resolve_text(_current.choices[i])
		_choice_labels[i] = label
		_choice_buttons[i].text = "%d.  %s" % [i + 1, label]
		_choice_buttons[i].add_theme_font_override("font", P.serif_font())


func _render_line_text() -> void:
	_speaker_lbl.add_theme_font_override("font", P.display_font())
	_body_lbl.add_theme_font_override("normal_font", P.serif_font())
	_body_lbl.add_theme_font_override("italics_font", P.serif_font())
	_body_lbl.add_theme_font_override("bold_font", P.bold_font())
	_speaker_lbl.text = _resolve_text(_current.get("s", ""))
	_full_text = _resolve_text(_current.get("t", ""))
	var args: Array = _current.get("args", [])
	if not args.is_empty():
		_full_text = _full_text % args.map(func(value):
			if value is Callable:
				return value.call()
			return _resolve_text(value) if value is String else value)
	_body_lbl.text = _full_text


func _rebuild_choices() -> void:
	for c in _choices_box.get_children():
		c.queue_free()
	_choice_buttons.clear()
	_choice_labels.clear()

	var choices: Array = _current.get("choices", [])
	if choices.is_empty():
		_choices_box.visible = false
		_continue_lbl.visible = true
		return

	_choices_box.visible = not _revealing
	_continue_lbl.visible = _revealing
	for i in choices.size():
		var label := _resolve_text(choices[i])
		_choice_labels.append(label)
		var btn := P.make_button("%d.  %s" % [i + 1, label], "paper", 20, Vector2(0, 42))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_pick_choice.bind(i))
		btn.mouse_entered.connect(_on_choice_hover)
		_choices_box.add_child(btn)
		_choice_buttons.append(btn)
	if not _revealing:
		_choice_buttons[0].grab_focus()


func _on_choice_hover() -> void:
	var now := Time.get_ticks_msec()
	if audio_director and now - _last_hover_ms >= HOVER_INTERVAL_MS:
		_last_hover_ms = now
		audio_director.play_sfx("ui_hover", -19.0)


func _pick_choice(idx: int) -> void:
	if not active or _revealing:
		return
	if audio_director:
		audio_director.play_sfx("choice_select", -8.5)
	var key: String = str(_current.get("key", ""))
	if not key.is_empty():
		_answers[key] = idx
	if idx >= 0 and idx < _choice_labels.size():
		history.append({"s": L.t(StoryScript.YOU), "t": _choice_labels[idx]})
	var branches: Array = _current.get("then", [])
	if idx >= 0 and idx < branches.size() and branches[idx] is Array:
		var follow: Array = branches[idx].duplicate(true)
		for j in range(follow.size() - 1, -1, -1):
			_queue.push_front(follow[j])
	_show_next()


func _finish_reveal() -> void:
	_revealing = false
	_body_lbl.visible_ratio = 1.0
	if not _choice_buttons.is_empty():
		_choices_box.visible = true
		_continue_lbl.visible = false
		_choice_buttons[0].grab_focus()


func _advance_or_reveal() -> void:
	if _revealing:
		if audio_director:
			audio_director.play_sfx("dialogue_tap", -15.0)
		_finish_reveal()
		return
	if not _choice_buttons.is_empty():
		return
	if audio_director:
		audio_director.play_sfx("dialogue_next", -11.0)
	_show_next()


func _process(delta: float) -> void:
	if not active or not _revealing:
		return
	var total := _body_lbl.get_total_character_count()
	if total <= 0:
		_finish_reveal()
		return
	_reveal += delta * CHARS_PER_SEC
	if int(_reveal) >= total:
		_finish_reveal()
	else:
		_body_lbl.visible_characters = int(_reveal)


func _on_backdrop_input(event: InputEvent) -> void:
	if not active or _log_modal.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance_or_reveal()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if is_log_open() or not active:
		return
	if event.is_action_pressed(Actions.DIALOGUE_ADVANCE):
		_advance_or_reveal()
		get_viewport().set_input_as_handled()
	elif not _revealing:
		for idx in _choice_buttons.size():
			if event.is_action_pressed(Actions.DIALOGUE_CHOICES[idx]):
				_pick_choice(idx)
				get_viewport().set_input_as_handled()
				return


static func _resolve_text(value: String) -> String:
	return L.t(value) if value.begins_with("v2.") else value


static func _strip_bbcode(s: String) -> String:
	var rx := RegEx.new()
	rx.compile("\\[/?[^\\]]+\\]")
	return rx.sub(s, "", true)
