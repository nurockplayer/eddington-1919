extends CanvasLayer

const Prompts := preload("res://scripts/prompts.gd")
const Fonts := preload("res://scripts/fonts.gd")
const L := preload("res://scripts/l10n.gd")
const Credits := preload("res://scripts/credits.gd")
const ScorePlayer := preload("res://scripts/audio/score_player.gd")
const Settings := preload("res://scripts/settings.gd")
const Sim := preload("res://scripts/eclipse_sim.gd")
const Content := preload("res://scripts/content.gd")
const Strip := preload("res://scripts/totality_strip.gd")
const DialoguePortrait := preload("res://scripts/cambridge/dialogue_portrait.gd")
const FadeStars := preload("res://scripts/fade_stars.gd")
const PlateRender := preload("res://scripts/plate_render.gd")
var paper_hud := false
var paper_layout := Callable()
var paper_toast_layout := Callable()
var music_ready_usec := 0
## All 2D presentation: HUD, dialogue, plate viewer, chart, title/ending, pause.

signal dialogue_done(results: Dictionary)
signal dialogue_entry(speaker: String)
signal prologue_pressed
signal continue_pressed
signal log_toggled(open: bool)
signal pause_toggled(paused: bool)
signal start_pressed
signal restart_pressed(same_sky: bool)
signal quit_pressed
## The pause menu is closed; the chapter resets Story and returns to the title.
signal title_pressed
signal plate_toggled(index: int, on: bool)
signal blink_hint_shown
## The player recorded a micrometer reading (reference star 0, plate pixels).
signal reading_set(index: int, px: float)
signal measure_pressed
signal reselect_pressed
signal report_pressed
signal viewer_closed
## The keyboard/pad prompt names changed (see Prompts.joypad).
signal prompts_changed

const PAPER := Color(0.93, 0.89, 0.80)
const INK := Color(0.10, 0.09, 0.08)
const DIM := Color(0.70, 0.66, 0.58)
const ACCENT := Color(0.95, 0.72, 0.38)
const MIC_FIRST_COLOR := Color("#b4dfa8")

var font: Font
var theme_res: Theme
const Evidence := preload("res://scripts/evidence_paper.gd")
const MenuPrint := preload("res://scripts/styles/engraving.gd")
var _overlay_paper := MenuPrint.PAPER
var _overlay_ink := MenuPrint.INK
var hud: Control
var clock_label: Label
var objectives: RichTextLabel
var pause_objectives: RichTextLabel
var pause_scroll: ScrollContainer
var _pause_rows: GridContainer
var _pause_columns: Array[Array]
var _pause_tasks: MarginContainer
var _objectives_bb := ""
var _portrait_source: Texture2D
var _portrait_oval: Texture2D
var crosshair: Label
var prompt_label: Label
var hold_bar: ProgressBar
var toast: Label
var _toast_t := 0.0
var tot_panel: PanelContainer
var tot_label: RichTextLabel
var tot_strip: Control
var tot_hint: Label
var callout: Label
var _callout_t := 0.0
var dialog_panel: PanelContainer
var speaker_label: Label
var text_label: RichTextLabel
var choice_box: VBoxContainer
var hint_label: Label
var dialogue_portrait: DialoguePortrait
var dialogue_sheet: Control
var cambridge_portraits := false
var fade: ColorRect
var caption: Label
var title_panel: Control
var title_note: Label
var control_hints: String
var prologue_btn: Button
## Only built when a chapter checkpoint exists, so the row keeps its usual buttons.
var continue_btn: Button
var start_btn: Button
var log_panel: PanelContainer
var log_text: RichTextLabel
var log_scroll: ScrollContainer
var log_title: Label
var log_back: Button
var _log_small_caps: FontVariation
static var history: Array[String] = []
var _log_mouse_mode := Input.MOUSE_MODE_VISIBLE
var ending_replay: Button
var ending_replay_hint: Label
var ending_scroll: ScrollContainer
var credits_scroll: ScrollContainer
var _menu_scroll_remainder := 0.0
var ending_panel: Control
var credits_panel: Control
var ending_text: RichTextLabel
var ending_objects: BoxContainer
var ending_slip: PanelContainer
var ending_telegram: RichTextLabel
var ending_plate_card: PanelContainer
var ending_plate: TextureRect
var ending_plate_caption: Label
var ending_title: Label
var ending_review: RichTextLabel
var ending_review_toggle: Button
var ending_history: RichTextLabel
var ending_history_toggle: Button
var pause_panel: Control
var help_panel: Control
var help_content: RichTextLabel
var help_table: VBoxContainer
var _help_focus: Control
var _pause_title_btn: Button
var _settings_button: Button
var _pause_heading: Label
var _resume_button: Button
var _settings_only := false
var _title_focus_modes: Array[int] = []
var fullscreen_button: Button
var text_size_button: Button
var quality_button: Button
var language_button: Button
var hold_button: Button
var totality_pace_button: Button
var restart_button: Button
var quit_button: Button
var music_button: Button
var music_row: HBoxContainer
var music_slider: HSlider
var _restart_armed := false
var _quit_armed := false
var _title_armed := false
var viewer: Control
var thumbs: GridContainer
var big_plate: TextureRect
var plate_stage: Control
var viewer_mid: VBoxContainer
var plate_info: RichTextLabel
var plate_notes_btn: Button
var plate_notes: RichTextLabel
var reference_btn: Button
var reference_close_btn: Button
var reference_panel: PanelContainer
var loupe_btn: Button
var blink_btn: Button
var blink_label: Label
var mic_btn: Button
var mic_row: VBoxContainer
var mic_record_btn: Button
var mic_readout: Label
var mic_compare_btn: Button
var mic_first_btn: Button
var mic_second_btn: Button
var mic_note: Label
var viewer_steps: RichTextLabel
var mic_overlay: Control
var micrometer_on := false
var mic_caption: Label
## Current crosshair setting for the selected plate, in plate pixels, radial.
var micrometer_px := 0.0
var _mic_first := NAN
var _mic_second := NAN
var _mic_had_loupe := false
var _mic_dragging := false
var _mic_repeat_left := 0.0
var _mic_last_tick_ms := -50
## Set by main before open_viewer: returns {value, sigma} for a read plate.
var measurement_of := Callable()
var _comparison_texture: Texture2D
var _blink_elapsed := 0.0
var _blink_oxford := false
var _blink_had_loupe := false
var blink_hint_seen := false
var _plate_texture: Texture2D
var _loupe_center := Vector2.ZERO
var loupe_start := Vector2(-1, -1)
var include_box: CheckBox
var measure_btn: Button
var reselect_btn: Button
var report_btn: Button
var chart: Control
var chart_scroll: ScrollContainer
var _viewer_right: VBoxContainer
var viewer_rule: RichTextLabel
var viewer_note: RichTextLabel
var viewer_sfx_log: Array[String] = []
var _viewer_sfx := {}

var _seq: Array = []
var _seq_i := 0
var _results := {}
var _held_dialogue_accepts: Array[InputEvent] = []
var _choice_buttons: Array[Button] = []
var _viewer_sel := -1
var _viewer_plates: Array = []
## Set by main before open_viewer: the 1917 plan line for the comparison plate.
var comparison_recall := ""
## Set by main before open_viewer: the drive line under each eclipse plate.
var drive_note := ""
var _viewer_locked := false
var _viewer_reporting := false
var _viewer_selected_with_mouse := false
var pause_enabled := false
var _pause_focus: Control
var _pause_objectives_visible := false
var _credits_focus: Control
var _log_focus: Control


func _ready() -> void:
	layer = 10
	var music_ready := Time.get_ticks_usec()
	ScorePlayer.load_settings()
	Settings.load_settings()
	Settings.apply_startup()
	music_ready_usec = Time.get_ticks_usec() - music_ready
	font = Fonts.cjk()
	theme_res = Theme.new()
	theme_res.default_font = font
	theme_res.default_font_size = Settings.fs(21)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme_res
	add_child(root)
	_build_hud(root)
	_build_viewer(root)
	_build_dialog(root)
	_build_title(root)
	_build_ending(root)
	_build_pause(root)
	_build_help(root)
	_build_log(root)
	for menu in [title_panel, ending_panel, pause_panel, help_panel, credits_panel, log_panel]:
		_print_menu(menu)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	var stars := FadeStars.new()
	stars.target = fade
	fade.add_child(stars)
	caption = Label.new()
	caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Settings.track_font(caption, 34)
	caption.add_theme_color_override("font_color", PAPER)
	caption.modulate.a = 0.0
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(caption)
	for modal in [dialog_panel, title_panel, pause_panel, help_panel, log_panel, credits_panel, ending_panel]:
		modal.visibility_changed.connect(_slips_visibility)
	_slips_visibility()


func _panel_style(bg: Color, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(16)
	if border.a > 0.0:
		sb.set_border_width_all(2)
		sb.border_color = border
	return sb


func _text_size_caption() -> String:
	return L.t("文字大小：%s") % [L.t("小"), L.t("標準"), L.t("大")][Settings.TEXT_SCALES.find(Settings.text_scale)]


func _cycle_text_size() -> void:
	Settings.cycle_text_scale()
	theme_res.default_font_size = Settings.fs(21)
	Settings.refresh_fonts(get_tree())
	chart.refresh_fonts()
	_layout_viewer()
	text_size_button.text = _text_size_caption()


func _language_caption() -> String:
	return L.t("語言：%s") % L.NAMES[L.current()]


func _cycle_language() -> void:
	L.cycle()
	get_tree().reload_current_scene()


func _quality_caption() -> String:
	return L.t("畫質：低") if Settings.quality == "low" else L.t("畫質：標準")


func _cycle_quality() -> void:
	Settings.cycle_quality()
	Settings.apply_quality(get_tree())
	quality_button.text = _quality_caption()


func _label(text: String, size := 21, color := PAPER) -> Label:
	var l := Label.new()
	l.text = text
	Settings.track_font(l, size)
	l.add_theme_color_override("font_color", color)
	return l


func _rich(size := 20) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	Settings.track_font(r, size)
	r.add_theme_color_override("default_color", PAPER)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	Settings.track_font(b, 20)
	b.focus_mode = Control.FOCUS_ALL
	var normal := _panel_style(Color(0.18, 0.15, 0.12, 0.95), Color(0.55, 0.45, 0.3))
	normal.set_content_margin_all(10)
	var hover := _panel_style(Color(0.32, 0.25, 0.16, 0.98), ACCENT)
	hover.set_content_margin_all(10)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.85))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.47, 0.42))
	return b


# --------------------------------------------------------------------------- HUD

func _build_hud(root: Control) -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	clock_label = _label("", 24)
	clock_label.hide()
	clock_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_label.position = Vector2(-300, 14)
	clock_label.size = Vector2(600, 40)
	clock_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	clock_label.add_theme_constant_override("outline_size", 3)
	hud.add_child(clock_label)
	var obj_panel := PanelContainer.new()
	obj_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.05, 0.04, 0.62)))
	obj_panel.position = Vector2(18, 18)
	obj_panel.custom_minimum_size = Vector2.ZERO
	hud.add_child(obj_panel)
	objectives = _rich(18)
	obj_panel.add_child(objectives)
	crosshair = _label("+", 26, Color(1, 1, 1, 0.75))
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-8, -18)
	hud.add_child(crosshair)
	prompt_label = _label("", 22, Color(1, 0.95, 0.82))
	prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.position = Vector2(-400, 100)
	prompt_label.size = Vector2(800, 36)
	prompt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	prompt_label.add_theme_constant_override("outline_size", 6)
	hud.add_child(prompt_label)
	hold_bar = ProgressBar.new()
	hold_bar.set_anchors_preset(Control.PRESET_CENTER)
	hold_bar.position = Vector2(-120, 40)
	hold_bar.size = Vector2(240, 14)
	hold_bar.show_percentage = false
	hold_bar.max_value = 1.0
	hold_bar.visible = false
	hud.add_child(hold_bar)
	toast = _label("", 21, PAPER)
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.position = Vector2(-480, -150)
	toast.size = Vector2(960, 90)
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	toast.add_theme_constant_override("outline_size", 7)
	hud.add_child(toast)
	tot_panel = PanelContainer.new()
	tot_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.05, 0.07, 0.72), Color(0.4, 0.4, 0.5, 0.6)))
	tot_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	tot_panel.position = Vector2(-446, -250)
	tot_panel.custom_minimum_size = Vector2(426, 0)
	tot_panel.visible = false
	hud.add_child(tot_panel)
	var tot_box := VBoxContainer.new()
	tot_box.add_theme_constant_override("separation", 5)
	tot_panel.add_child(tot_box)
	tot_label = _rich(19)
	tot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tot_box.add_child(tot_label)
	tot_strip = Strip.new()
	tot_strip.custom_minimum_size = Vector2(394, 32)
	tot_box.add_child(tot_strip)
	tot_hint = _label("", 16, DIM)
	tot_box.add_child(tot_hint)
	# In the panel's VBox so the (variable-height) header can never overlap it.
	callout = _label("", 19, PAPER)
	callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	callout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	callout.modulate.a = 0.0
	callout.visible = false
	callout.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	callout.add_theme_constant_override("outline_size", 6)
	tot_box.add_child(callout)


func _paper_text(bb: String) -> String:
	if not paper_hud or viewer.visible:
		return bb
	var colours := RegEx.new()
	colours.compile("\\[/?color(?:=[^\\]]+)?\\]")
	bb = colours.sub(bb, "", true)
	if L.current() == "ko":
		# UAX line breaking permits syllable breaks in Hangul. Keep words whole.
		var syllables := RegEx.new()
		syllables.compile(r"([\x{AC00}-\x{D7A3}])(?=[\x{AC00}-\x{D7A3}])")
		bb = syllables.sub(bb, "$1\u2060", true)
	return bb


func set_objectives(bb: String) -> void:
	_objectives_bb = bb
	pause_objectives.text = bb
	_pause_tasks.visible = not bb.is_empty() and not _settings_only
	var lines := _paper_text(bb).split("\n")
	var current := ""
	for line in lines:
		if line.strip_edges().begins_with("□"):
			current = line
			break
	if current.is_empty() and not bb.is_empty():
		# Chapter tasks have a heading followed by the current instruction.
		current = lines[1] if lines.size() > 1 else lines[0]
		if bb.contains("✓") and lines.size() > 2:
			current = lines[-1]
	objectives.text = current if paper_hud else bb
	objectives.get_parent().visible = not current.is_empty() and not blocks_world_input() and not title_panel.visible and not ending_panel.visible
	if paper_hud:
		paper_layout.call()


func _slips_visibility() -> void:
	var blocked := blocks_world_input() or title_panel.visible or ending_panel.visible
	objectives.get_parent().visible = not blocked and not objectives.text.is_empty()
	toast.visible = not blocked and not toast.text.is_empty()
	clock_label.visible = not blocked and not clock_label.text.is_empty()
	prompt_label.visible = not blocked and not tot_panel.visible and not prompt_label.text.is_empty()


func set_prompt(text: String) -> void:
	prompt_label.text = text
	if paper_hud:
		prompt_label.visible = not text.is_empty() and not tot_panel.visible
		paper_layout.call()


