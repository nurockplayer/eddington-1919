extends RefCounted
## Self-made procedural artwork. Brief: draw a copperplate walnut bench, brass
## comparator and vernier, ruled telegraph stationery, and a straight Morse key.
## Palette and screwed mount are based on the accepted station console (#719).

const P := preload("res://scripts/v2/theme_palette.gd")
const WALNUT := Color("#805440")
const END_GRAIN := Color("#50352a")
const METAL := Color("#c5a276")
const METAL_LIGHT := Color("#ecd4a1")
const METAL_SHADE := Color("#765232")
const OXIDE := Color("#843e24")
const REFERENCE := Color("#274451")
const HOLDER_RIM := 31.0
const HOLDER_SHADOW := 7.0


static func bench(canvas: Control) -> void:
	var bounds := Rect2(Vector2(-16, -16), canvas.size + Vector2(32, 32))
	canvas.draw_rect(bounds, END_GRAIN)
	var top := bounds.grow(-4)
	canvas.draw_rect(top, WALNUT)
	for y in range(4, int(top.size.y) - 3, 4):
		var grain := PackedVector2Array()
		for x in range(0, int(top.size.x), 16):
			grain.append(top.position + Vector2(x, y + 1.8 * sin(x * 0.028 + y * 0.21)))
		canvas.draw_polyline(grain, Color(P.INK, 0.28), 1.0, true)
	canvas.draw_rect(top, METAL_SHADE, false, 2.0)


static func brass(canvas: Control, rect: Rect2) -> void:
	canvas.draw_rect(Rect2(rect.position + Vector2(0, 4), rect.size), P.INK)
	canvas.draw_rect(rect, METAL_SHADE)
	var face := rect.grow(-3)
	canvas.draw_rect(face, METAL)
	for run in range(6, ceili(face.size.x + face.size.y), 6):
		var from := Vector2(maxf(0, run - face.size.y), minf(run, face.size.y))
		var to := Vector2(minf(run, face.size.x), maxf(0, run - face.size.x))
		canvas.draw_line(face.position + from, face.position + to, Color(METAL_SHADE, 0.36), 0.8, true)
	canvas.draw_rect(face, METAL_LIGHT, false, 1.0)


static func screw(canvas: Control, center: Vector2) -> void:
	canvas.draw_circle(center, 5.0, P.INK_SOFT, true, -1, true)
	canvas.draw_circle(center - Vector2(0, 1), 3.6, METAL_LIGHT, true, -1, true)
	canvas.draw_line(center - Vector2(2, 2), center + Vector2(2, 1), P.INK_SOFT, 1.3, true)


static func holder(canvas: Control, glass: Rect2) -> void:
	var bed := glass.grow(HOLDER_RIM)
	canvas.draw_rect(Rect2(bed.position + Vector2(0, HOLDER_SHADOW), bed.size), P.INK)
	canvas.draw_rect(bed, END_GRAIN)
	for y in range(3, int(bed.size.y), 4):
		var line := bed.position + Vector2(0, y)
		canvas.draw_line(line, line + Vector2(bed.size.x, 0), Color(P.INK, 0.46), 1.0, true)
	brass(canvas, glass.grow(22))
	canvas.draw_rect(glass.grow(6), P.INK)
	canvas.draw_rect(glass.grow(8), METAL_SHADE, false, 2.0)
	for x in [glass.position.x - 14, glass.end.x + 14]:
		for y in [glass.position.y - 14, glass.end.y + 14]:
			screw(canvas, Vector2(x, y))
	for y in [glass.position.y + glass.size.y * 0.25, glass.end.y - glass.size.y * 0.25]:
		for x in [glass.position.x - 7, glass.end.x - 5]:
			brass(canvas, Rect2(x, y - 9, 12, 18))


static func paper(canvas: Control, sheet: Rect2, stock: Color) -> void:
	canvas.draw_rect(Rect2(sheet.position + Vector2(5, 8), sheet.size), Color(P.INK, 0.24))
	canvas.draw_rect(Rect2(sheet.position + Vector2(2, 4), sheet.size), Color(P.INK, 0.44))
	canvas.draw_rect(Rect2(sheet.position + Vector2(0, 3), sheet.size), stock.darkened(0.30))
	canvas.draw_rect(sheet, stock)
	canvas.draw_line(sheet.position, Vector2(sheet.end.x, sheet.position.y), stock.lightened(0.30))


