extends CanvasLayer

signal preset_picked(index: int)

const NAMES := ["Overview", "Berlin letter", "Micrometer", "Metronome", "Morse key", "Gravitometer"]
const HINTS := [
    "Choose an instrument · click the journal clasp to release it",
    "E or click the envelope to cut the wax",
    "Scroll or Q / E to focus the plate",
    "↑ / ↓ or T to move the tempo weight",
    "Space or click to tap the key",
    "← / → or G to turn the vernier",
]

var buttons: Array[Button] = []
var readout := Label.new()
var action := Label.new()


func _ready() -> void:
    var canvas := Control.new()
    add_child(canvas)
    canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var masthead := VBoxContainer.new()
    canvas.add_child(masthead)
    masthead.position = Vector2(48, 39)
    masthead.mouse_filter = Control.MOUSE_FILTER_IGNORE
    masthead.add_theme_constant_override("separation", 7)
    masthead.add_child(label("OPTICAL CRAFT   /   1919", 17, Color("#d7b171")))
    masthead.add_child(label("Eddington’s workbench", 34, Color("#f6e8ce")))

    var footer := PanelContainer.new()
    canvas.add_child(footer)
    footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    footer.offset_left = 48
    footer.offset_right = -48
    footer.offset_top = -118
    footer.offset_bottom = -31
    footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    footer.add_theme_stylebox_override("panel", chrome(Color("#121b19ef"), Color("#837150")))
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 7)
    footer.add_child(content)

    var choices := HBoxContainer.new()
    choices.add_theme_constant_override("separation", 7)
    content.add_child(choices)
    for i in NAMES.size():
        var tab := Button.new()
        tab.text = "%d  %s" % [i, NAMES[i]]
        tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
        tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
        tab.focus_mode = Control.FOCUS_NONE
        tab.toggle_mode = true
        tab.add_theme_font_size_override("font_size", 18)
        tab.add_theme_color_override("font_color", Color("#e3dac7"))
        tab.add_theme_color_override("font_pressed_color", Color("#191b16"))
        tab.add_theme_color_override("font_hover_color", Color("#fff3d8"))
        tab.add_theme_stylebox_override("normal", chrome(Color("#242d27"), Color("#4d5141")))
        tab.add_theme_stylebox_override("hover", chrome(Color("#3c4637"), Color("#9a8254")))
        tab.add_theme_stylebox_override("pressed", chrome(Color("#ddbb78"), Color("#f0cf8b")))
        tab.add_theme_stylebox_override("hover_pressed", chrome(Color("#ebc989"), Color("#f0cf8b")))
        tab.pressed.connect(func() -> void: preset_picked.emit(i))
        choices.add_child(tab)
        buttons.append(tab)

    var info := HBoxContainer.new()
    content.add_child(info)
    configure_label(action, 17, Color("#dcd5bf"))
    action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info.add_child(action)
    configure_label(readout, 17, Color("#efc783"))
    info.add_child(readout)


func select_preset(index: int) -> void:
    for i in buttons.size():
        buttons[i].set_pressed_no_signal(i == index)
    action.text = HINTS[index]


func update_readout(index: int, opened: bool, focus: float, bpm: float, detent: int) -> void:
    match index:
        0: readout.text = ""
        1:
            action.text = "Einstein’s 1915 prediction" if opened else HINTS[1]
            readout.text = "OPEN" if opened else "SEALED"
        2: readout.text = "%d%% FOCUS" % roundi(focus * 100.0)
        3: readout.text = "%d BPM" % roundi(bpm)
        4: readout.text = "645 Hz"
        5: readout.text = "EINSTEIN  1.75″" if detent else "NEWTON  0.87″"


func label(value: String, size: int, tint: Color) -> Label:
    var result := Label.new()
    result.text = value
    configure_label(result, size, tint)
    return result


func configure_label(result: Label, size: int, tint: Color) -> void:
    result.mouse_filter = Control.MOUSE_FILTER_IGNORE
    result.add_theme_font_size_override("font_size", size)
    result.add_theme_color_override("font_color", tint)
    result.add_theme_color_override("font_shadow_color", Color("#0b100f"))
    result.add_theme_constant_override("shadow_offset_y", 2)


func chrome(fill: Color, edge: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = edge
    style.set_border_width_all(1)
    style.set_corner_radius_all(5)
    style.content_margin_left = 13
    style.content_margin_right = 12
    style.content_margin_top = 8
    style.content_margin_bottom = 8
    return style