func set_hold(progress: float) -> void:
	hold_bar.visible = progress > 0.0
	hold_bar.value = progress


func show_toast(text: String, seconds := 4.0) -> void:
	toast.text = _paper_text(text)
	_slips_visibility()
	if paper_hud:
		paper_toast_layout.call()
	toast.modulate.a = 1.0
	_toast_t = seconds
	_append_history(L.t("・") + text)


## Toasts vanish on a timer; the log is where a slow reader reads them again.
func _append_history(line: String) -> void:
	if not history.is_empty() and history.back() == line:
		return
	history.append(line)
	while history.size() > 120:
		history.pop_front()


func _process(delta: float) -> void:
	if viewer.visible and blink_btn.button_pressed and not get_tree().paused and not log_panel.visible:
		_blink_elapsed += delta
		var blink_interval := 1.0 if Settings.reduced_motion else 0.5
		while _blink_elapsed >= blink_interval:
			_blink_elapsed -= blink_interval
			_blink_oxford = not _blink_oxford
			_update_blink()
	var held: float = 0.0
	if viewer.visible and micrometer_on and not _viewer_reporting and not get_tree().paused and not log_panel.visible and _mic_dial_focused():
		if Input.is_action_pressed("ui_right"):
			held = 1.0
		elif Input.is_action_pressed("ui_left"):
			held = -1.0
	if held == 0.0:
		_mic_repeat_left = 0.0
	elif _mic_repeat_left > 0.0:
		_mic_repeat_left -= delta
		if _mic_repeat_left <= 0.0:
			_mic_repeat_left = 0.12
			_nudge_micrometer(held, _mic_fine())
	if viewer.visible and loupe_btn.button_pressed and (loupe_btn.has_focus() or blink_btn.has_focus()) and not get_tree().paused and not log_panel.visible:
		var pan := Input.get_vector("gamepad_look_left", "gamepad_look_right", "gamepad_look_up", "gamepad_look_down")
		if pan != Vector2.ZERO:
			_show_loupe(_loupe_center + pan * 120.0 * delta)
	var scroll := pause_scroll if pause_panel.visible and not help_panel.visible else (chart_scroll if viewer.visible and _viewer_reporting and not get_tree().paused and not log_panel.visible else _active_menu_scroll())
	if scroll:
		_menu_scroll_remainder += Input.get_axis("gamepad_look_up", "gamepad_look_down") * 900.0 * delta
		var pixels := int(_menu_scroll_remainder)
		_menu_scroll_remainder -= pixels
		scroll.scroll_vertical += pixels
	if _toast_t > 0.0:
		_toast_t -= delta
		if paper_hud:
			toast.modulate.a = 1.0 if _toast_t > 0.0 else 0.0
		elif _toast_t < 0.6:
			toast.modulate.a = maxf(_toast_t / 0.6, 0.0)
	if _callout_t > 0.0:
		_callout_t -= delta
		if _callout_t <= 0.0:
			_callout_t = 0.0
			callout.text = ""
			callout.visible = false
			callout.modulate.a = 0.0
		elif _callout_t < 0.6 and not paper_hud:
			callout.modulate.a = maxf(_callout_t / 0.6, 0.0)


func fade_to(alpha: float, seconds := 0.8) -> Tween:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	tw.tween_property(fade, "color:a", alpha, seconds)
	return tw


func show_caption(text: String, seconds := 3.0) -> Tween:
	caption.text = text
	if paper_hud:
		caption.set_anchors_preset(Control.PRESET_CENTER)
		caption.size = caption.get_minimum_size()
		caption.position = (caption.get_parent_area_size() - caption.size) * 0.5
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	tw.tween_property(caption, "modulate:a", 1.0, 0.6)
	tw.tween_interval(seconds)
	tw.tween_property(caption, "modulate:a", 0.0, 0.6)
	return tw


# ---------------------------------------------------------------------- Dialogue

func _build_dialog(root: Control) -> void:
	dialog_panel = PanelContainer.new()
	# Keep long authored choices on screen as the panel grows from its bottom edge.
	dialog_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dialog_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.06, 0.05, 0.9), Color(0.5, 0.4, 0.26)))
	dialog_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	# Low-third placement for every chapter (as Cambridge always used), so the speaker's
	# face stays visible above the panel; it still grows upward for long choices.
	dialog_panel.offset_left = -560
	dialog_panel.offset_right = 560
	dialog_panel.offset_top = -214
	dialog_panel.offset_bottom = -18
	dialog_panel.custom_minimum_size = Vector2.ZERO
	dialog_panel.visible = false
	root.add_child(dialog_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	dialog_panel.add_child(v)
	speaker_label = _label("", 22, ACCENT)
	v.add_child(speaker_label)
	text_label = _rich(21)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(text_label)
	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 6)
	v.add_child(choice_box)
	hint_label = _label(L.t("［E／空白鍵／點擊］繼續"), 16, DIM)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint_label)
	dialogue_portrait = DialoguePortrait.new()
	root.add_child(dialogue_portrait)
	dialogue_portrait.setup(DIM)
	dialog_panel.visibility_changed.connect(func():
		if not dialog_panel.visible:
			dialogue_portrait.hide())
	dialog_panel.minimum_size_changed.connect(_layout_dialogue_portrait.call_deferred)
	dialog_panel.resized.connect(_layout_viewer.call_deferred)
	dialog_panel.visibility_changed.connect(_layout_viewer.call_deferred)
	root.resized.connect(_layout_dialogue_portrait)
	dialogue_portrait.resized.connect(_position_dialogue_portrait)
	dialogue_portrait.minimum_size_changed.connect(_layout_dialogue_portrait.call_deferred)


func _layout_dialogue_portrait() -> void:
	if not dialog_panel.visible:
		return
	var frame := Rect2(Vector2.ZERO, dialog_panel.get_parent().size)
	if dialogue_sheet != null:
		frame = dialogue_sheet.get_global_rect()
	var column := 240.0 if cambridge_portraits else 0.0
	var printed := paper_hud and not viewer.visible
	dialogue_portrait.set_paper(printed)
	if printed:
		var image := dialogue_portrait.image
		dialogue_portrait.reset_size()
		column = dialogue_portrait.size.x + 16.0
		if image.texture != _portrait_oval and image.texture != null:
			_portrait_source = image.texture
			_portrait_oval = DialoguePortrait.paper_oval(_portrait_source)
			image.texture = _portrait_oval
	elif _portrait_source != null and dialogue_portrait.image.texture == _portrait_oval:
		dialogue_portrait.image.texture = _portrait_source
		dialogue_portrait.reset_size()
	var maximum := minf(frame.size.x - column - 64.0, 1080.0)
	var natural := maxf(speaker_label.get_minimum_size().x, hint_label.get_minimum_size().x)
	var body_font := text_label.get_theme_font("normal_font")
	var body_size := text_label.get_theme_font_size("normal_font_size")
	for line in text_label.get_parsed_text().split("\n"):
		natural = maxf(natural, body_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, body_size).x)
	for button in _choice_buttons:
		var face := button.get_theme_font("font")
		natural = maxf(natural, face.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x + 20.0)
	var width := minf(maximum, natural + dialog_panel.get_theme_stylebox("panel").get_minimum_size().x)
	dialog_panel.custom_minimum_size = Vector2.ZERO
	# Apply the width once so fit_content never wraps at a temporary width.
	dialog_panel.size = Vector2(width, 0.0)
	var left := 32.0 + column if printed else (frame.size.x + column - dialog_panel.size.x) * 0.5
	dialog_panel.position = Vector2(frame.position.x + left, frame.end.y - 18.0 - dialog_panel.size.y)
	_position_dialogue_portrait()


func _position_dialogue_portrait() -> void:
	dialogue_portrait.position = Vector2(dialog_panel.position.x - dialogue_portrait.size.x - 16.0,
		dialog_panel.get_global_rect().end.y - dialogue_portrait.size.y)


func dialog_active() -> bool:
	return dialog_panel.visible


## Plays a sequence of {s: speaker, t: text, choices?: [..], key?: String}.
## Emits dialogue_done(results) where results[key] = chosen index.
func play(seq: Array) -> void:
	if seq.is_empty():
		dialogue_done.emit({})
		return
	_seq = seq.duplicate(true)
	_seq_i = 0
	_results = {}
	_toast_t = 0.0
	toast.modulate.a = 0.0
	dialog_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_entry()


func _show_entry() -> void:
	var e: Dictionary = _seq[_seq_i]
	history.append(L.t("%s：%s") % [L.t(str(e.get("s", ""))), e.get("t", "")])
	if history.size() > 60:
		history.pop_front()
	var speaker := str(e.get("s", ""))
	speaker_label.text = speaker if e.get("fictional_portrait") != null else L.t(speaker)
	text_label.text = _paper_text(e.get("t", ""))
	if cambridge_portraits:
		_layout_dialogue_portrait()
		dialogue_portrait.show_entry(e)
	for b in _choice_buttons:
		b.release_focus()
		b.hide()
		b.queue_free()
	_choice_buttons.clear()
	var choices: Array = e.get("choices", [])
	var telegram_form: bool = e.get("key") in ["telegram", "reason"]
	choice_box.add_theme_constant_override("separation", 0 if telegram_form else 6)
	hint_label.text = L.t("［1–%d 或點擊］選擇") % choices.size() if choices.size() > 0 else L.t("［E／空白鍵／點擊］繼續")
	for i in choices.size():
		var b := _button("%d.  %s" % [i + 1, _paper_text(choices[i])])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if telegram_form:
			_style_telegram_choice(b)
		b.pressed.connect(_choose.bind(i))
		choice_box.add_child(b)
		_choice_buttons.append(b)
	if not _choice_buttons.is_empty():
		_choice_buttons[0].grab_focus()
	_refresh_hints()
	dialogue_entry.emit(str(e.get("s", "")))
	_layout_dialogue_portrait.call_deferred()


