extends RefCounted
## Print furniture shared by the measuring table and the Cambridge lightbox.

const Engraving := preload("res://scripts/styles/engraving.gd")
const Settings := preload("res://scripts/settings.gd")

const CREAM := Engraving.PAPER
const INK := Engraving.INK
const BLUE := Color("dce6e9")
const BLUE_INK := Color("253f53")
const MUTED := Color("514b41")
const RED_INK := Color("803d35")
const GREEN_INK := Color("285846")


static func frame(paper: Color, ink: Color, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = paper
	style.border_color = ink
	style.set_border_width_all(1)
	style.set_content_margin_all(margin)
	return style


static func rule(control: Control, ink: Color) -> void:
	control.draw_rect(Rect2(Vector2.ZERO, control.size).grow(-4.0), ink, false, 1.0)


static func theme_for(serif: SystemFont, measuring_desk := false) -> Theme:
	var theme := Theme.new()
	theme.default_font = serif
	for font_name in ["bold_font", "italics_font", "bold_italics_font"]:
		var emphasis: SystemFont = serif.duplicate()
		emphasis.font_weight = 700 if "bold" in font_name else 400
		emphasis.font_italic = "italics" in font_name
		theme.set_font(font_name, "RichTextLabel", emphasis)
	var caps := FontVariation.new()
	caps.base_font = serif
	caps.opentype_features = {"smcp": 1}
	theme.set_type_variation("EvidenceHeading", "Label")
	theme.set_font("font", "EvidenceHeading", caps)

	var ink := INK if measuring_desk else BLUE_INK
	var normal := frame(CREAM, ink, 8)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = ink if measuring_desk else BLUE
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = ink
	var disabled: StyleBoxFlat = normal.duplicate()
	disabled.border_color = MUTED
	var focus := frame(CREAM, ink, 0)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("hover_pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_stylebox("focus", "Button", pressed if measuring_desk else focus)
	for type in ["Button", "CheckBox"]:
		for state in ["font_color", "font_hover_color", "font_focus_color"]:
			theme.set_color(state, type, ink)
		theme.set_color("font_disabled_color", type, MUTED)
	if measuring_desk:
		for state in ["font_hover_color", "font_focus_color"]:
			theme.set_color(state, "Button", CREAM)
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, "Button", CREAM)
		theme.set_color(state, "CheckBox", ink)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "CheckBox", focus)
	for state in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
		theme.set_icon(state, "CheckBox", _check_mark(state.begins_with("checked"),
			MUTED if state.ends_with("disabled") else ink))

	theme.set_stylebox("panel", "TooltipPanel", frame(CREAM, ink, 8))
	theme.set_color("font_color", "TooltipLabel", INK)
	return theme


static func button(text: String, points := 20) -> Button:
	var label := Button.new()
	label.text = text
	label.focus_mode = Control.FOCUS_ALL
	Settings.track_font(label, points)
	return label


static func _check_mark(checked: bool, ink: Color) -> ImageTexture:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(1, 1, 14, 14), ink)
	image.fill_rect(Rect2i(3, 3, 10, 10), CREAM)
	if checked:
		for p in [Vector2i(4, 7), Vector2i(5, 8), Vector2i(6, 9),
				Vector2i(7, 8), Vector2i(8, 7), Vector2i(9, 6), Vector2i(10, 5)]:
			image.fill_rect(Rect2i(p, Vector2i(2, 2)), ink)
	return ImageTexture.create_from_image(image)
