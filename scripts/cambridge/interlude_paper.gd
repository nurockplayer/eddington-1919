extends Control
## Scrollable report-sheet presentation for clippings, letters and other archival inserts.

const Report := preload("res://scripts/cambridge/report_sheet.gd")
const Print := preload("res://scripts/styles/engraving.gd")
const Settings := preload("res://scripts/settings.gd")

signal action(id: String)

var body: VBoxContainer
var actions: HBoxContainer
var _face: Font
var _caption_face: Font


func _ready() -> void:
	var cjk := Fonts.cjk()
	_face = cjk
	_caption_face = cjk
	if L.current() == "en":
		var serif := Fonts.paper_serif(cjk)
		var italic: SystemFont = serif.duplicate()
		italic.font_italic = true
		_face = serif
		_caption_face = italic


func begin(wide := false, comparison := false, full_height := false) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if comparison:
		var shade := ColorRect.new()
		shade.color = Color(0.025, 0.025, 0.03, 0.30)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(shade)
	else:
		var tones := Gradient.new()
		tones.colors = PackedColorArray([Color("3d332b"), Color("211b18")])
		var ground := GradientTexture2D.new()
		ground.gradient = tones
		ground.fill = GradientTexture2D.FILL_RADIAL
		ground.fill_from = Vector2(0.5, 0.42)
		ground.fill_to = Vector2(1.0, 1.0)
		var cloth := TextureRect.new()
		cloth.texture = ground
		cloth.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cloth.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(cloth)

	var sheet := Panel.new()
	sheet.anchor_left = 0.08 if wide else 0.20
	sheet.anchor_right = 1.0 - sheet.anchor_left
	sheet.anchor_top = 0.08
	sheet.anchor_bottom = 0.29 if comparison else 0.92
	var page := Report.paper_style()
	page.bg_color = Print.PAPER
	sheet.add_theme_stylebox_override("panel", page)
	add_child(sheet)

	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 32
	layout.offset_right = -32
	layout.offset_top = 22
	layout.offset_bottom = -22
	layout.add_theme_constant_override("separation", 16)
	sheet.add_child(layout)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	scroll.get_v_scroll_bar().focus_mode = Control.FOCUS_ALL
	var track := StyleBoxFlat.new()
	track.bg_color = Report.PAPER.darkened(0.1)
	track.content_margin_left = 8
	scroll.get_v_scroll_bar().add_theme_stylebox_override("scroll", track)
	var thumb := track.duplicate() as StyleBoxFlat
	thumb.bg_color = Report.PAPER_EDGE
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		scroll.get_v_scroll_bar().add_theme_stylebox_override(state, thumb)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)
	body.sort_children.connect(_align_end_fold.bind(scroll, body))
	scroll.resized.connect(_align_end_fold.bind(scroll, body))

	actions = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 12)
	layout.add_child(actions)
	actions.hide()
	if not comparison and not full_height:
		var fit := _fit_page.bind(sheet, layout, scroll, body)
		body.minimum_size_changed.connect(fit)
		layout.minimum_size_changed.connect(fit)
		resized.connect(fit)
		sheet.tree_exited.connect(func(): resized.disconnect(fit))
		fit.call_deferred()
	show()


func _fit_page(sheet: Panel, layout: VBoxContainer, scroll: ScrollContainer, contents: VBoxContainer) -> void:
	var inset := layout.offset_top - layout.offset_bottom
	var furniture := layout.get_minimum_size().y - scroll.get_combined_minimum_size().y
	var height := clampf(ceilf(inset + furniture + contents.get_minimum_size().y), 200.0, size.y * 0.84)
	sheet.offset_top = (size.y * 0.84 - height) * 0.5
	sheet.offset_bottom = -sheet.offset_top