func _style_telegram_choice(button: Button) -> void:
	button.theme_type_variation = &"TelegramChoice"
	var line := StyleBoxFlat.new()
	line.bg_color = MenuPrint.PAPER
	line.border_color = MenuPrint.INK
	line.border_width_bottom = 1
	line.set_content_margin_all(10)
	var box: StyleBoxFlat = line.duplicate()
	box.set_border_width_all(2)
	box.draw_center = false
	button.add_theme_font_override("font", Fonts.paper_serif(font))
	button.add_theme_stylebox_override("normal", line)
	button.add_theme_stylebox_override("focus", box)
	var marked: StyleBoxFlat = box.duplicate()
	marked.draw_center = true
	for state in ["hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, marked)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, MenuPrint.INK)


func _choose(i: int) -> void:
	var e: Dictionary = _seq[_seq_i]
	history.append(L.t("你：%s") % str(e.choices[i]))
	if history.size() > 60:
		history.pop_front()
	_results[e.get("key", str(_seq_i))] = i
	if e.has("then"):
		# Branch: insert the follow-up lines for this choice.
		var follow: Array = e.then[i]
		for k in follow.size():
			_seq.insert(_seq_i + 1 + k, follow[k])
	_advance()


func _advance() -> void:
	_seq_i += 1
	if _seq_i >= _seq.size():
		dialog_panel.visible = false
		for b in _choice_buttons:
			b.release_focus()
			b.hide()
			b.queue_free()
		_choice_buttons.clear()
		dialogue_done.emit(_results)
		return
	_show_entry()


func _unhandled_input(event: InputEvent) -> void:
	if pause_enabled and event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _dialogue_input(event: InputEvent) -> void:
	if get_tree().paused or log_panel.visible or not dialog_panel.visible:
		return
	var accept := event.is_action_pressed("ui_accept")
	if accept:
		_held_dialogue_accepts.append(event)
	var e: Dictionary = _seq[_seq_i]
	var has_choices := e.has("choices")
	if has_choices and event is InputEventKey and event.pressed and not event.echo:
		var n: int = event.keycode - KEY_1
		if n >= 0 and n < e.choices.size():
			get_viewport().set_input_as_handled()
			_choose(n)
			return
	if has_choices:
		var selected := _choice_buttons.find(get_viewport().gui_get_focus_owner())
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			var step := 1 if event.is_action_pressed("ui_down") else -1
			_choice_buttons[posmod(maxi(selected, 0) + step, _choice_buttons.size())].grab_focus()
			get_viewport().set_input_as_handled()
		elif accept:
			get_viewport().set_input_as_handled()
			_choose(maxi(selected, 0))
	else:
		var adv := event.is_action_pressed("interact") or event.is_action_pressed("shutter") or accept
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			adv = true
		if adv:
			get_viewport().set_input_as_handled()
			_advance()


# ----------------------------------------------------------------------- Totality

func set_totality(visible_: bool, bb := "", strip_model := {}) -> void:
	tot_panel.visible = visible_
	tot_label.text = _paper_text(bb)
	tot_strip.visible = visible_ and not strip_model.is_empty()
	if not strip_model.is_empty():
		tot_strip.set_model(strip_model)
	if not visible_:
		callout.text = ""
		callout.modulate.a = 0.0
		callout.visible = false
		_callout_t = 0.0


## One-shot line under the totality panel; replaces any older callout.
func set_callout(text: String, seconds := 3.5) -> void:
	callout.text = text
	callout.visible = text != ""
	callout.modulate.a = 1.0 if text != "" else 0.0
	_callout_t = seconds if text != "" else 0.0
	if text != "":
		_append_history(L.t("・") + text)


func set_clock(text: String) -> void:
	clock_label.text = text
	_slips_visibility()
	if paper_hud:
		clock_label.visible = not text.is_empty()
		paper_layout.call()


# ------------------------------------------------------------------ Plate viewer

func _build_viewer(root: Control) -> void:
	viewer = PanelContainer.new()
	viewer.theme = Evidence.theme_for(Fonts.paper_serif(font), true)
	var viewer_style := Evidence.frame(Evidence.CREAM, Evidence.INK, 16)
	viewer.draw.connect(Evidence.rule.bind(viewer, Evidence.INK))
	# Two of the sixteen bottom margin pixels go back to the content: the left
	# column needs 870 px of the 900 at text scale 1.2 with the longest language,
	# and the columns are laid out from the top, so nothing else moves.
	viewer_style.content_margin_bottom = 14.0
	viewer.add_theme_stylebox_override("panel", viewer_style)
	viewer.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewer.visible = false
	root.add_child(viewer)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	viewer.add_child(h)
	# Left: thumbnails.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(458, 0)
	h.add_child(left)
	var plate_heading := _label(L.t("已沖洗的底片"), 24, Evidence.INK)
	plate_heading.theme_type_variation = "EvidenceHeading"
	left.add_child(plate_heading)
	left.add_child(_label(L.t("點選檢視；勾選要量測的底片。\n先依星像品質決定，再按「量測」。"), 16, Evidence.MUTED))
	reference_btn = Evidence.button(L.t("參考底片"))
	reference_btn.toggle_mode = true
	left.add_child(reference_btn)
	reference_panel = PanelContainer.new()
	reference_panel.visible = false
	reference_btn.toggled.connect(func(on):
		if on and reference_panel.get_child_count() == 0:
			_build_reference_plates()
		reference_panel.visible = on
		(reference_close_btn if on else reference_btn).grab_focus()
	)
	thumbs = GridContainer.new()
	thumbs.columns = 4
	thumbs.add_theme_constant_override("h_separation", 6)
	thumbs.add_theme_constant_override("v_separation", 6)
	left.add_child(thumbs)
	viewer_note = _rich(15)
	viewer_note.add_theme_color_override("default_color", Evidence.INK)
	left.add_child(viewer_note)
	# Middle: big plate + info.
	var mid := VBoxContainer.new()
	viewer_mid = mid
	mid.custom_minimum_size = Vector2(470, 0)
	h.add_child(mid)
	mic_caption = _label(L.t("夜裡的位置"), 13, Evidence.INK)
	mic_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mic_caption.hide()
	mid.add_child(mic_caption)
	plate_stage = Control.new()
	plate_stage.custom_minimum_size = Vector2(470, 460)
	mid.add_child(plate_stage)
	big_plate = TextureRect.new()
	big_plate.custom_minimum_size = Vector2(460, 460)
	big_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big_plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate_stage.add_child(big_plate)
	big_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_plate.gui_input.connect(_plate_gui_input)
	mic_overlay = Control.new()
	mic_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mic_overlay.clip_contents = true
	mic_overlay.visible = false
	plate_stage.add_child(mic_overlay)
	mic_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mic_overlay.draw.connect(_draw_micrometer)
	plate_stage.add_child(reference_panel)
	reference_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reference_panel.add_theme_stylebox_override("panel", Evidence.frame(Evidence.BLUE, Evidence.INK, 8))
	reference_panel.draw.connect(Evidence.rule.bind(reference_panel, Evidence.INK))
	blink_label = _label("", 15, Evidence.MUTED)
	blink_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blink_label.hide()
	mid.add_child(blink_label)
	plate_info = _rich(18)
	plate_info.add_theme_color_override("default_color", Evidence.INK)
	mid.add_child(plate_info)
	include_box = CheckBox.new()
	include_box.text = L.t("納入量測")
	Settings.track_font(include_box, 20)
	include_box.focus_mode = Control.FOCUS_ALL
	include_box.toggled.connect(func(on):
		if _viewer_sel >= 0 and not _viewer_locked:
			_viewer_sound("mark")
			plate_toggled.emit(_viewer_sel, on)
	)
	# A flow row, not a box: longer text in another language wraps onto a second
	# line instead of widening the middle column past the viewport.
	var plate_controls := HFlowContainer.new()
	mid.add_child(plate_controls)
	plate_controls.add_child(include_box)
	loupe_btn = Evidence.button(L.t("放大鏡 ×2"))
	loupe_btn.toggle_mode = true
	loupe_btn.tooltip_text = L.t("借用 Ashby 的放大鏡：點底片移動中心；聚焦此鍵時用右搖桿或方向鍵移動，再按一次收起。Q/E 或 L1/R1 切換放大鏡與閃爍比對按鍵。")
	loupe_btn.toggled.connect(_set_loupe)
	plate_controls.add_child(loupe_btn)
	blink_btn = Evidence.button(L.t("閃爍比對"))
	blink_btn.toggle_mode = true
	blink_btn.tooltip_text = L.t("每半秒比對同一區域；右搖桿或方向鍵移動。Q/E 或 L1/R1 切換放大鏡與閃爍比對按鍵。")
	blink_btn.toggled.connect(_set_blink)
	plate_controls.add_child(blink_btn)
	plate_notes_btn = Evidence.button(L.t("筆記本"))
	plate_notes_btn.toggle_mode = true
	plate_notes_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	plate_notes_btn.hide()
	mid.add_child(plate_notes_btn)
	plate_notes = _rich(18)
	plate_notes.add_theme_color_override("default_color", Evidence.INK)
	plate_notes.hide()
	mid.add_child(plate_notes)
	plate_notes_btn.toggled.connect(plate_notes.set_visible)
	# Keep the micrometer and its dial actions on their own row.
	var mic_bar := HBoxContainer.new()
	mid.add_child(mic_bar)
	mic_btn = Evidence.button(L.t("測微器"))
	mic_btn.toggle_mode = true
	mic_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mic_btn.tooltip_text = L.t("顯微測微器：把十字線對到參考星在日食底片上的位置。←／→（方向鍵／D-pad）每次 0.25 格，Shift 或 L2 微調 0.05 格；滑鼠可直接拖曳十字線。對好後按「記下讀數」或 A 鍵，這張底片才算量過。1 格 = 底片上 1 像素。")
	mic_btn.toggled.connect(_set_micrometer)
	mic_bar.add_child(mic_btn)
	blink_btn.focus_neighbor_bottom = blink_btn.get_path_to(mic_btn)
	plate_notes_btn.focus_neighbor_bottom = plate_notes_btn.get_path_to(mic_btn)
	# Keep the dial actions beside the toggle, with a full-width stack for the
	# reading choices and Record below it.
	var dial_row := HFlowContainer.new()
	dial_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mic_bar.add_child(dial_row)
	mic_readout = _label(L.t("讀數：0.00 格"), 16, Evidence.INK)
	mic_readout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dial_row.add_child(mic_readout)
	mic_compare_btn = Evidence.button(L.t("Measure again"))
	mic_compare_btn.pressed.connect(_compare_micrometer)
	dial_row.add_child(mic_compare_btn)
	mic_row = VBoxContainer.new()
	mic_row.visible = false
	mid.add_child(mic_row)
	mic_first_btn = Evidence.button("")
	mic_second_btn = Evidence.button("")
	var choices := ButtonGroup.new()
	for button in [mic_first_btn, mic_second_btn]:
		button.toggle_mode = true
		button.button_group = choices
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mic_row.add_child(button)
	mic_first_btn.add_theme_color_override("font_color", Evidence.GREEN_INK)
	mic_record_btn = Evidence.button(L.t("記下讀數"))
	mic_record_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mic_record_btn.pressed.connect(_record_micrometer)
	mic_row.add_child(mic_record_btn)
	mic_first_btn.focus_neighbor_bottom = mic_first_btn.get_path_to(mic_second_btn)
	mic_second_btn.focus_neighbor_top = mic_second_btn.get_path_to(mic_first_btn)
	mic_second_btn.focus_neighbor_bottom = mic_second_btn.get_path_to(mic_record_btn)
	mic_first_btn.pressed.connect(func(): _choose_micrometer(_mic_first))
	mic_second_btn.pressed.connect(func(): _choose_micrometer(_mic_second))
	mic_note = _label(L.t("位移為示意放大；真實的位移比一個星點還小得多。"), 14, Evidence.MUTED)
	mic_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mic_note.visible = false
	mid.add_child(mic_note)
	# Right: chart + actions.
	var right := VBoxContainer.new()
	_viewer_right = right
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	h.add_child(right)
	var deflection_header := _label(L.t("星光偏折（太陽邊緣，角秒）"), 22, Evidence.INK)
	deflection_header.theme_type_variation = "EvidenceHeading"
	deflection_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(deflection_header)
	deflection_header.resized.connect(_layout_viewer.call_deferred)
	viewer_rule = _rich(15)
	viewer_rule.add_theme_color_override("default_color", Evidence.INK)
	viewer_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	viewer_rule.visible = false
	right.add_child(viewer_rule)
	viewer_rule.resized.connect(_layout_viewer.call_deferred)
	chart = preload("res://scripts/chart.gd").new()
	chart.engraved = true
	chart_scroll = ScrollContainer.new()
	chart_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chart_scroll.focus_mode = Control.FOCUS_ALL
	chart_scroll.custom_minimum_size = Vector2(560, 420)
	right.add_child(chart_scroll)
	chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart_scroll.add_child(chart)
	chart_scroll.get_v_scroll_bar().value_changed.connect(func(_value): chart.queue_redraw())
	chart_scroll.resized.connect(_layout_viewer.call_deferred)
	chart_scroll.resized.connect(chart.queue_redraw)
	chart_scroll.resized.connect(chart.update_minimum_size)
	viewer_steps = _rich(16)
	viewer_steps.add_theme_color_override("default_color", Evidence.INK)
	right.add_child(viewer_steps)
	var btns := GridContainer.new()
	btns.columns = 2
	btns.add_theme_constant_override("h_separation", 10)
	btns.add_theme_constant_override("v_separation", 10)
	right.add_child(btns)
	measure_btn = Evidence.button(L.t("量測所選底片"))
	measure_btn.pressed.connect(func():
		_viewer_sound("measure")
		measure_pressed.emit()
	)
	btns.add_child(measure_btn)
	reselect_btn = Evidence.button(L.t("重新選片"))
	reselect_btn.pressed.connect(func():
		_viewer_sound("mark")
		reselect_pressed.emit()
	)
	btns.add_child(reselect_btn)
	report_btn = Evidence.button(L.t("向 Eddington 報告 →"))
	report_btn.pressed.connect(func(): report_pressed.emit())
	btns.add_child(report_btn)
	var close := Evidence.button(L.t("離開桌子"))
	close.pressed.connect(func(): viewer_closed.emit())
	btns.add_child(close)
	# Wrap and share the column width: a long label must not widen the grid and
	# push the column past the viewport.
	for b: Button in [measure_btn, reselect_btn, report_btn, close]:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var model_note := _label(L.t("示意模擬資料：數值為遊戲模型，不是 1919 年的實際量測。"), 15, Evidence.MUTED)
	model_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(model_note)
	viewer.resized.connect(_layout_viewer)
	get_viewport().size_changed.connect(_layout_viewer)
	mid.minimum_size_changed.connect(_layout_viewer.call_deferred)
	_layout_viewer()


func _layout_viewer() -> void:
	# Deferred layout signals can arrive after replay detaches the old scene.
	if not is_inside_tree():
		return
	var window_height := float(get_viewport().get_window().size.y)
	var growth := clampf((window_height - 720.0) / 360.0, 0.0, 1.0)
	var extra := minf(76.0 * growth, maxf(0.0, get_viewport().get_visible_rect().size.x - 1556.0 + 32.0 * growth))
	chart_scroll.custom_minimum_size.x = 560.0 - 32.0 * growth
	viewer_mid.custom_minimum_size.x = 470.0 + extra
	# Give the two reading choices, Record, and the note room below the plate.
	var plate_height := (340.0 if not is_nan(_mic_second) else 460.0) + extra
	if mic_caption.visible:
		plate_height -= mic_caption.get_combined_minimum_size().y + viewer_mid.get_theme_constant("separation")
	if plate_notes_btn.visible:
		var available := get_viewport().get_visible_rect().size.y - viewer.get_theme_stylebox("panel").get_minimum_size().y
		for control: Control in viewer_mid.get_children():
			if control != plate_stage and control.visible:
				available -= control.get_combined_minimum_size().y + viewer_mid.get_theme_constant("separation")
		plate_height = minf(plate_height, available)
	plate_stage.custom_minimum_size = Vector2(470.0 + extra, plate_height)
	big_plate.custom_minimum_size = Vector2(460.0 + extra, plate_height)
	chart_scroll.custom_minimum_size.y = 280.0 if _viewer_reporting else 420.0 + 160.0 * growth
	_fit_chart_height()
	_fit_chart_width()


## Fit the chart viewport; its content keeps the height needed by measured rows.
func _fit_chart_height() -> void:
	if _viewer_right == null:
		return
	var room := get_viewport().get_visible_rect().size.y - 30.0
	var labels := 0.0
	var shown := 0
	for c: Control in _viewer_right.get_children():
		if c == chart_scroll or not c.visible:
			continue
		labels += c.get_combined_minimum_size().y
		shown += 1
	labels += 10.0 * maxi(shown, 1)
	chart_scroll.custom_minimum_size.y = minf(chart_scroll.custom_minimum_size.y, maxf(280.0, room - labels))
	if _viewer_reporting and dialog_panel != null and dialog_panel.visible:
		var above_dialogue := dialog_panel.get_global_rect().position.y - chart_scroll.get_global_rect().position.y - 8.0
		chart_scroll.custom_minimum_size.y = minf(chart_scroll.custom_minimum_size.y, above_dialogue)


## The same for width: the thumbnails and the plate columns keep their size, and
## the chart takes up the slack when the two columns beside it grow.
func _fit_chart_width() -> void:
	if _viewer_right == null or chart == null:
		return
	var row := _viewer_right.get_parent() as HBoxContainer
	var others := 0.0
	var columns := 0
	for c: Control in row.get_children():
		if c != _viewer_right:
			others += c.get_combined_minimum_size().x
			columns += 1
	others += row.get_theme_constant("separation") * maxi(columns, 1)
	var room := get_viewport().get_visible_rect().size.x - 32.0 - others
	chart_scroll.custom_minimum_size.x = minf(chart_scroll.custom_minimum_size.x, maxf(480.0, room))


func _build_reference_plates() -> void:
	var card := VBoxContainer.new()
	reference_panel.add_child(card)
	var examples := HBoxContainer.new()
	examples.add_theme_constant_override("separation", 4)
	card.add_child(examples)
	var captions := [L.t("星點清楚：小而圓"), L.t("拖長：每顆星都拉成同方向的短線（時鐘走速不準）"), L.t("起霧：雲光蓋住，星點淡、數得到的少")]
	var kinds := ["sharp", "trailed", "fogged"]
	for i in kinds.size():
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = 144
		examples.add_child(column)
		var image := TextureRect.new()
		image.custom_minimum_size = Vector2(144, 144)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.texture = preload("res://scripts/plate_render.gd").render_example(kinds[i])
		column.add_child(image)
		var caption_label := _label(captions[i], 15, Evidence.INK)
		caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(caption_label)
	card.add_child(_label(L.t("示意圖，不是你的底片。"), 15, Evidence.INK))
	reference_close_btn = Evidence.button(L.t("收起參考"))
	reference_close_btn.pressed.connect(func(): reference_btn.button_pressed = false)
	card.add_child(reference_close_btn)


func _set_loupe(on: bool) -> void:
	if not on and blink_btn.button_pressed:
		_set_blink(false)
	if on and _plate_texture != null:
		var center := _plate_texture.get_size() * 0.5
		var start_at_star := loupe_start.x >= 0.0 and loupe_start.y >= 0.0
		_show_loupe(loupe_start if start_at_star else center)
		if start_at_star:
			var zoom := big_plate.texture as AtlasTexture
			var region := zoom.region
			var plate_center := _plate_texture.get_size() * 0.5
			# Rect2 includes its top and left edges; trim that edge if clamping puts the Sun there.
			if region.position.x == plate_center.x and loupe_start.x > plate_center.x:
				region.position.x += 1.0
				region.size.x -= 1.0
			elif region.end.x == plate_center.x and loupe_start.x < plate_center.x:
				region.size.x -= 1.0
			elif region.position.y == plate_center.y and loupe_start.y > plate_center.y:
				region.position.y += 1.0
				region.size.y -= 1.0
			elif region.end.y == plate_center.y and loupe_start.y < plate_center.y:
				region.size.y -= 1.0
			zoom.region = region
	else:
		loupe_btn.set_pressed_no_signal(false)
		big_plate.texture = _plate_texture


func _show_loupe(center: Vector2) -> void:
	var half := _plate_texture.get_size() * 0.5
	_loupe_center = center.clamp(half * 0.5, _plate_texture.get_size() - half * 0.5)
	var zoom := AtlasTexture.new()
	zoom.atlas = _plate_texture
	zoom.region = Rect2(_loupe_center - half * 0.5, half)
	big_plate.texture = zoom
	if blink_btn.button_pressed:
		_update_blink()


func _set_blink(on: bool) -> void:
	blink_btn.set_pressed_no_signal(on)
	_blink_elapsed = 0.0
	_blink_oxford = false
	blink_label.visible = on
	if on:
		_viewer_sound("blink")
		_blink_had_loupe = loupe_btn.button_pressed
		if not _blink_had_loupe:
			loupe_btn.set_pressed_no_signal(true)
			_set_loupe(true)
		_update_blink()
	elif loupe_btn.button_pressed:
		if _blink_had_loupe:
			big_plate.texture.atlas = _plate_texture
		else:
			_set_loupe(false)


func _update_blink() -> void:
	big_plate.texture.atlas = _comparison_texture if _blink_oxford else _plate_texture
	blink_label.text = L.t("牛津（無日）") if _blink_oxford else L.t("第 %d 號（全食）・位移已放大（示意）") % _viewer_plates[_viewer_sel].number


# ------------------------------------------------------- Micrometer (arc C)

## The reference star's undisplaced position, in full-plate texture pixels.
func _mic_star_point() -> Vector2:
	var center := Vector2(PlateRender.SIZE, PlateRender.SIZE) * 0.5
	if loupe_start.x >= 0.0 and loupe_start.y >= 0.0:
		return loupe_start
	return center + Vector2(PlateRender.SUN_PX, 0.0)


func _mic_dir() -> Vector2:
	var d := _mic_star_point() - Vector2(PlateRender.SIZE, PlateRender.SIZE) * 0.5
	return d.normalized() if d.length() > 0.001 else Vector2.RIGHT


## [origin, drawn, region] for the plate as shown: the same mapping the click
## handler uses, valid both zoomed (AtlasTexture) and unzoomed.
func _plate_geometry() -> Array:
	var tex := big_plate.texture
	var shown: Vector2 = tex.get_size() if tex != null else Vector2(PlateRender.SIZE, PlateRender.SIZE)
	if shown.x <= 0.0 or shown.y <= 0.0:
		shown = Vector2(PlateRender.SIZE, PlateRender.SIZE)
	var drawn := shown * minf(big_plate.size.x / shown.x, big_plate.size.y / shown.y)
	var origin := (big_plate.size - drawn) * 0.5
	var region := Rect2(Vector2.ZERO, _plate_texture.get_size())
	if tex is AtlasTexture:
		region = tex.region
	return [origin, drawn, region]


func _plate_to_local(p: Vector2) -> Vector2:
	var g := _plate_geometry()
	return g[0] + (p - g[2].position) / g[2].size * g[1]


func _local_to_plate(local: Vector2) -> Vector2:
	var g := _plate_geometry()
	return g[2].position + (local - g[0]) / g[1] * g[2].size


func _set_micrometer(on: bool) -> void:
	mic_btn.set_pressed_no_signal(on)
	var has_plate: bool = _viewer_sel >= 0 and _viewer_sel < _viewer_plates.size() and _plate_texture != null
	if on and (has_plate == false or _viewer_reporting):
		on = false
	micrometer_on = on
	if on:
		_mic_had_loupe = loupe_btn.button_pressed
		if not _mic_had_loupe:
			loupe_btn.set_pressed_no_signal(true)
			_set_loupe(true)
		elif loupe_start.x >= 0.0 and loupe_start.y >= 0.0:
			_show_loupe(loupe_start)
		_sync_micrometer()
	else:
		_mic_first = NAN
		_mic_second = NAN
		_mic_dragging = false
		_mic_repeat_left = 0.0
		if not _mic_had_loupe and loupe_btn.button_pressed:
			_set_loupe(false)
	mic_overlay.visible = micrometer_on
	mic_caption.visible = micrometer_on
	mic_row.visible = micrometer_on
	mic_note.visible = micrometer_on
	_sync_micrometer_controls()
	if micrometer_on and not mic_record_btn.disabled:
		mic_record_btn.grab_focus()
	mic_overlay.queue_redraw()


## Take the crosshair from the selected plate's saved reading (0 if unread).
func _sync_micrometer() -> void:
	_mic_first = NAN
	_mic_second = NAN
	micrometer_px = 0.0
	if _viewer_sel >= 0 and _viewer_sel < _viewer_plates.size():
		var p: Dictionary = _viewer_plates[_viewer_sel]
		if p.get("read", false) and not is_nan(float(p.get("reading", 0.0))):
			micrometer_px = maxf(float(p.reading), 0.0)
	_update_micrometer()


func _sync_micrometer_controls() -> void:
	if mic_btn == null:
		return
	var has_plate: bool = _viewer_sel >= 0 and _plate_texture != null
	mic_btn.disabled = _viewer_reporting or not has_plate
	var editable: bool = not mic_btn.disabled and not (_viewer_locked and _viewer_plates[_viewer_sel].get("read", false))
	var second_pass := not is_nan(_mic_first) and is_nan(_mic_second)
	var comparing := not is_nan(_mic_second)
	var reveal_changed := mic_first_btn.visible != comparing
	mic_record_btn.visible = not second_pass
	mic_record_btn.disabled = not editable or second_pass
	mic_readout.visible = micrometer_on and not comparing
	mic_compare_btn.visible = micrometer_on and editable and not comparing
	mic_compare_btn.text = L.t("Compare readings") if second_pass else L.t("Measure again")
	mic_first_btn.visible = comparing
	mic_second_btn.visible = comparing
	if comparing:
		mic_first_btn.text = L.t("Use first reading: %.2f divisions") % _mic_first
		mic_second_btn.text = L.t("Use second reading: %.2f divisions") % _mic_second
	mic_record_btn.focus_neighbor_top = mic_record_btn.get_path_to(
		mic_second_btn if comparing else mic_compare_btn) if editable else NodePath()
	mic_compare_btn.focus_neighbor_bottom = NodePath() if second_pass else mic_compare_btn.get_path_to(mic_record_btn)
	if micrometer_on and has_plate and not _viewer_reporting and is_nan(_mic_first) and not _viewer_plates[_viewer_sel].get("read", false):
		mic_note.text = L.t("把十字線對準參考星，再按「記下讀數」。")
		mic_note.add_theme_color_override("font_color", Evidence.INK)
	else:
		mic_note.text = L.t("位移為示意放大；真實的位移比一個星點還小得多。")
		mic_note.add_theme_color_override("font_color", Evidence.MUTED)
	if reveal_changed:
		_layout_viewer()


func _update_micrometer() -> void:
	mic_readout.text = L.t("讀數：%.2f 格") % micrometer_px
	mic_overlay.queue_redraw()


func _compare_micrometer() -> void:
	if is_nan(_mic_first):
		_mic_first = micrometer_px
		micrometer_px = 0.0
		_mic_dragging = false
		_mic_repeat_left = 0.0
		_sync_micrometer_controls()
	else:
		_mic_second = micrometer_px
		_sync_micrometer_controls()
		mic_second_btn.button_pressed = true
		mic_second_btn.grab_focus()
	_update_micrometer()


func _choose_micrometer(reading: float) -> void:
	micrometer_px = reading
	_update_micrometer()
	mic_record_btn.grab_focus()


func _mic_dial_focused() -> bool:
	return is_nan(_mic_second) and (
		mic_record_btn.has_focus() or mic_btn.has_focus() or mic_compare_btn.has_focus())


## The player's setting: drag, arrow, or bot, all land here.
func set_micrometer_reading(px: float) -> void:
	if not micrometer_on or _viewer_sel < 0 or not is_nan(_mic_second):
		return
	var limit: float = PlateRender.SIZE
	var next := clampf(px, 0.0, limit)
	if next == micrometer_px:
		return
	micrometer_px = next
	var now := Time.get_ticks_msec()
	if now - _mic_last_tick_ms >= 50:
		_mic_last_tick_ms = now
		_viewer_sound("tick")
	_update_micrometer()


func _mic_fine() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.5


func _nudge_micrometer(direction: float, fine: bool) -> void:
	if _viewer_reporting:
		return
	set_micrometer_reading(micrometer_px + direction * (0.05 if fine else 0.25) * Settings.mic_step)


func _record_micrometer() -> void:
	if not micrometer_on or mic_record_btn.disabled:
		return
	_viewer_sound("mark")
	reading_set.emit(_viewer_sel, micrometer_px)
	if not Settings.reduced_motion:
		var thumb := thumbs.get_child(_viewer_sel + 1) as Button
		thumb.modulate = Color(1.5, 1.5, 1.5)
		thumb.create_tween().tween_property(thumb, "modulate", Color.WHITE, 0.3)
	for i in _viewer_plates.size():
		var plate: Dictionary = _viewer_plates[i]
		if plate.included and plate.usable and not plate.get("read", false):
			thumbs.get_child(i + 1).grab_focus()
			return
	(report_btn if _viewer_locked else measure_btn).grab_focus()


func _mic_drag_to(local: Vector2) -> void:
	var plate_point := _local_to_plate(local)
	set_micrometer_reading((plate_point - _mic_star_point()).dot(_mic_dir()))


func _mic_window_unit_px(one_px: Vector2) -> float:
	var window_scale := float(get_window().size.y) / get_viewport().get_visible_rect().size.y
	return one_px.length() * window_scale


static func _mic_tick_step(window_unit_px: float, minimum_pitch := 5.0) -> int:
	var decade := 1
	while window_unit_px * float(decade * 10) < minimum_pitch:
		decade *= 10
	for multiple in [1, 2, 5]:
		if window_unit_px * float(decade * multiple) >= minimum_pitch:
			return decade * multiple
	return decade * 10


func _draw_micrometer() -> void:
	if not micrometer_on or _viewer_sel < 0 or _plate_texture == null:
		return
	var star := _mic_star_point()
	var dir := _mic_dir()
	var night := _plate_to_local(star)
	var one_px := _plate_to_local(star + dir) - night
	if one_px.length() < 0.001:
		return
	var along := one_px.normalized()
	var across := along.orthogonal()
	var window_unit_px := _mic_window_unit_px(one_px)
	var step := _mic_tick_step(window_unit_px)
	var label_step := maxi(10, _mic_tick_step(window_unit_px, 16.0))
	# Offset the ruler from the evidence; keep zero aligned with the blue circle.
	var ruler_zero := night + across * 24.0
	const MAJOR_TICK_LENGTH := 16.0
	mic_overlay.draw_line(ruler_zero - one_px * 14.0, ruler_zero + one_px * 70.0,
		Color(Evidence.CREAM, 0.35), 1.0, true)
	# Thin out graduations in screen space, including the window's canvas stretch.
	for unit in range(-14, 71):
		if unit % step != 0:
			continue
		var tick := ruler_zero + one_px * float(unit)
		var major := unit % label_step == 0
		var half_length := MAJOR_TICK_LENGTH * 0.5 if major else 3.0
		mic_overlay.draw_line(tick - across * half_length, tick + across * half_length,
			Color(Evidence.CREAM, 0.60), 1.0, true)
		if major:
			_draw_micrometer_text(tick + across * 11.0 + Vector2(0, 6), str(unit), 18)
	var comparing := not is_nan(_mic_second)
	mic_overlay.draw_arc(night, 5.0, 0.0, TAU, 20, Color(0.74, 0.84, 0.96, 0.85), 1.0, true)
	var cross := _plate_to_local(star + dir * micrometer_px)
	var arm := 16.0 if Settings.mic_large_cross else 9.0
	var width := 2.5 if Settings.mic_large_cross else 1.5
	for axis in [across, along]:
		mic_overlay.draw_line(cross - axis * arm, cross + axis * arm, Evidence.CREAM, width + 2.0, true)
	for axis in [across, along]:
		mic_overlay.draw_line(cross - axis * arm, cross + axis * arm, Evidence.RED_INK, width, true)
	if comparing:
		# Keep the lanes on the star side, with the outer lane beyond the crosshair.
		var first := ruler_zero + one_px * _mic_first - across * 2.0
		var second := ruler_zero + one_px * _mic_second - across * 43.0
		mic_overlay.draw_line(first, first - across * MAJOR_TICK_LENGTH,
			MIC_FIRST_COLOR, 3.5 if mic_first_btn.button_pressed else 2.0, true)
		mic_overlay.draw_line(second, second - across * MAJOR_TICK_LENGTH,
			Evidence.CREAM, 3.5 if mic_second_btn.button_pressed else 2.0, true)
	else:
		var index := cross + across * 14.0
		mic_overlay.draw_polyline(PackedVector2Array([index - across * 3.0 - along * 3.0,
			index, index - across * 3.0 + along * 3.0]), Evidence.CREAM, 1.5, true)


func _draw_micrometer_text(origin: Vector2, text: String, points: int) -> void:
	var serif := viewer.get_theme_default_font()
	var px := Settings.fs(points)
	# The ruler can pass over a bright star on the photograph.
	mic_overlay.draw_string_outline(serif, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Evidence.INK)
	mic_overlay.draw_string(serif, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Evidence.CREAM)


func _plate_gui_input(event: InputEvent) -> void:
	if _viewer_reporting or _plate_texture == null:
		return
	# With the micrometer on, the plate is a dial: drag sets the crosshair.
	if micrometer_on and _viewer_sel >= 0:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mic_dragging = true
				if _mic_dragging:
					_mic_drag_to(event.position)
			else:
				_mic_dragging = false
			big_plate.accept_event()
			return
		if event is InputEventMouseMotion and _mic_dragging:
			_mic_drag_to(event.position)
			big_plate.accept_event()
			return
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var g := _plate_geometry()
	var drawn: Vector2 = g[1]
	var local: Vector2 = event.position - g[0]
	if not Rect2(Vector2.ZERO, drawn).has_point(local):
		return
	var region: Rect2 = g[2]
	loupe_btn.set_pressed_no_signal(true)
	_show_loupe(region.position + local / drawn * region.size)
	big_plate.accept_event()


func open_viewer(plates: Array, comparison_tex: Texture2D, textures: Array, locked: bool) -> void:
	_set_micrometer(false)
	_set_loupe(false)
	plate_notes_btn.button_pressed = false
	_comparison_texture = comparison_tex
	set_viewer_report(false)
	if _viewer_sfx.is_empty():
		_build_viewer_sfx()
	viewer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_viewer_plates = plates
	for c in thumbs.get_children():
		c.queue_free()
	var comp := _thumb(comparison_tex, L.t("牛津比對片"))
	comp.pressed.connect(_select_plate.bind(-2, comparison_tex))
	thumbs.add_child(comp)
	var previous := comp
	for i in plates.size():
		var b := _thumb(textures[i], _thumb_text(i))
		b.pressed.connect(_select_plate.bind(i, textures[i]))
		thumbs.add_child(b)
		if (i + 1) % thumbs.columns != 0:
			previous.focus_neighbor_right = previous.get_path_to(b)
			b.focus_neighbor_left = b.get_path_to(previous)
		previous = b
	comp.grab_focus()
	set_viewer_locked(locked)
	if plates.size() > 0:
		_select_plate(0, textures[0], false)
	else:
		_select_plate(-2, comparison_tex, false)


static func _wav(samples: PackedFloat32Array, rate := 22050, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -0.8, 0.8) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	wav.loop_end = samples.size()
	return wav


func _build_viewer_sfx() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1919
	var rate := 22050
	for name in ["plate", "blink", "mark", "measure"]:
		var duration: float = {"plate": 0.16, "blink": 0.09, "mark": 0.07, "measure": 0.9}[name]
		var samples := PackedFloat32Array()
		samples.resize(int(duration * rate))
		var previous_noise := 0.0
		for i in samples.size():
			var t := float(i) / rate
			match name:
				"plate":
					# A single low contact as the plate settles into its seat.
					samples[i] = (0.48 * sin(TAU * 180.0 * t) + 0.21 * sin(TAU * 380.0 * t)) * exp(-34.0 * t)
				"blink":
					# A soft, short flick when comparison is switched on.
					var attack := minf(t / 0.004, 1.0)
					samples[i] = attack * (0.42 * sin(TAU * 950.0 * t) + 0.2 * sin(TAU * 1470.0 * t)) * exp(-58.0 * t)
				"mark":
					var noise := rng.randf_range(-1.0, 1.0)
					samples[i] = 0.35 * (noise - previous_noise) * exp(-90.0 * t)
					previous_noise = noise
				"measure":
					var click := i / 2205
					var click_t := float(i % 2205) / rate
					if click_t < 0.008:
						var burst := 0.32 * rng.randf_range(-1.0, 1.0) + 0.25 * sin(TAU * 1600.0 * click_t)
						samples[i] = burst * exp(-400.0 * click_t) * (1.2 if click == 8 else 1.0)
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		player.stream = _wav(samples, rate)
		player.volume_db = -9.0
		add_child(player)
		_viewer_sfx[name] = player
	# Reuse the short mark click at a fixed, quieter level.
	var tick := AudioStreamPlayer.new()
	tick.bus = "SFX"
	tick.stream = _viewer_sfx["mark"].stream
	tick.pitch_scale = 1.0
	tick.volume_db = -11.0
	add_child(tick)
	_viewer_sfx["tick"] = tick


func _viewer_sound(name: String) -> void:
	_viewer_sfx[name].play()
	viewer_sfx_log.append(name)


func _exit_tree() -> void:
	for player in _viewer_sfx.values():
		player.stop()


func _thumb(tex: Texture2D, text: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(100, 122)
	b.accessibility_name = text
	# Keep the image and caption on their paper mount, with an ink focus ring.
	for state in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, viewer.theme.get_stylebox("normal", "Button"))
	b.add_theme_stylebox_override("focus", viewer.theme.get_stylebox("focus", "CheckBox"))
	b.focus_mode = Control.FOCUS_ALL
	var card := VBoxContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_left = 6
	card.offset_right = -6
	card.offset_top = 6
	card.offset_bottom = -6
	var image := TextureRect.new()
	image.name = "PlateImage"
	image.texture = tex
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(image)
	var caption := _label(text, 14, Evidence.INK)
	caption.name = "PlateCaption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Explicit phrase breaks are fitted to the card width below.
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD
	card.add_child(caption)
	card.resized.connect(_fit_thumb_caption.bind(b))
	caption.theme_changed.connect(_fit_thumb_caption.bind(b))
	return b


func _fit_thumb_caption(button: Button) -> void:
	var card: VBoxContainer = button.get_child(0)
	var caption: Label = card.get_child(1)
	var text := button.accessibility_name
	var font := caption.get_theme_font("font")
	var px := caption.get_theme_font_size("font_size")
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > card.size.x:
		var marks := text.find(" ✓")
		if marks >= 0:
			text = text.substr(0, marks) + "\n" + text.substr(marks + 1)
		else:
			var lines := PackedStringArray([""])
			for word in text.split(" "):
				var line := lines[-1] + (" " if lines[-1] != "" else "") + word
				if lines[-1] != "" and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > card.size.x:
					lines.append(word)
				else:
					lines[-1] = line
			text = "\n".join(lines)
	caption.text = text


func _thumb_text(i: int) -> String:
	var p: Dictionary = _viewer_plates[i]
	return L.t("第 %d 號%s%s") % [p.number, " ✓" if p.included else "", L.t(" ✓讀") if p.get("read", false) else ""]


func refresh_thumbs() -> void:
	var kids := thumbs.get_children()
	for i in _viewer_plates.size():
		if i + 1 < kids.size():
			kids[i + 1].accessibility_name = _thumb_text(i)
			_fit_thumb_caption(kids[i + 1])
	_refresh_viewer_steps()
	_sync_micrometer_controls()


func _refresh_viewer_steps() -> void:
	var total := 0
	var read := 0
	for p in _viewer_plates:
		if p.included and p.usable:
			total += 1
			if p.get("read", false):
				read += 1
	var current := 0 if not _viewer_locked else 1
	if _viewer_reporting or (_viewer_locked and total > 0 and read == total):
		current = 2
	var steps := [L.t("① 選片"), L.t("② 測微器讀數 %d/%d") % [read, total], L.t("③ 向 Eddington 報告")]
	steps[current] = "[b][color=#%s]%s[/color][/b]" % [Evidence.INK.to_html(false), steps[current]]
	viewer_steps.text = " → ".join(steps)


func _select_plate(i: int, tex: Texture2D, sound := true) -> void:
	if _viewer_reporting and sound:
		return
	if sound and (i >= 0 or i == -2):
		_viewer_sound("plate")
	_set_loupe(false)
	if i != _viewer_sel or _viewer_reporting:
		plate_notes_btn.button_pressed = false
	plate_notes_btn.visible = i >= 0 and not _viewer_reporting
	_viewer_sel = i
	_plate_texture = tex
	_set_loupe(false)
	blink_btn.disabled = _viewer_reporting or i < 0 or tex == null or _comparison_texture == null
	if i >= 0:
		var plate: Dictionary = _viewer_plates[i]
		blink_btn.disabled = blink_btn.disabled or plate.sunlit or plate.duration < 0.5 or plate.get("stars", 0) == 0
	if i < 0 and micrometer_on:
		_set_micrometer(false)
	if i >= 0 and micrometer_on:
		_sync_micrometer()
		if _plate_texture != null:
			loupe_btn.set_pressed_no_signal(true)
			_set_loupe(true)
	_sync_micrometer_controls()
	if i == -2:
		plate_info.text = L.t("[b]牛津比對底片[/b]（1919 年 1 月，同一具望遠鏡、同一片星場，夜間拍攝）\n沒有太陽的星位置。日食底片上的星若被太陽重力偏折，會相對這裡向外移。")
		if comparison_recall != "":
			plate_info.text += "\n[i]%s[/i]" % comparison_recall
		include_box.visible = false
		return
	include_box.visible = not _viewer_reporting
	var p: Dictionary = _viewer_plates[i]
	include_box.set_pressed_no_signal(p.included)
	include_box.disabled = _viewer_locked
	var lines := []
	lines.append(L.t("[b]第 %d 號底片[/b]　曝光 %.1f 秒（全食第 %d 秒開始）") % [p.number, p.duration, int(p.start)])
	var notes := []
	if not p.sunlit and p.duration >= 0.5 and p.has("stars"):
		var stars_line := L.t("可辨識的星點：%d 顆") % p.stars
		notes.append("[color=#e88]%s[/color]" % stars_line if p.stars < 5 else stars_line)
	if not p.sunlit and p.get("sky_read", "") != "":
		notes.append(Content.totality_read_night(p.sky_read))
	if not p.sunlit and p.duration >= 0.5 and drive_note != "":
		notes.append(drive_note)
	if p.sunlit:
		notes.append(L.t("[color=#e88]第三接觸時快門仍開著——陽光回來，整張過曝。[/color]"))
	if p.duration < 0.5:
		notes.append(L.t("[color=#e88]幾乎沒有曝光。[/color]"))
	if _viewer_locked:
		match p.get("quality", ""):
			"good":
				notes.append(L.t("星像清楚。"))
			"poor":
				notes.append(L.t("[color=#fd8]可量，但星像拖長或被雲霧蓋住。[/color]"))
	if _viewer_locked and p.included and p.usable and p.get("read", false) and measurement_of.is_valid():
		var m: Dictionary = measurement_of.call(p)
		lines.append(L.t("讀數 [b]%.2f 格[/b]：量得偏折：[b]%.2f″ ± %.2f″[/b]") % [p.reading, m.value, m.sigma])
	elif _viewer_locked and p.included and p.usable and p.get("read", false):
		lines.append(L.t("已記下讀數：%.2f 格。") % p.reading)
	elif _viewer_locked and p.included and p.usable:
		lines.append(L.t("[color=#fd8]這張還沒讀數——用測微器對好參考星再記下，才會算進結果。[/color]"))
	elif _viewer_locked and p.included and not p.usable:
		notes.append(L.t("[color=#e88]可辨識的星不足五顆，無法同時解出比例尺與偏折。[/color]"))
	plate_info.text = _evidence_ink("\n".join(lines))
	plate_notes.text = _evidence_ink("\n".join(notes))
	if not blink_btn.disabled and not blink_hint_seen:
		plate_info.text += L.t("\n按「閃爍比對」：同一顆星，在兩張底片上跳一下——那一跳就是要量的東西。\n位移已放大，方便肉眼看見；真正的量測用顯微測微器。")
		blink_hint_seen = true
		blink_hint_shown.emit()
	if sound and not _viewer_selected_with_mouse:
		if micrometer_on and not mic_record_btn.disabled:
			mic_record_btn.grab_focus()
		else:
			(mic_btn if blink_btn.disabled else blink_btn).grab_focus()


func set_viewer_locked(locked: bool) -> void:
	var focused := get_viewport().gui_get_focus_owner() as BaseButton
	var action_focused := focused in [measure_btn, reselect_btn, report_btn, include_box]
	_viewer_locked = locked
	_refresh_viewer_steps()
	measure_btn.disabled = locked
	reselect_btn.disabled = not locked or _viewer_reporting
	report_btn.disabled = not locked or _viewer_reporting
	include_box.disabled = locked
	mic_btn.disabled = _viewer_reporting or _viewer_sel < 0 or _plate_texture == null
	_sync_micrometer_controls()
	if action_focused and focused.disabled and not _viewer_reporting:
		(reselect_btn if locked else measure_btn).grab_focus()
	if _viewer_sel >= 0 and _viewer_sel < _viewer_plates.size():
		_select_plate(_viewer_sel, _plate_texture, false)


func set_viewer_report(reporting: bool) -> void:
	_viewer_reporting = reporting
	chart_scroll.scroll_vertical = 0
	if reporting:
		_set_loupe(false)
	viewer_rule.visible = reporting and viewer_rule.text != ""
	# Keep every viewer control out of dialogue focus navigation.
	for button in viewer.find_children("*", "BaseButton", true, false):
		button.disabled = reporting
		button.focus_mode = Control.FOCUS_NONE if reporting else Control.FOCUS_ALL
	report_btn.get_parent().visible = not reporting
	reference_btn.visible = not reporting
	loupe_btn.visible = not reporting
	blink_btn.visible = not reporting
	mic_btn.visible = not reporting
	if reporting:
		_set_micrometer(false)
	mic_row.visible = micrometer_on
	mic_note.visible = micrometer_on
	# Leave room for the five-reason dialogue at 1600×900 with large text, once
	# the rule above has taken its place in the column.
	_layout_viewer()
	reference_btn.set_pressed_no_signal(false)
	reference_panel.hide()
	set_viewer_locked(true if reporting else _viewer_locked)
	include_box.visible = not reporting and _viewer_sel >= 0


func set_viewer_note(bb: String) -> void:
	viewer_note.text = _evidence_ink(bb)


# Translation keys carry the old BBCode palette. Re-ink the translated text.
func _evidence_ink(bb: String) -> String:
	return bb.replace("[color=#e88]", "[color=#%s]" % Evidence.RED_INK.to_html(false)).replace(
		"[color=#fd8]", "[color=#%s]" % Evidence.INK.to_html(false))


func close_viewer() -> void:
	_set_micrometer(false)
	_set_loupe(false)
	viewer.visible = false


## Global centre of a viewer control, for the autoplay bot's simulated clicks.
func viewer_button_center(which: String) -> Vector2:
	var c: Control = {"measure": measure_btn, "reselect": reselect_btn, "report": report_btn, "include": include_box}[which]
	return c.get_global_rect().get_center()


func thumb_center(i: int) -> Vector2:
	return thumbs.get_child(i + 1).get_global_rect().get_center()


# ------------------------------------------------------------ Title/ending/pause

func _build_title(root: Control) -> void:
	title_panel = ColorRect.new()
	title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(title_panel)
	var v := VBoxContainer.new()
	v.anchor_left = 0.05
	v.anchor_right = 0.95
	v.anchor_bottom = 1.0
	v.offset_top = 22
	v.offset_bottom = -50
	v.add_theme_constant_override("separation", 8)
	title_panel.add_child(v)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	heading.add_theme_constant_override("separation", 3)
	v.add_child(heading)
	var serif := Fonts.paper_serif(font)
	var small_caps := FontVariation.new()
	small_caps.base_font = serif
	small_caps.opentype_features = {"smcp": 1}
	var t := _label(L.t("雲層之後"), 64)
	t.add_theme_font_override("font", small_caps)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ink := StyleBoxLine.new()
	ink.color = MenuPrint.INK
	ink.thickness = 1
	for i in 2:
		var rule := HSeparator.new()
		rule.add_theme_stylebox_override("separator", ink)
		heading.add_child(rule)
	heading.add_child(t)
	heading.move_child(t, 1)
	var imprint := _label("%s · %s" % [L.t("劍橋，1917 → 普林西比，1919"), L.t("1919 年 5 月 29 日")], 20)
	imprint.add_theme_font_override("font", serif)
	imprint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(imprint)
	var frontispiece := AspectRatioContainer.new()
	frontispiece.ratio = 2.5
	frontispiece.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(frontispiece)
	var mount := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		mount.add_theme_constant_override("margin_" + side, 8)
	mount.draw.connect(func():
		var frame := Rect2(Vector2.ZERO, mount.size)
		mount.draw_rect(frame, MenuPrint.INK)
		mount.draw_rect(frame.grow(-2), MenuPrint.PAPER))
	frontispiece.add_child(mount)
	# The game's #589 clear-totality render, cropped above the gameplay HUD.
	var plate := TextureRect.new()
	plate.texture = preload("res://assets/textures/principe/title-totality.png")
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mount.add_child(plate)
	var epigraph := _label(L.t("[center]1917 年，劍橋的雨夜。記錄同一片星空的兩張圖，對不上。\n有人會說，對不上的東西就是假的。\n兩年後，在赤道的雲層底下，你只有 302 秒——去量星光經過太陽時，有沒有彎。[/center]\n").trim_prefix("[center]").trim_suffix("[/center]\n"), 20)
	var disclaimer := _label(L.t(Credits.DISCLAIMER), 15)
	title_note = _label(L.t("第一次玩請從序章開始；只玩尾章會略過劍橋的調查、出發前的準備與結尾的後續。"), 15)
	for copy in [epigraph, disclaimer, title_note]:
		copy.add_theme_font_override("font", serif)
		copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(copy)
	# Steam Deck starts on the pad, so the first hints must already name its buttons.
	Prompts.joypad = not Input.get_connected_joypads().is_empty()
	_refresh_hints()
	# A flow row, not a box: the buttons move to a second row when a longer
	# language cannot fit them across, and stay on one row in zh-TW.
	var hb := HFlowContainer.new()
	hb.alignment = FlowContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("h_separation", 20)
	hb.add_theme_constant_override("v_separation", 8)
	v.add_child(hb)
	var chapter := Checkpoint.peek()
	if chapter != "":
		continue_btn = _button(L.t(Checkpoint.label(chapter)))
		continue_btn.pressed.connect(func(): continue_pressed.emit())
		hb.add_child(continue_btn)
	prologue_btn = _button(L.t("開始遊戲：序章・劍橋，1917"))
	prologue_btn.pressed.connect(func(): prologue_pressed.emit())
	hb.add_child(prologue_btn)
	start_btn = _button(L.t("只玩尾章：普林西比，1919"))
	start_btn.pressed.connect(func(): start_pressed.emit())
	hb.add_child(start_btn)
	var credits := _button(L.t("製作名單"))
	credits.focus_mode = Control.FOCUS_ALL
	credits.pressed.connect(_open_credits)
	hb.add_child(credits)
	_settings_button = _button(L.t("設定"))
	_settings_button.focus_mode = Control.FOCUS_ALL
	_settings_button.pressed.connect(open_settings)
	hb.add_child(_settings_button)
	var q := _button(L.t("　離開　"))
	q.pressed.connect(func(): quit_pressed.emit())
	hb.add_child(q)
	var previous: Control
	for b: Control in hb.get_children():
		b.add_theme_font_override("font", serif)
		# Follow reading order even when the title row wraps.
		if previous:
			previous.focus_neighbor_right = previous.get_path_to(b)
			b.focus_neighbor_left = b.get_path_to(previous)
		previous = b
	var version := _label("v" + str(ProjectSettings.get_setting("application/config/version")), 15, Color("8f8676"))
	version.add_theme_font_override("font", serif)
	version.name = "Version"
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title_panel.add_child(version)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.position -= version.get_minimum_size() + Vector2(24, 18)
	version.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(continue_btn if continue_btn != null else prologue_btn).grab_focus()


func hide_title() -> void:
	title_panel.visible = false


func _build_ending(root: Control) -> void:
	ending_panel = ColorRect.new()
	ending_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ending_panel.visible = false
	ending_panel.theme = Theme.new()
	ending_panel.theme.default_font = Fonts.paper_serif(font)
	root.add_child(ending_panel)
	ending_objects = HBoxContainer.new()
	ending_objects.set_anchors_preset(Control.PRESET_FULL_RECT)
	ending_objects.offset_left = 60
	ending_objects.offset_right = -60
	ending_objects.offset_top = 32
	ending_objects.offset_bottom = -110
	ending_objects.add_theme_constant_override("separation", 44)
	ending_panel.add_child(ending_objects)
	ending_plate_card = PanelContainer.new()
	ending_plate_card.name = "EndingPlateCard"
	ending_plate_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ending_plate_card.add_theme_stylebox_override("panel", _panel_style(MenuPrint.PAPER, MenuPrint.INK))
	ending_objects.add_child(ending_plate_card)
	var ending_plate_content := VBoxContainer.new()
	ending_plate_content.add_theme_constant_override("separation", 12)
	ending_plate_card.add_child(ending_plate_content)
	ending_plate = TextureRect.new()
	ending_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ending_plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ending_plate_content.add_child(ending_plate)
	ending_plate_caption = _label("", 17)
	ending_plate_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending_plate_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ending_plate_content.add_child(ending_plate_caption)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = false
	ending_scroll = scroll
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ending_objects.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 16)
	scroll.add_child(v)
	ending_title = _label("", 38)
	ending_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(ending_title)
	ending_slip = PanelContainer.new()
	ending_slip.name = "EndingTelegramSlip"
	ending_slip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var paper := _panel_style(Color("e9e1cf"), Color("b9ad93"))
	paper.set_border_width_all(1)
	paper.set_corner_radius_all(2)
	paper.content_margin_left = 28
	paper.content_margin_right = 28
	paper.content_margin_top = 22
	paper.content_margin_bottom = 22
	ending_slip.add_theme_stylebox_override("panel", paper)
	v.add_child(ending_slip)
	ending_telegram = _rich(19)
	ending_telegram.add_theme_color_override("default_color", Color("2b2620"))
	ending_slip.add_child(ending_telegram)
	get_viewport().size_changed.connect(_layout_ending_objects)
	ending_text = _rich(19)
	ending_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(ending_text)
	ending_review_toggle = _button(L.t("回顧證據與評語"))
	ending_review_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ending_review_toggle.pressed.connect(_toggle_ending_review)
	ending_review = _rich(19)
	ending_review.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ending_review.visible = false
	v.add_child(ending_review)
	ending_history_toggle = _button(L.t("歷史上發生了什麼"))
	ending_history_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ending_history_toggle.pressed.connect(_toggle_ending_history)
	ending_history = _rich(17)
	ending_history.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ending_history.visible = false
	v.add_child(ending_history)
	var hb := HFlowContainer.new()
	hb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hb.offset_left = 8
	hb.offset_right = -8
	hb.offset_top = -48
	hb.offset_bottom = -48
	hb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hb.alignment = FlowContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("h_separation", 8)
	hb.add_theme_constant_override("v_separation", 12)
	ending_panel.add_child(hb)
	var replay_hint := _label(L.t("重玩從 1919 年 5 月 29 日的準備開始；上一回的紀錄會留著，結尾會和這一回並排比較。"), 16, DIM)
	replay_hint.name = "EndingReplayHint"
	replay_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	replay_hint.offset_left = 20
	replay_hint.offset_right = -20
	replay_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	replay_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	replay_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ending_panel.add_child(replay_hint)
	ending_replay_hint = replay_hint
	var place_row := func():
		hb.offset_top = -48 - hb.get_combined_minimum_size().y
		var hint_height := replay_hint.get_combined_minimum_size().y
		replay_hint.offset_bottom = hb.offset_top - 4
		replay_hint.offset_top = replay_hint.offset_bottom - hint_height
		ending_objects.offset_bottom = replay_hint.offset_top - 16
		_layout_ending_objects()
	hb.minimum_size_changed.connect(place_row)
	replay_hint.minimum_size_changed.connect(place_row)
	hb.resized.connect(place_row)
	var same := _button(L.t("同一片雲：換個做法，再量一次"))
	ending_replay = same
	same.pressed.connect(func(): restart_pressed.emit(true))
	hb.add_child(same)
	hb.add_child(ending_review_toggle)
	hb.add_child(ending_history_toggle)
	var fresh := _button(L.t("新的天空：換一種雲況"))
	fresh.pressed.connect(func(): restart_pressed.emit(false))
	hb.add_child(fresh)
	var credits := _button(L.t("製作名單"))
	credits.focus_mode = Control.FOCUS_ALL
	credits.pressed.connect(_open_credits)
	hb.add_child(credits)
	var q := _button(L.t("離開"))
	q.pressed.connect(func(): quit_pressed.emit())
	hb.add_child(q)
	# Right/left traverse visual reading order even across a wrapped line.
	# Up/down remain reserved for scrolling the narrative.
	hb.sort_children.connect(func():
		var buttons := hb.get_children().filter(func(b): return b.visible)
		for i in buttons.size():
			var b: Button = buttons[i]
			b.focus_neighbor_left = b.get_path_to(buttons[(i - 1 + buttons.size()) % buttons.size()])
			b.focus_neighbor_right = b.get_path_to(buttons[(i + 1) % buttons.size()])
			b.focus_previous = b.focus_neighbor_left
			b.focus_next = b.focus_neighbor_right
	)
	var hint := _label(L.t("↑↓ 或右搖桿：捲動"), 16, DIM)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position = Vector2(-220, -32)
	hint.size = Vector2(440, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending_panel.add_child(hint)
	_build_credits(root)


func _build_credits(root: Control) -> void:
	credits_panel = ColorRect.new()
	credits_panel.name = "Credits"
	(credits_panel as ColorRect).color = Color(0.03, 0.03, 0.04, 0.97)
	credits_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_panel.visible = false
	credits_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	credits_panel.z_index = 2
	root.add_child(credits_panel)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 80
	v.offset_right = -80
	v.offset_top = 40
	v.offset_bottom = -40
	v.add_theme_constant_override("separation", 16)
	credits_panel.add_child(v)
	var scroll := ScrollContainer.new()
	credits_scroll = scroll
	scroll.follow_focus = true
	scroll.name = "Scroll"
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var content := _rich(18)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.fit_content = false
	content.text = Credits.text()
	scroll.add_child(content)
	var back := _button(L.t("返回"))
	back.focus_mode = Control.FOCUS_ALL
	back.add_theme_stylebox_override("focus", back.get_theme_stylebox("hover"))
	back.pressed.connect(_close_credits)
	v.add_child(back)
	var hint := _label(L.t("↑↓ 或右搖桿：捲動"), 16, DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)


func _open_credits() -> void:
	(credits_scroll.get_child(0) as RichTextLabel).fit_content = true
	_credits_focus = get_viewport().gui_get_focus_owner()
	credits_panel.show()
	credits_scroll.scroll_vertical = 0
	_menu_scroll_remainder = 0.0
	(credits_panel.find_children("*", "Button", true, false)[0] as Button).grab_focus()


func _layout_ending_objects() -> void:
	var view := get_viewport().get_visible_rect().size
	var available_width := view.x + ending_objects.offset_right - ending_objects.offset_left
	var available_height := view.y + ending_objects.offset_bottom - ending_objects.offset_top
	var side := maxf(0.0, minf(available_width * 0.46, available_height - 96.0))
	ending_plate.custom_minimum_size = Vector2(side, side)


func show_ending(title: String, bb: String, history_bb := "", review_bb := "", telegram_bb := "", plate: Texture2D = null, plate_caption := "") -> void:
	ending_title.text = title
	ending_text.text = bb
	ending_telegram.text = telegram_bb
	ending_slip.visible = not telegram_bb.is_empty()
	ending_plate_card.visible = plate != null
	ending_plate.texture = plate
	ending_plate_caption.text = plate_caption
	_layout_ending_objects()
	ending_review.text = review_bb
	ending_review.visible = false
	ending_review_toggle.visible = not review_bb.is_empty()
	ending_review_toggle.text = L.t("回顧證據與評語")
	ending_history.text = history_bb
	ending_history.visible = false
	ending_history_toggle.visible = not history_bb.is_empty()
	ending_history_toggle.text = L.t("歷史上發生了什麼")
	ending_panel.visible = true
	ending_replay.grab_focus()
	ending_scroll.scroll_vertical = 0
	_menu_scroll_remainder = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _toggle_ending_review() -> void:
	ending_review.visible = not ending_review.visible
	ending_review_toggle.text = L.t("收起回顧") if ending_review.visible else L.t("回顧證據與評語")


func _toggle_ending_history() -> void:
	ending_history.visible = not ending_history.visible
	ending_history_toggle.text = L.t("收起歷史") if ending_history.visible else L.t("歷史上發生了什麼")


func _build_pause(root: Control) -> void:
	pause_panel = ColorRect.new()
	if Fonts.SERIF_FACES.has(L.current()):
		pause_panel.theme = Theme.new()
		pause_panel.theme.default_font = Fonts.SERIF_FACES[L.current()]
	(pause_panel as ColorRect).color = Color(0, 0, 0, 0.6)
	pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.visible = false
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.z_index = 1
	root.add_child(pause_panel)
	var slip := PanelContainer.new()
	pause_panel.add_child(slip)
	slip.set_anchors_preset(Control.PRESET_FULL_RECT)
	slip.anchor_left = 0.5
	slip.anchor_right = 0.5
	slip.offset_left = -360
	slip.offset_right = 360
	slip.anchor_top = 0.5
	slip.anchor_bottom = 0.5
	slip.offset_top = 0
	slip.offset_bottom = 0
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	slip.add_child(page)
	_pause_heading = _label(L.t("暫停"), 36)
	_pause_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_pause_heading)
	var title_rule := HSeparator.new()
	var ink := StyleBoxLine.new()
	ink.color = preload("res://scripts/styles/engraving.gd").INK
	ink.thickness = 1
	title_rule.add_theme_stylebox_override("separator", ink)
	title_rule.add_theme_constant_override("separation", ink.thickness)
	page.add_child(title_rule)
	var scroll := ScrollContainer.new()
	pause_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	scroll.get_v_scroll_bar().custom_minimum_size.x = 10
	page.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	scroll.add_child(v)
	var rows := GridContainer.new()
	_pause_rows = rows
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("h_separation", 12)
	rows.add_theme_constant_override("v_separation", 0)
	v.add_child(rows)
	var r := _button(L.t("繼續"))
	_resume_button = r
	r.pressed.connect(func():
		if _settings_only:
			close_settings()
		else:
			toggle_pause())
	rows.add_child(r)
	music_button = _button(L.t("音樂靜音：關") if ScorePlayer.music_enabled() else L.t("音樂靜音：開"))
	music_button.pressed.connect(func():
		ScorePlayer.set_music_enabled(not ScorePlayer.music_enabled())
		music_button.text = L.t("音樂靜音：關") if ScorePlayer.music_enabled() else L.t("音樂靜音：開")
		_sync_music_row())
	var first_slider: HSlider
	var last_slider: HSlider
	for bus in ["Master", "Music", "SFX"]:
		var card := PanelContainer.new()
		card.custom_minimum_size.y = Settings.fs(46)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		var label := _label({"Master": L.t("主音量"), "Music": L.t("音樂"), "SFX": L.t("音效")}[bus], 20)
		label.custom_minimum_size.x = 80
		row.add_child(label)
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = Settings.volumes[bus]
		slider.focus_mode = Control.FOCUS_ALL
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(func(value: float): Settings.set_volume(bus, value))
		row.add_child(slider)
		if bus == "Master":
			first_slider = slider
		elif bus == "SFX":
			last_slider = slider
		rows.add_child(card)
		if bus == "Music":
			music_row = row
			music_slider = slider
			rows.add_child(music_button)
	r.focus_next = r.get_path_to(music_button)
	music_button.focus_next = music_button.get_path_to(first_slider)
	music_button.focus_previous = music_button.get_path_to(r)
	first_slider.focus_previous = first_slider.get_path_to(music_button)
	first_slider.focus_next = first_slider.get_path_to(music_slider)
	music_slider.focus_previous = music_slider.get_path_to(first_slider)
	music_slider.focus_next = music_slider.get_path_to(last_slider)
	last_slider.focus_previous = last_slider.get_path_to(music_slider)
	_sync_music_row()
	fullscreen_button = _button(L.t("全螢幕：開") if Settings.fullscreen else L.t("全螢幕：關"))
	fullscreen_button.pressed.connect(_toggle_fullscreen)
	rows.add_child(fullscreen_button)
	text_size_button = _button(_text_size_caption())
	text_size_button.pressed.connect(_cycle_text_size)
	rows.add_child(text_size_button)
	quality_button = _button(_quality_caption())
	quality_button.pressed.connect(_cycle_quality)
	rows.add_child(quality_button)
	# Dialogue is built when a scene starts, so a language change reloads the title.
	language_button = _button(_language_caption())
	language_button.pressed.connect(_cycle_language)
	var look := _button(L.t("視角靈敏度：%s") % [L.t("低"), L.t("標準"), L.t("高")][Settings.LOOK_SPEEDS.find(Settings.look_speed)])
	look.pressed.connect(func():
		Settings.cycle_look_speed()
		look.text = L.t("視角靈敏度：%s") % [L.t("低"), L.t("標準"), L.t("高")][Settings.LOOK_SPEEDS.find(Settings.look_speed)])
	rows.add_child(look)
	var invert := _button(L.t("上下反轉：開") if Settings.invert_y else L.t("上下反轉：關"))
	invert.pressed.connect(func():
		Settings.toggle_invert_y()
		invert.text = L.t("上下反轉：開") if Settings.invert_y else L.t("上下反轉：關"))
	rows.add_child(invert)
	var motion := _button(L.t("減少晃動：開") if Settings.reduced_motion else L.t("減少晃動：關"))
	motion.pressed.connect(func():
		Settings.toggle_reduced_motion()
		motion.text = L.t("減少晃動：開") if Settings.reduced_motion else L.t("減少晃動：關"))
	rows.add_child(motion)
	hold_button = _button(L.t("長按互動：按一下") if Settings.hold_toggle else L.t("長按互動：按住"))
	hold_button.pressed.connect(func():
		Settings.toggle_hold_toggle()
		hold_button.text = L.t("長按互動：按一下") if Settings.hold_toggle else L.t("長按互動：按住"))
	rows.add_child(hold_button)
	var pace_caption := func() -> String:
		var rate: float = Sim.TIME_SCALE * (0.5 if Settings.slower_totality else 1.0)
		var minutes := roundi(Sim.TOTALITY_S / rate / 60.0)
		return (L.t("全食節奏：較慢") if Settings.slower_totality else L.t("全食節奏：標準")) + L.t("（約 %d 分鐘）") % minutes
	totality_pace_button = _button(pace_caption.call())
	totality_pace_button.pressed.connect(func():
		Settings.toggle_totality_pace()
		totality_pace_button.text = pace_caption.call())
	var help := _button(L.t("操作說明"))
	help.pressed.connect(_open_help)
	rows.add_child(help)
	var mic_step := _button(L.t("測微器步幅：%s×") % str(Settings.mic_step))
	mic_step.pressed.connect(func():
		Settings.cycle_mic_step()
		mic_step.text = L.t("測微器步幅：%s×") % str(Settings.mic_step))
	rows.add_child(mic_step)
	var mic_cross := _button(L.t("測微器大十字線：開") if Settings.mic_large_cross else L.t("測微器大十字線：關"))
	mic_cross.pressed.connect(func():
		Settings.toggle_mic_large_cross()
		mic_cross.text = L.t("測微器大十字線：開") if Settings.mic_large_cross else L.t("測微器大十字線：關")
		mic_overlay.queue_redraw())
	rows.add_child(mic_cross)
	_pause_title_btn = _button(L.t("回到標題"))
	var pause_title := _pause_title_btn
	pause_title.pressed.connect(func():
		if not _title_armed:
			_title_armed = true
			pause_title.text = L.t("再按一次：回到標題")
			return
		_return_to_title())
	rows.add_child(pause_title)
	# Restart and quit throw away the run, and there is no save: ask twice.
	restart_button = _button(L.t("從頭開始"))
	restart_button.pressed.connect(func():
		if not _restart_armed:
			_restart_armed = true
			restart_button.text = L.t("再按一次：從頭開始")
			return
		get_tree().paused = false
		restart_pressed.emit(true))
	rows.add_child(restart_button)
	quit_button = _button(L.t("離開遊戲"))
	quit_button.pressed.connect(func():
		if not _quit_armed:
			_quit_armed = true
			quit_button.text = L.t("再按一次：離開（進度不會保留）")
			return
		quit_pressed.emit())
	rows.add_child(quit_button)
	# Fill the two visual columns in reading order, keeping each group together.
	var volume_cards := [first_slider.get_parent().get_parent(), music_row.get_parent(), last_slider.get_parent().get_parent()]
	_pause_columns = [
		[r, volume_cards[0], volume_cards[1], volume_cards[2], music_button, fullscreen_button, text_size_button, quality_button, look],
		[invert, motion, hold_button, help, mic_step, mic_cross, restart_button, pause_title, quit_button],
	]
	_layout_pause_rows()
	v.add_child(totality_pace_button)
	v.add_child(language_button)
	var focus_order := [r, first_slider, music_slider, last_slider, music_button, fullscreen_button, text_size_button, quality_button, look, totality_pace_button, language_button, invert, motion, hold_button, help, mic_step, mic_cross, restart_button, pause_title, quit_button]
	for i in focus_order.size():
		var button: Control = focus_order[i]
		button.focus_next = button.get_path_to(focus_order[(i + 1) % focus_order.size()])
		button.focus_previous = button.get_path_to(focus_order[(i - 1 + focus_order.size()) % focus_order.size()])
	for button in [r, music_button, fullscreen_button, language_button, look, invert, mic_step, mic_cross, motion, hold_button, totality_pace_button, restart_button, quit_button]:
		button.focus_mode = Control.FOCUS_ALL
	for row: Control in rows.get_children():
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Long confirmation labels wrap within their column.
	for button in [r, music_button, fullscreen_button, text_size_button, quality_button, language_button, look, invert, mic_step, mic_cross, motion, hold_button, totality_pace_button, help, pause_title, restart_button, quit_button]:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = Settings.fs(46)
	for button: Button in [music_button, fullscreen_button, text_size_button, quality_button, look, invert, mic_step, mic_cross, motion, hold_button, totality_pace_button]:
		button.pressed.connect(_keep_setting_visible.bind(button))
	_pause_tasks = MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		_pause_tasks.add_theme_constant_override("margin_" + edge, 18)
	v.add_child(_pause_tasks)
	var tasks := VBoxContainer.new()
	tasks.add_theme_constant_override("separation", 10)
	_pause_tasks.add_child(tasks)
	var rule := HSeparator.new()
	rule.add_theme_stylebox_override("separator", ink)
	tasks.add_child(rule)
	tasks.add_child(_label(L.t("你的工作筆記"), 22))
	pause_objectives = _rich(18)
	pause_objectives.autowrap_mode = TextServer.AUTOWRAP_WORD
	tasks.add_child(pause_objectives)
	_pause_tasks.hide()
	# Scroll only when necessary; otherwise the paper ends at its last row.
	var fit_slip := _fit_pause_slip.bind(v, root, scroll, slip, title_rule)
	v.minimum_size_changed.connect(fit_slip)
	_pause_heading.minimum_size_changed.connect(fit_slip)
	root.resized.connect(fit_slip)
	fit_slip.call_deferred()