static func plate_envelope(canvas: Control) -> void:
	var sheet := Rect2(Vector2.ZERO, canvas.size).grow(6)
	var stock := Color("#debf8b")
	paper(canvas, sheet, stock)
	var left := Vector2(sheet.position.x, sheet.end.y - 150)
	var tip := Vector2(sheet.get_center().x, sheet.end.y - 65)
	var right := Vector2(sheet.end.x, sheet.end.y - 150)
	var flap := PackedVector2Array([left, tip + Vector2(0, 2), right])
	canvas.draw_colored_polygon(flap, stock.lightened(0.22))
	canvas.draw_polyline(flap, Color(METAL_SHADE, 0.65), 1.0, true)
	canvas.draw_line(left, Vector2(sheet.position.x + 36, sheet.end.y), Color(METAL_SHADE, 0.35))
	canvas.draw_line(right, sheet.end - Vector2(36, 0), Color(METAL_SHADE, 0.35))


static func graph_sheet(canvas: Control) -> void:
	var sheet := Rect2(Vector2.ZERO, canvas.size).grow(6)
	paper(canvas, sheet, Color("#f4ead4"))
	canvas.draw_line(sheet.position + Vector2(3, 0), Vector2(sheet.position.x + 3, sheet.end.y), Color(REFERENCE, 0.42))


static func telegraph_form(canvas: Control) -> void:
	var sheet := Rect2(Vector2.ZERO, canvas.size).grow(23)
	paper(canvas, sheet, Color("#eaddbf"))
	canvas.draw_rect(sheet.grow(-12), OXIDE, false, 1.0)


static func rule(label: Label, ink: Color) -> void:
	label.draw.connect(func():
		for offset in [0.0, 2.0]:
			var y: float = label.size.y + offset
			label.draw_line(Vector2(0, y), Vector2(label.size.x, y), ink, 1.0)
	)


static func face(button: Button) -> void:
	var colors := [METAL, METAL_LIGHT, P.BRASS, Color("#a68c70")]
	var states := ["normal", "hover", "pressed", "disabled"]
	for i in states.size():
		button.add_theme_stylebox_override(states[i], P.panel_box(colors[i], P.INK_SOFT, 1, 12, 6, 1, 3))
	for state in ["", "_hover", "_focus", "_pressed", "_hover_pressed", "_disabled"]:
		button.add_theme_color_override("font" + state + "_color", P.INK_SOFT)
	var focus := P.panel_box(Color.TRANSPARENT, REFERENCE, 2, 12, 6, 1, 0)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)


static func form_choice(button: Button, line_number := 0) -> void:
	var slip := line_number == 0
	var base := P.panel_box(Color("#f5ead0") if slip else Color.TRANSPARENT, OXIDE, 0, 8, 4, 0, 0)
	base.content_margin_left = 36
	if slip:
		base.border_color = Color("#ae8b64")
		base.border_width_bottom = 2
		base.border_width_right = 1
		button.add_theme_font_override("font", P.serif_font())
	for state in ["normal", "hover", "disabled"]:
		button.add_theme_stylebox_override(state, base)
	var selected := base.duplicate() as StyleBoxFlat
	selected.bg_color = Color("#d9c49c")
	for state in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, selected)
	for state in ["", "_hover", "_focus", "_pressed", "_hover_pressed"]:
		button.add_theme_color_override("font" + state + "_color", P.INK)
	var focus := P.panel_box(Color.TRANSPARENT, REFERENCE, 1, 0, 0, 0, 0)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	button.draw.connect(func():
		var y := button.size.y * 0.5
		var mark := Vector2(17, y)
		var pencil := Color("#354750")
		if slip:
			button.draw_rect(Rect2(mark - Vector2(7, 7), Vector2(14, 14)), Color(OXIDE, 0.65), false, 2.0)
			if button.button_pressed:
				button.draw_polyline(PackedVector2Array([mark + Vector2(-7, -1), mark + Vector2(-2, 5), mark + Vector2(9, -8)]), pencil, 2.4, true)
		else:
			button.draw_line(Vector2(0, button.size.y - 1), button.size - Vector2(0, 1), OXIDE)
			button.draw_line(Vector2(31, 0), Vector2(31, button.size.y), Color(OXIDE, 0.55))
			var font := button.get_theme_font("font")
			var px := button.get_theme_font_size("font_size")
			button.draw_string(font, Vector2(0, y + (font.get_ascent(px) - font.get_descent(px)) * 0.5), str(line_number), HORIZONTAL_ALIGNMENT_CENTER, 32, px, OXIDE)
			if button.button_pressed:
				button.draw_arc(mark, 12, -0.5, TAU - 0.35, 24, pencil, 2.0, true)
	)