func _align_end_fold(scroll: ScrollContainer, contents: VBoxContainer) -> void:
	var height := scroll.size.y
	var natural_height := contents.get_minimum_size().y
	var padded_height := 0.0
	if natural_height > height:
		padded_height = natural_height + contents.get_theme_constant("separation")
		var end := floori(padded_height - height)
		for row: Control in contents.get_children():
			var bottom := row.position.y + row.size.y
			if row is Label and row.position.y < end and end < bottom:
				# Give the scroll range enough paper below the final line to
				# move the resting top edge past the interrupted text row.
				padded_height = height + ceilf(bottom)
				break
	if padded_height == contents.custom_minimum_size.y:
		return
	contents.custom_minimum_size.y = padded_height
	if padded_height > 0.0 and scroll.scroll_vertical >= floori(natural_height - height):
		scroll.set_deferred("scroll_vertical", ceili(padded_height))


func begin_plate(texture: Texture2D, place_date: String) -> void:
	begin(true, false, true)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var image := TextureRect.new()
	image.name = "OpeningPlate"
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(image)
	label(body, L.t("%s・歷史重建") % place_date, 18, true, true)


func engraving(parent: Control, texture: Texture2D, dimensions: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.custom_minimum_size = dimensions
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image


func headpiece() -> void:
	var layout := actions.get_parent()
	var image := engraving(layout, preload("res://assets/journey/07-eclipse-headpiece.png"), Vector2(100, 18))
	layout.move_child(image, 0)


func tailpiece(column_body: VBoxContainer) -> void:
	var image := engraving(column_body, preload("res://assets/journey/08-dividers-tailpiece.png"), Vector2(52, 48))
	image.name = "Tailpiece"


func label(parent: Container, text: String, font_size: int, centered := false, caption := false) -> void:
	var line := Label.new()
	line.text = text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if centered:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Settings.track_font(line, font_size)
	line.add_theme_font_override("font", _caption_face if caption else _face)
	line.add_theme_color_override("font_color", Color("65584b") if caption else Print.INK)
	parent.add_child(line)


func rule(parent: Container) -> void:
	var ink := StyleBoxLine.new()
	ink.color = Report.PAPER_EDGE
	var rule_line := HSeparator.new()
	rule_line.add_theme_stylebox_override("separator", ink)
	parent.add_child(rule_line)


func columns(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	parent.add_child(row)
	return row


func column(row: BoxContainer) -> VBoxContainer:
	var contents := VBoxContainer.new()
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation", 10)
	row.add_child(contents)
	return contents


func section(parent: Container, title: String, paragraphs: Array, source: String) -> void:
	if not title.is_empty():
		label(parent, title, 32)
	for paragraph in paragraphs:
		label(parent, paragraph, 24)
	if not source.is_empty():
		label(parent, source, 18, false, true)


func button(parent: Container, text: String, id: String, font_size := 21) -> Button:
	var control := Button.new()
	control.text = text
	# The centred footer uses the button's natural width. Tray and heading
	# buttons expand into their columns and can wrap within them.
	if parent != actions:
		control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Settings.track_font(control, font_size)
	control.add_theme_font_override("font", _face)
	var slip := StyleBoxFlat.new()
	slip.bg_color = Print.PAPER
	slip.border_color = Print.INK
	slip.border_width_bottom = 1
	slip.set_content_margin_all(8)
	slip.content_margin_left = 12
	slip.content_margin_right = 12
	var active: StyleBoxFlat = slip.duplicate()
	active.bg_color = Print.INK
	active.set_border_width_all(3)
	for state in ["normal", "disabled"]:
		control.add_theme_stylebox_override(state, slip)
	for state in ["focus", "hover", "pressed", "hover_pressed"]:
		control.add_theme_stylebox_override(state, active)
		control.add_theme_color_override("font_" + state + "_color", Print.PAPER)
	control.add_theme_color_override("font_color", Print.INK)
	control.add_theme_color_override("font_disabled_color", Color("65584b"))
	control.pressed.connect(func(): action.emit(id))
	parent.add_child(control)
	return control


func advance(text: String) -> void:
	actions.show()
	button(actions, text, "advance").grab_focus()