func _layout_pause_rows() -> void:
	var left := _pause_columns[0]
	var right := _pause_columns[1]
	_pause_rows.columns = 1 if _settings_only else 2
	var order := left + right
	if not _settings_only:
		for i in left.size():
			order[i * 2] = left[i]
			order[i * 2 + 1] = right[i]
	for i in order.size():
		_pause_rows.move_child(order[i], i)


func _keep_setting_visible(button: Button) -> void:
	# A new caption or text size can reflow the list without moving focus.
	await get_tree().process_frame
	if _settings_only and button.has_focus():
		pause_scroll.ensure_control_visible(button)


func _fit_pause_slip(v: VBoxContainer, root: Control, scroll: ScrollContainer, slip: PanelContainer, title_rule: HSeparator) -> void:
	var heading := _pause_heading.get_combined_minimum_size().y + title_rule.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(v.get_combined_minimum_size().y, root.size.y - 32.0 - heading)
	var height := heading + scroll.custom_minimum_size.y
	slip.offset_top = -height / 2.0
	slip.offset_bottom = height / 2.0


func lock_totality_pace() -> void:
	totality_pace_button.disabled = true
	totality_pace_button.text += "\n" + L.t("全食期間無法變更")
	totality_pace_button.add_theme_color_override("font_disabled_color", _locked_pace_ink())