static func vernier(dial: HSlider) -> void:
	# Preserve Godot's range, drag, wheel and focus behavior. The invisible
	# grabber sets the same inset that the engraved index travels between.
	var grabber := ImageTexture.create_from_image(Image.create_empty(30, 1, false, Image.FORMAT_RGBA8))
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		dial.add_theme_icon_override(icon, grabber)
	for style in ["slider", "grabber_area", "grabber_area_highlight"]:
		dial.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	dial.draw.connect(func():
		var y := dial.size.y * 0.5
		var width := dial.size.x
		brass(dial, Rect2(0, y - 14, width, 27))
		dial.draw_rect(Rect2(10, y - 6, width - 20, 16), METAL_LIGHT)
		for i in range(71):
			var x := lerpf(15, width - 15, i / 70.0)
			var length := 10 if i % 10 == 0 else (7 if i % 5 == 0 else 4)
			dial.draw_line(Vector2(x, y + 8), Vector2(x, y + 8 - length), P.INK_SOFT, 1.0, true)
		var x := lerpf(15, width - 15, dial.ratio)
		var carriage := Rect2(x - 14, y - 14, 28, 16)
		dial.draw_rect(carriage, P.INK if dial.has_focus() else METAL_SHADE)
		dial.draw_rect(carriage.grow(-2), METAL_LIGHT)
		for tick in range(-10, 11, 4):
			dial.draw_line(Vector2(x + tick, y - 11), Vector2(x + tick, y - 4), METAL_SHADE, 1.0, true)
		dial.draw_colored_polygon(PackedVector2Array([Vector2(x - 4, y - 4), Vector2(x + 4, y - 4), Vector2(x, y + 5)]), OXIDE)
	)


static func telegraph_key(button: Button) -> void:
	face(button)
	var plate := P.panel_box(Color.TRANSPARENT, OXIDE, 0, 8, 0, 0, 0)
	plate.content_margin_top = 78
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, plate)
	button.draw.connect(func():
		button.draw_set_transform(Vector2(0, 40), 0.0, Vector2(2, 2))
		var down := 7.0 if button.button_pressed else 0.0
		brass(button, Rect2(12, -18, 91, 32))
		button.draw_rect(Rect2(16, 7, 83, 6), END_GRAIN)
		button.draw_rect(Rect2(20, 4, 73, 4), METAL_SHADE)
		button.draw_rect(Rect2(40, 0, 5, 6), METAL_SHADE)
		button.draw_rect(Rect2(73, -5, 10, 12), P.INK)
		button.draw_line(Vector2(28, -8 + down), Vector2(89, -3), P.INK, 4.0, true)
		button.draw_line(Vector2(31, -9 + down), Vector2(88, -4), METAL_LIGHT, 1.0, true)
		button.draw_rect(Rect2(24, -13 + down, 18, 6), P.INK)
		button.draw_line(Vector2(26, -12 + down), Vector2(40, -12 + down), METAL_LIGHT, 1.0)
		button.draw_line(Vector2(101, -8), Vector2(101, 8), P.INK, 2.0)
	)


static func ticker(tape: Control) -> void:
	var w := tape.size.x
	var h := tape.size.y
	var paper := PackedVector2Array([Vector2.ZERO, Vector2(w - 5, 0), Vector2(w, h * 0.24),
		Vector2(w - 6, h * 0.44), Vector2(w - 1, h * 0.65), Vector2(w - 7, h), Vector2(0, h)])
	tape.draw_colored_polygon(paper, Color("#fff0cd"))
	for y in [1.0, h - 1.0]:
		tape.draw_line(Vector2(0, y), Vector2(w - 8, y), Color("#b59c78"))
