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
	var bed := glass.grow(31)
	canvas.draw_rect(Rect2(bed.position + Vector2(0, 7), bed.size), P.INK)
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


static func stationery(canvas: Control, padding: int, ink: Color) -> void:
	var sheet := Rect2(Vector2.ZERO, canvas.size).grow(padding)
	canvas.draw_rect(Rect2(sheet.position + Vector2(0, 4), sheet.size), Color(P.INK, 0.5))
	canvas.draw_rect(sheet, P.PAPER)
	canvas.draw_rect(sheet, ink, false, 1.0)
	canvas.draw_rect(sheet.grow(-3), Color(ink, 0.48), false, 1.0)


static func rule(label: Label, ink: Color) -> void:
	label.draw.connect(func():
		for offset in [0.0, 2.0]:
			var y: float = label.size.y + offset
			label.draw_line(Vector2(0, y), Vector2(label.size.x, y), ink, 1.0)
	)


static func face(button: Button, metal: bool) -> void:
	var colors := [METAL, METAL_LIGHT, P.BRASS, Color("#a68c70")] if metal else [
		Color("#f7edda"), Color("#fff6e3"), Color("#e6c68e"), P.PAPER_DARK
	]
	var ink := P.INK_SOFT if metal else OXIDE
	var pad := 12 if metal else 16
	var states := ["normal", "hover", "pressed", "disabled"]
	for i in states.size():
		button.add_theme_stylebox_override(states[i], P.panel_box(colors[i], ink, 1, pad, 6, 1, 3 if metal else 0))
	for state in ["", "_hover", "_focus", "_pressed", "_hover_pressed", "_disabled"]:
		button.add_theme_color_override("font" + state + "_color", P.INK_SOFT)
	var focus := P.panel_box(Color.TRANSPARENT, REFERENCE, 2, pad, 6, 1, 0)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)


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
	face(button, true)
	button.draw.connect(func():
		var y := button.size.y * 0.5 + (2 if button.button_pressed else 0)
		var ink := Color(P.INK_SOFT, 0.55 if button.disabled else 1.0)
		button.draw_rect(Rect2(15, y + 7, 83, 6), END_GRAIN)
		button.draw_rect(Rect2(20, y + 4, 73, 4), METAL_SHADE)
		button.draw_rect(Rect2(73, y - 5, 10, 12), ink)
		button.draw_line(Vector2(28, y - 8), Vector2(89, y - 3), ink, 4.0, true)
		button.draw_line(Vector2(31, y - 9), Vector2(88, y - 4), METAL_LIGHT, 1.0, true)
		button.draw_rect(Rect2(24, y - 13, 18, 6), ink)
		button.draw_line(Vector2(26, y - 12), Vector2(40, y - 12), METAL_LIGHT, 1.0)
	)