func _locked_pace_ink() -> Color:
	return _overlay_ink.lerp(_overlay_paper, 0.1)


func _toggle_fullscreen() -> void:
	Settings.toggle_fullscreen()
	fullscreen_button.text = L.t("全螢幕：開") if Settings.fullscreen else L.t("全螢幕：關")


# A muted bus makes its slider dead weight; dim it instead of leaving it live.
func _sync_music_row() -> void:
	if music_slider == null:
		return
	var on := ScorePlayer.music_enabled()
	music_slider.editable = on
	music_slider.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	var daylight := _overlay_paper == MenuPrint.PAPER
	music_row.modulate.a = 1.0 if on or not daylight else 0.4
	music_slider.modulate.a = 1.0 if on or daylight else 0.4


func open_settings() -> void:
	_pause_focus = get_viewport().gui_get_focus_owner()
	_settings_only = true
	_layout_pause_rows()
	_pause_tasks.hide()
	(pause_panel as ColorRect).color = preload("res://scripts/styles/engraving.gd").PAPER
	_title_focus_modes.clear()
	for button in prologue_btn.get_parent().get_children():
		_title_focus_modes.append(button.focus_mode)
		button.focus_mode = Control.FOCUS_NONE
	_pause_heading.text = L.t("設定")
	_resume_button.text = L.t("返回")
	_pause_title_btn.hide()
	restart_button.hide()
	quit_button.hide()
	pause_panel.show()
	quality_button.text = _quality_caption()
	language_button.visible = L.TRANSLATED and title_panel.visible
	Settings.sync_fullscreen()
	fullscreen_button.text = L.t("全螢幕：開") if Settings.fullscreen else L.t("全螢幕：關")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_scroll.scroll_vertical = 0
	_resume_button.grab_focus()


