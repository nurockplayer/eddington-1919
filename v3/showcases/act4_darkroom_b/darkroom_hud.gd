extends CanvasLayer

const PARCHMENT := Color("#fff1da")
const BRASS := Color("#edb77c")
const MUTED := Color("#cbbeb3")
const PALE_BLUE := Color("#c3e4ff")

var _serif := SystemFont.new()
var _sans := SystemFont.new()
var _plate: Label
var _measure: Label
var _context: Label
var _camera: Label
var _comparator: Label
var _morse: Label


func _ready() -> void:
	_serif.font_names = PackedStringArray(["Baskerville", "Georgia", "Liberation Serif"])
	_sans.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "Liberation Sans"])
	_sans.font_weight = 550
	var canvas := Control.new()
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_gradient(canvas, false, 305)
	_gradient(canvas, true, 285)

	_label(canvas, "ROÇA SUNDY   /   PRÍNCIPE", Vector2(61, 36), 22, BRASS)
	_label(canvas, "16 Plates in the Ruby Glow", Vector2(57, 63), 65, PARCHMENT, true)
	_label(canvas, "29 MAY–2 JUNE 1919", Vector2(61, 147), 21, MUTED)
	_camera = _label(canvas, "", Vector2(-61, 50), 24, PARCHMENT, false, true)
	_label(canvas, "1–5  CAMERA VIEWS", Vector2(-61, 86), 18, MUTED, false, true)

	_rule(canvas, Vector2(61, -187), 410)
	_plate = _label(canvas, "", Vector2(61, -172), 20, BRASS, false, false, true)
	_measure = _label(canvas, "", Vector2(57, -143), 50, PARCHMENT, true, false, true)
	_context = _label(canvas, "", Vector2(61, -78), 21, MUTED, false, false, true)
	_label(canvas, "← / →  OR  P    SELECT PLATE", Vector2(61, -45), 18, MUTED, false, false, true)

	_comparator = _label(canvas, "", Vector2(-61, -102), 20, BRASS, false, true, true)
	_morse = _label(canvas, "", Vector2(-61, -69), 20, MUTED, false, true, true)


func update_readout(plate: int, usable: bool, preset: String, blink: bool, reference: bool,
		key_down: bool) -> void:
	_plate.text = "PLATE %02d  /  16   •   %s" % [plate, "HYADES VISIBLE" if usable else "CLOUD-VEILED"]
	_plate.modulate = PALE_BLUE if usable else Color.WHITE
	_measure.text = "1.61″ ± 0.30″" if usable else "Exposure lost"
	_context.text = "Príncipe deflection from the two usable plates" if usable else "Cloud obscured the stars on this plate"
	_camera.text = preset
	_comparator.text = "B   COMPARATOR    %s" % (("REFERENCE" if reference else "ECLIPSE") if blink else "OFF")
	_morse.text = "SPACE   TELEGRAPH    %s" % ("KEY DOWN" if key_down else "READY")
	_morse.modulate = BRASS if key_down else Color.WHITE


func _label(canvas: Control, text: String, point: Vector2, size: int, color: Color, serif := false,
		right := false, bottom := false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _serif if serif else _sans)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", size)
	canvas.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if right else Control.PRESET_TOP_LEFT)
	if bottom:
		label.anchor_top = 1.0
		label.anchor_bottom = 1.0
	label.offset_top = point.y
	label.offset_bottom = point.y + size + 8
	label.offset_left = point.x - (640 if right else 0)
	label.offset_right = point.x if right else point.x + 850
	if right:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label


func _rule(canvas: Control, point: Vector2, width: int) -> void:
	var line := ColorRect.new()
	line.color = Color("#a36446")
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(line)
	line.anchor_top = 1.0
	line.anchor_bottom = 1.0
	line.offset_left = point.x
	line.offset_right = point.x + width
	line.offset_top = point.y
	line.offset_bottom = point.y + 1


func _gradient(canvas: Control, bottom: bool, height: float) -> void:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.023, 0.010, 0.012, 0.93), Color(0.023, 0.010, 0.012, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill_to = Vector2(0.0, 1.0)
	if bottom:
		texture.fill_from = Vector2(0.0, 1.0)
		texture.fill_to = Vector2.ZERO
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	shade.offset_top = -height if bottom else 0.0
	shade.offset_bottom = 0.0 if bottom else height
