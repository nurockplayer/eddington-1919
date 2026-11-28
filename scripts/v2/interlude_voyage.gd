extends Control

signal finished

const P := preload("res://scripts/v2/theme_palette.gd")
const StoryScript := preload("res://scripts/v2/story_script_zh.gd")

var _cards := StoryScript.interlude_cards()
var _index := 0
var _audio: Node
var _card: ColorRect
var _engraving: TextureRect
var _progress: Label
var _turning := false
var _zoom_time := 0.0

@onready var _pages: Control = $Pages


func _ready() -> void:
	$Walnut.color = P.DEEP_BG
	var footer: HBoxContainer = $Footer
	footer.add_child(P.make_label("", 17, P.BRASS_BRIGHT, false))
	_progress = footer.get_child(0)
	_progress.size_flags_horizontal = SIZE_EXPAND_FILL
	_progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var next := P.make_button("繼續 ▸", "brass", 20, Vector2(148, 48))
	next.pressed.connect(_advance)
	footer.add_child(next)


func start_interlude(p_audio: Node) -> void:
	_audio = p_audio
	_audio.set_mood("interlude")
	_show_card()


func _show_card() -> void:
	var entry: Dictionary = _cards[_index]
	_card = ColorRect.new()
	_card.color = P.DEEP_BG
	_card.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_pages.add_child(_card)

	var layout := HBoxContainer.new()
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 34)
	_card.add_child(layout)

	var texture := P.load_tex(entry.plate)
	var fit := AspectRatioContainer.new()
	fit.size_flags_horizontal = SIZE_EXPAND_FILL
	fit.size_flags_stretch_ratio = 2.0
	fit.ratio = texture.get_width() / float(texture.get_height())
	layout.add_child(fit)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", P.panel_box(P.PAPER_DARK, P.BRASS_DARK, 2, 13, 13, 3, 12))
	fit.add_child(frame)
	var crop := Control.new()
	crop.clip_contents = true
	frame.add_child(crop)
	_engraving = TextureRect.new()
	_engraving.texture = texture
	_engraving.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_engraving.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_engraving.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	crop.add_child(_engraving)
	_zoom_time = 0.0

	var text_panel := PanelContainer.new()
	text_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	text_panel.size_flags_vertical = SIZE_SHRINK_CENTER
	text_panel.add_theme_stylebox_override("panel", P.panel_box(P.PAPER, P.BRASS_DARK, 1, 25, 24, 3, 10))
	layout.add_child(text_panel)

	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 15)
	text_panel.add_child(copy)
	copy.add_child(P.make_label(entry.date, 18, P.BRASS_DARK, false))
	copy.add_child(P.make_divider())
	copy.add_child(P.make_label(entry.title, 32))
	copy.add_child(P.make_label(entry.body, 21, P.INK_SOFT))
	_progress.text = "%s    %d / %d" % [["● ○ ○", "○ ● ○", "○ ○ ●"][_index], _index + 1, _cards.size()]


func _process(delta: float) -> void:
	if _engraving == null:
		return
	if GameSettings.reduced_motion:
		_engraving.scale = Vector2.ONE
	else:
		_zoom_time += delta
		_engraving.pivot_offset = _engraving.size * Vector2(0.58, 0.43)
		_engraving.scale = Vector2.ONE * (1.0 + 0.065 * minf(_zoom_time / 16.0, 1.0))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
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