func close_settings() -> void:
	pause_panel.hide()
	_pause_heading.text = L.t("暫停")
	_resume_button.text = L.t("繼續")
	_pause_title_btn.show()
	restart_button.show()
	quit_button.show()
	_settings_only = false
	_layout_pause_rows()
	_pause_tasks.visible = not _objectives_bb.is_empty()
	(pause_panel as ColorRect).color = Color.TRANSPARENT
	var buttons := prologue_btn.get_parent().get_children()
	for i in buttons.size():
		buttons[i].focus_mode = _title_focus_modes[i]
	_restore_focus(_settings_button)


func toggle_pause() -> void:
	if _settings_only:
		return
	var p := not get_tree().paused
	if p:
		_pause_focus = get_viewport().gui_get_focus_owner()
		_pause_objectives_visible = objectives.get_parent().visible
		objectives.get_parent().hide()
	get_tree().paused = p
	pause_panel.visible = p
	if p:
		quality_button.text = _quality_caption()
		language_button.visible = L.TRANSLATED and title_panel.visible
		Settings.sync_fullscreen()
		fullscreen_button.text = L.t("全螢幕：開") if Settings.fullscreen else L.t("全螢幕：關")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		pause_panel.find_children("*", "Button", true, false)[0].grab_focus()
	else:
		objectives.get_parent().visible = _pause_objectives_visible and not dialog_active()
		_restart_armed = false
		_quit_armed = false
		_title_armed = false
		restart_button.text = L.t("從頭開始")
		quit_button.text = L.t("離開遊戲")
		_pause_title_btn.text = L.t("回到標題")
		_restore_focus(_pause_focus)
	# Only the chapter knows every form and scripted input lock it owns.
	pause_toggled.emit(p)


