extends Control

signal finished

const P := preload("res://scripts/v2/theme_palette.gd")
const Actions := preload("res://scripts/v2/input_actions.gd")
const StoryScript := preload("res://scripts/v2/story_script_zh.gd")
const DeflectionPlate := preload("res://scripts/v2/voyage_deflection.gd")
const TRIBUNAL := preload("res://assets/art/plates/cambridge_tribunal.jpg")

var _cards := StoryScript.interlude_cards()
var _index := 0
var _audio: Node
var _card: Control
var _engraving: TextureRect
var _progress: Label
var _next: Button
var _turning := false
var _zoom_time := 0.0

@onready var _pages: Control = $Pages


func _ready() -> void:
	var footer: HBoxContainer = $Footer
	footer.add_child(P.make_label("", 17, P.BRASS_BRIGHT, false))
	_progress = footer.get_child(0)
	_progress.size_flags_horizontal = SIZE_EXPAND_FILL
	_progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next = P.make_button("v2.voyage.continue", "brass", 20, Vector2(148, 48))
	_next.pressed.connect(_advance)
	_next.gui_input.connect(_pad_focus.bind(_next))
	footer.add_child(_next)


func start_interlude(p_audio: Node) -> void:
	_audio = p_audio
	_audio.set_mood("interlude")
	_show_card()


func _show_card() -> void:
	var entry: Dictionary = _cards[_index]
	_card = Control.new()
	_card.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_pages.add_child(_card)

	var fit := AspectRatioContainer.new()
	fit.anchor_right = 0.41
	fit.anchor_bottom = 1.0
	fit.ratio = 1.5
	_card.add_child(fit)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", P.panel_box(P.PAPER_DARK, P.BRASS_DARK, 2, 13, 13, 3, 12))
	fit.add_child(frame)
	_next.focus_neighbor_top = NodePath()
	if _index == 1:
		_engraving = null
		var diagram := DeflectionPlate.new()
		diagram.name = "DeflectionPlate"
		frame.add_child(diagram)
		_next.focus_neighbor_top = diagram.buttons[0].get_path()
		for button in diagram.buttons:
			button.focus_neighbor_bottom = _next.get_path()
			button.gui_input.connect(_pad_focus.bind(button))
		_next.grab_focus()
	else:
		var crop := Control.new()
		crop.clip_contents = true
		frame.add_child(crop)
		_engraving = TextureRect.new()
		_engraving.texture = TRIBUNAL if _index == 0 else P.load_tex(entry.plate)
		_engraving.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_engraving.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_engraving.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		crop.add_child(_engraving)
		_zoom_time = 0.0

	var text_column := VBoxContainer.new()
	text_column.name = "PageCopy"
	text_column.anchor_left = 0.44
	text_column.anchor_right = 1.0
	text_column.anchor_bottom = 1.0
	text_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_child(text_column)

	var text_panel := PanelContainer.new()
	text_panel.add_theme_stylebox_override("panel", P.panel_box(P.PAPER, P.BRASS_DARK, 1, 22, 20, 3, 10))
	text_column.add_child(text_panel)

	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 12)
	text_panel.add_child(copy)
	copy.add_child(P.make_label(entry.date, 18, P.BRASS_DARK, false))
	copy.add_child(P.make_divider())
	copy.add_child(P.make_label(entry.title, 32))
	copy.add_child(P.make_label(entry.body, 21, P.INK_SOFT))
	var dots := PackedStringArray()
	for page in _cards.size():
		dots.append("●" if page == _index else "○")
	_progress.text = "%s    %d / %d" % [" ".join(dots), _index + 1, _cards.size()]


func _pad_focus(event: InputEvent, button: Button) -> void:
	if _index != 1 or not event is InputEventJoypadButton or not event.pressed:
		return
	var side: Side
	match event.button_index:
		JOY_BUTTON_DPAD_UP: side = SIDE_TOP
		JOY_BUTTON_DPAD_DOWN: side = SIDE_BOTTOM
		JOY_BUTTON_DPAD_LEFT: side = SIDE_LEFT
		JOY_BUTTON_DPAD_RIGHT: side = SIDE_RIGHT
		_: return
	var neighbor := button.find_valid_focus_neighbor(side)
	if neighbor != null:
		neighbor.grab_focus()
		button.accept_event()


func _process(delta: float) -> void:
	if _engraving == null:
		return
	if GameSettings.reduced_motion:
		_engraving.scale = Vector2.ONE
	else:
		_zoom_time += delta
		_engraving.pivot_offset = _engraving.size * Vector2(0.58, 0.43)
		_engraving.scale = Vector2.ONE * (1.0 + 0.065 * minf(_zoom_time / 16.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(Actions.VOYAGE_CONTINUE):
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	if _turning:
		return
	_turning = true
	if _index == _cards.size() - 1:
		finished.emit()
		return
	_audio.play_sfx("paper_flip")
	var previous := _card
	_index += 1
	_show_card()
	_card.modulate.a = 0.0
	var fade := create_tween()
	fade.tween_property(_card, "modulate:a", 1.0, 0.40).set_trans(Tween.TRANS_SINE)
	await fade.finished
	previous.queue_free()
	_turning = false
