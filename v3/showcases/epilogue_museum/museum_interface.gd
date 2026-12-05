extends CanvasLayer

const PLAQUES := preload("res://v3/showcases/epilogue_museum/plaques.gd")
const GOLD := Color("#efcb8b")
const IVORY := Color("#fff3dc")
const MUTED := Color("#c5b9a6")

signal preset_requested(index: int)
signal locale_requested
signal tour_requested
signal stop_requested

var plaque_title: Label
var plaque_body: Label
var route_stop: Label
var title: Label
var gallery: Label
var nav: Array[Button] = []
var locale_button: Button
var tour_button: Button
var stop_button: Button
var serif := FontFile.new()


func _init() -> void:
	var error := serif.load_dynamic_font("res://assets/fonts/NotoSerifTC-Variable.ttf")
	assert(error == OK, "Could not open the gallery's serif font (%s)" % error_string(error))


func _ready() -> void:
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade(frame, 0.0, 0.0, 0, 144, true)
	_shade(frame, 1.0, 1.0, -256, 0, false)
	gallery = _label(frame, 17, GOLD)
	_place(gallery, 0, 0, 50, 32)
	title = _label(frame, 37, IVORY)
	_place(title, 0, 0, 49, 55)
	plaque_title = _label(frame, 29, GOLD)
	_place(plaque_title, 0, 1, 52, -205)
	plaque_body = _label(frame, 20, IVORY)
	_place(plaque_body, 0, 1, 52, -156)
	plaque_body.anchor_right = .54
	plaque_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var stations := HBoxContainer.new()
	stations.add_theme_constant_override("separation", 27)
	frame.add_child(stations)
	_place(stations, 0, 1, 50, -59)
	for i in range(5):
		var button := _button(stations)
		button.pressed.connect(func() -> void: preset_requested.emit(i))
		nav.append(button)
	var options := HBoxContainer.new()
	options.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	options.add_theme_constant_override("separation", 24)
	frame.add_child(options)
	_place(options, 1, 0, -50, 38)
	locale_button = _button(options)
	locale_button.pressed.connect(func() -> void: locale_requested.emit())
	tour_button = _button(options)
	tour_button.pressed.connect(func() -> void: tour_requested.emit())

	route_stop = _label(frame, 27, GOLD)
	route_stop.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(route_stop, 1, 1, -52, -156)
	route_stop.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stop_button = _button(frame)
	_place(stop_button, 1, 1, -52, -98)
	stop_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stop_button.pressed.connect(func() -> void: stop_requested.emit())


func update_copy(locale: String, preset: int, stop: int, touring: bool) -> void:
	var entries: Array = PLAQUES.ENTRIES[locale]
	var controls: Array = PLAQUES.CONTROLS[locale]
	gallery.text = PLAQUES.GALLERY[locale]
	title.text = entries[0][1]
	plaque_title.text = entries[preset][1] if preset != 0 else ""
	plaque_body.text = entries[preset][2]
	for i in range(nav.size()):
		nav[i].text = "%d  %s" % [i + 1, entries[i][0]]
		nav[i].add_theme_color_override("font_color", GOLD if i == preset else MUTED)
	locale_button.text = "%s  ·  %s" % [controls[0], locale]
	tour_button.text = controls[2] if touring else controls[1]
	tour_button.add_theme_color_override("font_color", GOLD if touring else MUTED)
	route_stop.visible = preset == 1
	stop_button.visible = preset == 1
	route_stop.text = "%s  ·  %s" % [PLAQUES.STOPS[locale][stop], PLAQUES.DATES[locale][stop]]
	stop_button.text = controls[3]


func _shade(parent: Control, anchor_top: float, anchor_bottom: float,
		top: float, bottom: float, reverse: bool) -> void:
	var shade := TextureRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	parent.add_child(shade)
	shade.anchor_right = 1.0
	shade.anchor_top = anchor_top
	shade.anchor_bottom = anchor_bottom
	shade.offset_top = top
	shade.offset_bottom = bottom
	var gradient := Gradient.new()
	var darkness := Color(.018, .025, .032, .84 if not reverse else .59)
	var clear := Color(.018, .025, .032, 0.0)
	gradient.colors = PackedColorArray([darkness, clear] if reverse else [clear, darkness])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	shade.texture = texture


func _place(control: Control, x: float, y: float, dx: float, dy: float) -> void:
	control.set_anchor_and_offset(SIDE_LEFT, x, dx)
	control.set_anchor_and_offset(SIDE_RIGHT, x, dx)
	control.set_anchor_and_offset(SIDE_TOP, y, dy)
	control.set_anchor_and_offset(SIDE_BOTTOM, y, dy)


func _label(parent: Node, size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", serif)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(.015, .02, .025, .9))
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _button(parent: Node) -> Button:
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", serif)
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", MUTED)
	button.add_theme_color_override("font_hover_color", IVORY)
	button.add_theme_color_override("font_pressed_color", GOLD)
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("hover", empty)
	button.add_theme_stylebox_override("pressed", empty)
	parent.add_child(button)
	return button