# Dialogue history is shared by both chapters; Tab never advances dialogue.
func _build_log(root: Control) -> void:
	log_panel = PanelContainer.new()
	log_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	log_panel.offset_left = 150
	log_panel.offset_right = -150
	log_panel.offset_top = 55
	log_panel.offset_bottom = -55
	log_panel.add_theme_stylebox_override("panel", _panel_style(MenuPrint.PAPER, MenuPrint.INK))
	log_panel.visible = false
	root.add_child(log_panel)
	var v := VBoxContainer.new()
	log_panel.add_child(v)
	var serif := Fonts.paper_serif(font)
	_log_small_caps = FontVariation.new()
	_log_small_caps.base_font = serif
	_log_small_caps.opentype_features = {"smcp": 1}
	log_title = _label(L.t("對話紀錄　［%s 關閉］") % Prompts.key("toggle_log"), 28, MenuPrint.INK)
	log_title.add_theme_font_override("font", serif)
	v.add_child(log_title)
	log_scroll = ScrollContainer.new()
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(log_scroll)
	log_text = _rich(21)
	log_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_text.add_theme_font_override("normal_font", serif)
	for variant in ["bold_font", "italics_font", "bold_italics_font"]:
		var emphasis: SystemFont = serif.duplicate()
		emphasis.font_weight = 700 if "bold" in variant else 400
		emphasis.font_italic = "italics" in variant
		log_text.add_theme_font_override(variant, emphasis)
	log_scroll.add_child(log_text)
	log_back = _button(L.t("返回　%s") % Prompts.key("toggle_log"))
	log_back.add_theme_font_override("font", serif)
	log_back.size_flags_horizontal = Control.SIZE_SHRINK_END
	log_back.pressed.connect(toggle_log)
	v.add_child(log_back)


func _fill_log() -> void:
	log_text.clear()
	var separator := L.t("%s：%s").split("%s")[1]
	for i in history.size():
		if i > 0:
			log_text.newline()
			log_text.newline()
		var line := history[i]
		var split := line.find(separator) if not line.begins_with(L.t("・")) else -1
		if split > 0:
			log_text.push_font(_log_small_caps)
			log_text.add_text(line.left(split))
			log_text.pop()
			log_text.append_text(line.substr(split))
		else:
			log_text.push_italics()
			log_text.append_text(line.trim_prefix(separator))
			log_text.pop()


func log_open() -> bool:
	return log_panel.visible


func toggle_log() -> void:
	log_panel.visible = not log_panel.visible
	# The dialogue panel's bottom edge sits below the log; its input hint is inert while reading.
	hint_label.visible = not log_panel.visible
	if log_panel.visible:
		_log_focus = get_viewport().gui_get_focus_owner()
		log_panel.find_children("*", "Button", true, false)[0].grab_focus()
		_log_mouse_mode = Input.mouse_mode
		_fill_log()
		_scroll_log_to_bottom()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = _log_mouse_mode
		_restore_focus(_log_focus)
	log_toggled.emit(log_panel.visible)


## Opening the log starts at the newest line, like the log did when it followed.
## The label's height settles over a few frames, so follow the maximum until it stops growing.
func _scroll_log_to_bottom() -> void:
	var last := -1.0
	for i in 6:
		await get_tree().process_frame
		if not is_instance_valid(log_scroll):
			return
		var bar := log_scroll.get_v_scroll_bar()
		var bottom := bar.max_value - bar.page
		log_scroll.scroll_vertical = int(bottom)
		if bottom == last:
			return
		last = bottom


func _restore_focus(previous: Control) -> void:
	if is_instance_valid(previous) and previous.is_visible_in_tree():
		previous.grab_focus()
	else:
		var owner := get_viewport().gui_get_focus_owner()
		if owner:
			owner.release_focus()


func _close_credits() -> void:
	credits_panel.hide()
	_restore_focus(_credits_focus)


func _build_help(root: Control) -> void:
	help_panel = ColorRect.new()
	help_panel.name = "Help"
	(help_panel as ColorRect).color = Color(0.03, 0.03, 0.04, 0.97)
	help_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	help_panel.visible = false
	help_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	help_panel.z_index = 2
	root.add_child(help_panel)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.position = Vector2(-440, -300)
	v.custom_minimum_size.x = 880
	v.add_theme_constant_override("separation", 14)
	help_panel.add_child(v)
	var heading := _label(L.t("操作說明"), 36)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(heading)
	help_content = _rich(18)
	help_content.visible = false
	v.add_child(help_content)
	help_table = VBoxContainer.new()
	help_table.add_theme_constant_override("separation", 0)
	v.add_child(help_table)
	var back := _button(L.t("返回"))
	back.focus_mode = Control.FOCUS_ALL
	back.pressed.connect(_close_help)
	v.add_child(back)


func _help_text() -> String:
	var text := control_hints
	# The opener line is already part of the live control text unless a future layout drops it.
	if not text.contains(Prompts.key("shutter")):
		text += L.t("\n全食時：空白鍵（或 RB／X）喊開始與停。")
	return text


func _fill_help_table() -> void:
	for child in help_table.get_children():
		child.free()
	var text_ink := INK if _overlay_paper == MenuPrint.PAPER else _overlay_ink
	var entries := control_hints.replace("\n", " · ").split(" · ")
	var pad := ["", "", "", L.t("A 鍵"), "Back", L.t("RB／X 鍵"), "Start"]
	var keyboard := ["", "", "", "E", "Tab", L.t("空白鍵"), "Esc"]
	for i in entries.size():
		var line := ColorRect.new()
		line.color = _overlay_ink
		line.custom_minimum_size.y = 1
		help_table.add_child(line)
		var part: String = entries[i]
		var split := part.rfind(" ")
		var action := _label(part.substr(split + 1), 20, text_ink)
		var rule := _panel_style(_overlay_paper, _overlay_ink)
		rule.set_corner_radius_all(0)
		rule.set_border_width_all(0)
		rule.set_content_margin_all(8)
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", rule)
		var columns := HBoxContainer.new()
		columns.add_theme_constant_override("separation", 16)
		row.add_child(columns)
		help_table.add_child(row)
		action.custom_minimum_size.x = 260
		columns.add_child(action)
		var keys: String = part.substr(0, split)
		if i >= 3:
			keys = keyboard[i] + " / " + pad[i]
		var value := _label(keys, 20, text_ink)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(value)
	var line := ColorRect.new()
	line.color = _overlay_ink
	line.custom_minimum_size.y = 1
	help_table.add_child(line)


func _open_help() -> void:
	_help_focus = get_viewport().gui_get_focus_owner()
	help_content.text = _help_text()
	_fill_help_table()
	help_panel.show()
	(help_panel.find_children("*", "Button", true, false)[0] as Button).grab_focus()


func _close_help() -> void:
	help_panel.hide()
	_restore_focus(_help_focus)


func _return_to_title() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title_pressed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_totality_hint()


func _refresh_totality_hint() -> void:
	tot_hint.text = L.t("［%s／%s］開始・停") % [Prompts.key("shutter"), Prompts.key("interact")]


func _refresh_hints() -> void:
	control_hints = L.t("WASD／左搖桿 移動 · 滑鼠／方向鍵／右搖桿 觀看 · Shift／L3 跑\n%s 互動 · %s 紀錄 · %s 開始與停 · %s 暫停") % [Prompts.key("interact"), Prompts.key("toggle_log"), Prompts.key("shutter"), Prompts.key("pause")]
	if help_panel and help_panel.visible:
		help_content.text = _help_text()
		_fill_help_table()
	if log_title:
		log_title.text = L.t("對話紀錄　［%s 關閉］") % Prompts.key("toggle_log")
	if log_back:
		log_back.text = L.t("返回　%s") % Prompts.key("toggle_log")
	_refresh_totality_hint()
	if not _choice_buttons.is_empty():
		hint_label.text = L.t("［方向鍵／A 鍵］選擇") if Prompts.joypad else L.t("［1–%d 或點擊］選擇") % _choice_buttons.size()
	else:
		hint_label.text = L.t("［%s］繼續") % Prompts.key("interact") if Prompts.joypad else L.t("［E／空白鍵／點擊］繼續")


func blocks_world_input() -> bool:
	return log_panel.visible or pause_panel.visible or help_panel.visible or credits_panel.visible or dialog_active()


func _active_menu_scroll() -> ScrollContainer:
	if log_panel.visible:
		return log_scroll
	if pause_panel.visible or dialog_panel.visible or viewer.visible:
		return null
	if credits_panel.visible:
		return credits_scroll
	return ending_scroll if ending_panel.visible else null


func _input(event: InputEvent) -> void:
	# Keep consuming the press across pages and the gap between dialogues.
	if event.is_action("ui_accept"):
		for held in _held_dialogue_accepts:
			if held.device == event.device and held.is_match(event, false):
				if event.is_released():
					_held_dialogue_accepts.erase(held)
				get_viewport().set_input_as_handled()
				return
	if viewer.visible:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_viewer_selected_with_mouse = true
		elif event.is_action("ui_accept"):
			_viewer_selected_with_mouse = false
	var was_joypad := Prompts.joypad
	if (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.25):
		Prompts.joypad = true
	elif (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
		Prompts.joypad = false
	_refresh_hints()
	if Prompts.joypad != was_joypad:
		prompts_changed.emit()
	if viewer.visible and micrometer_on and not _viewer_reporting and not get_tree().paused and not log_panel.visible and (event is InputEventKey or event is InputEventJoypadButton):
		if _mic_dial_focused() and (event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true)):
			if not event.is_echo():
				_mic_repeat_left = 0.45
				_nudge_micrometer(-1.0 if event.is_action_pressed("ui_left") else 1.0, _mic_fine())
			get_viewport().set_input_as_handled()
			return
		# Escape/B puts the micrometer away before leaving the table.
		if event.is_action_pressed("ui_cancel"):
			_set_micrometer(false)
			mic_btn.grab_focus()
			get_viewport().set_input_as_handled()
			return
	if viewer.visible and loupe_btn.button_pressed and (loupe_btn.has_focus() or blink_btn.has_focus()) and not get_tree().paused and not log_panel.visible and (event is InputEventKey or event is InputEventJoypadButton):
		if event.is_action_pressed("overlay_rotate_right") and not blink_btn.disabled:
			blink_btn.grab_focus()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("overlay_rotate_left"):
			loupe_btn.grab_focus()
			get_viewport().set_input_as_handled()
			return
		var directions := {"ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT, "ui_up": Vector2.UP, "ui_down": Vector2.DOWN}
		for action in directions:
			if event.is_action(action) and (loupe_btn.has_focus() or blink_btn.button_pressed):
				if event.is_pressed():
					_show_loupe(_loupe_center + directions[action] * 18.0)
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("toggle_fullscreen"):
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	var scroll := _active_menu_scroll()
	if viewer.visible and _viewer_reporting and not get_tree().paused and not log_panel.visible and (event.is_action_pressed("ui_page_up") or event.is_action_pressed("ui_page_down")):
		chart_scroll.scroll_vertical += int(chart_scroll.size.y * 0.8) * (1 if event.is_action_pressed("ui_page_down") else -1)
		get_viewport().set_input_as_handled()
		return
	if scroll and (event.is_action("ui_up") or event.is_action("ui_down")):
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			scroll.scroll_vertical += 80 if event.is_action_pressed("ui_down") else -80
		get_viewport().set_input_as_handled()
		return
	if credits_panel.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			_close_credits()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("toggle_log"):
			get_viewport().set_input_as_handled()
		return
	if help_panel.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			_close_help()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("toggle_log"):
			get_viewport().set_input_as_handled()
		return
	if pause_panel.visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		if _settings_only:
			close_settings()
		else:
			toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if log_panel.visible and pause_enabled and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		toggle_pause()
		return
	if log_panel.visible and event.is_action_pressed("ui_cancel") and not event.is_action_pressed("pause"):
		toggle_log()
		get_viewport().set_input_as_handled()

	elif event.is_action_pressed("toggle_log") and not get_tree().paused:
		toggle_log()
		get_viewport().set_input_as_handled()
	elif log_panel.visible:
		if event is InputEventKey and not event.is_action("pause") and not event.is_action("ui_accept") and not event.is_action("ui_up") and not event.is_action("ui_down"):
			get_viewport().set_input_as_handled()
	elif ending_panel.visible and event.is_action_pressed("ui_cancel"):
		if ending_review.visible and ending_review_toggle.has_focus():
			_toggle_ending_review()
			get_viewport().set_input_as_handled()
		elif ending_history.visible and ending_history_toggle.has_focus():
			_toggle_ending_history()
			get_viewport().set_input_as_handled()
	elif viewer.visible and not _viewer_reporting and event.is_action_pressed("ui_cancel") and not event.is_action_pressed("pause") and not get_tree().paused:
		viewer_closed.emit()
		get_viewport().set_input_as_handled()
	else:
		_dialogue_input(event)


func set_overlay_paper(paper_color: Color, ink_color: Color) -> void:
	if _overlay_paper == paper_color and _overlay_ink == ink_color:
		return
	_overlay_paper = paper_color
	_overlay_ink = ink_color
	for overlay in [pause_panel, help_panel]:
		_print_menu(overlay, paper_color, ink_color)
	if help_panel.visible:
		_fill_help_table()
	_sync_music_row()


## The same square slips and ink rules as #385, scoped to menu roots.
func _print_menu(node: Node, paper_color := MenuPrint.PAPER, ink_color := MenuPrint.INK) -> void:
	if node == help_table:
		return # The translated rows are built when help opens.
	if node is ColorRect:
		node.color = Color.TRANSPARENT if node == pause_panel else paper_color
	if node is FadeStars:
		node.hide()
	if node is Label:
		node.add_theme_color_override("font_color", ink_color)
	if node is HSeparator and pause_panel.is_ancestor_of(node):
		var rule: StyleBoxLine = node.get_theme_stylebox("separator").duplicate()
		rule.color = ink_color
		node.add_theme_stylebox_override("separator", rule)
	if node is RichTextLabel:
		node.add_theme_color_override("default_color", ink_color)
		if node == pause_objectives or credits_panel.is_ancestor_of(node):
			node.add_theme_color_override("font_outline_color", ink_color)
			node.add_theme_constant_override("outline_size", 1)
		# Print existing BBCode colours in ink without altering any stored text.
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://shaders/menu_ink.gdshader")
		ink.set_shader_parameter("ink", ink_color)
		node.material = ink
	if node is PanelContainer:
		var paper: StyleBoxFlat = node.get_theme_stylebox("panel").duplicate()
		paper.bg_color = paper_color
		paper.border_color = ink_color
		paper.set_corner_radius_all(0)
		paper.set_border_width_all(1)
		paper.shadow_size = 0
		paper.set_expand_margin_all(0)
		if node.get_parent() == pause_panel:
			paper.set_content_margin_all(0)
		elif node.get_parent() is GridContainer and pause_panel.is_ancestor_of(node):
			paper.set_content_margin_all(10)
			paper.set_border_width_all(0)
			paper.border_width_bottom = 1
		node.add_theme_stylebox_override("panel", paper)
	if node is Button:
		var paper: StyleBoxFlat = node.get_theme_stylebox("normal").duplicate()
		paper.bg_color = paper_color
		paper.border_color = ink_color
		paper.set_corner_radius_all(0)
		paper.set_border_width_all(1)
		paper.shadow_size = 0
		paper.set_expand_margin_all(0)
		if pause_panel.is_ancestor_of(node):
			paper.set_border_width_all(0)
			paper.border_width_bottom = 1
		elif title_panel.is_ancestor_of(node) or ending_panel.is_ancestor_of(node):
			paper.set_border_width_all(0)
			paper.border_width_bottom = 1
		var focus: StyleBoxFlat = paper.duplicate()
		focus.bg_color = ink_color
		# A heavier rule as well as reversed ink makes focus readable without colour.
		focus.set_border_width_all(3)
		for state in ["normal", "disabled", "hover"]:
			node.add_theme_stylebox_override(state, paper)
		for state in ["focus", "pressed", "hover_pressed"]:
			node.add_theme_stylebox_override(state, focus)
		for state in ["font_color", "font_hover_color", "font_disabled_color"]:
			node.add_theme_color_override(state, ink_color)
		if node == totality_pace_button and node.disabled:
			node.add_theme_color_override("font_disabled_color", _locked_pace_ink())
		for state in ["font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			node.add_theme_color_override(state, paper_color)
		if title_panel.is_ancestor_of(node) or ending_panel.is_ancestor_of(node) or pause_panel.is_ancestor_of(node) or help_panel.is_ancestor_of(node) or log_panel.is_ancestor_of(node):
			# Godot still draws the focus fill when it uses the hover text color.
			node.add_theme_stylebox_override("hover", focus)
			node.add_theme_color_override("font_hover_color", paper_color)
	if node is HSlider or node is ScrollBar:
		var rule := StyleBoxFlat.new()
		rule.bg_color = paper_color
		rule.border_color = ink_color
		rule.set_border_width_all(1)
		var mark: StyleBoxFlat = rule.duplicate()
		mark.bg_color = ink_color
		for state in (["slider", "grabber_area", "grabber_area_highlight"] if node is HSlider else ["scroll", "scroll_focus"]):
			node.add_theme_stylebox_override(state, rule)
		if node is HSlider:
			var image := Image.create(8, 18, false, Image.FORMAT_RGBA8)
			image.fill(ink_color)
			var focused := Image.create(12, 22, false, Image.FORMAT_RGBA8)
			focused.fill(ink_color)
			focused.fill_rect(Rect2i(3, 3, 6, 16), paper_color)
			node.add_theme_icon_override("grabber", ImageTexture.create_from_image(image))
			node.add_theme_icon_override("grabber_highlight", ImageTexture.create_from_image(focused))
			node.add_theme_icon_override("grabber_disabled", ImageTexture.create_from_image(image))
		else:
			rule.expand_margin_left = -4
			rule.expand_margin_right = -4
			mark.expand_margin_left = -2
			mark.expand_margin_right = -2
			if pause_panel.is_ancestor_of(node):
				mark.bg_color = paper_color
				mark.set_content_margin_all(0)
				rule.set_content_margin_all(0)
			for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
				node.add_theme_stylebox_override(state, mark)
			var blank := Image.create(1, 1, false, Image.FORMAT_RGBA8)
			blank.fill(Color.TRANSPARENT)
			for icon in ["increment", "increment_highlight", "increment_pressed", "decrement", "decrement_highlight", "decrement_pressed"]:
				node.add_theme_icon_override(icon, ImageTexture.create_from_image(blank))
	if node is ScrollContainer:
		_print_menu(node.get_v_scroll_bar(), paper_color, ink_color)
	for child in node.get_children():
		_print_menu(child, paper_color, ink_color)
