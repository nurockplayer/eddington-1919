extends Node2D
## The four glass-plate compositions are drawn into the same projector viewport.

const INK := Color("#38271d")
const RULE := Color("#927450")
const PAPER := Color("#e1cd9e")
const ACCENT := Color("#7c4629")
const WIDTH := 1440
const HEIGHT := 760

var slide := 0
var serif := SystemFont.new()
var eclipse: ImageTexture


func _ready() -> void:
	serif.font_names = PackedStringArray(["Baskerville", "Georgia", "Liberation Serif"])
	var image := Image.load_from_file(ProjectSettings.globalize_path(
		"res://v3/showcases/act5_london_a/assets/principe-1919.jpg"))
	eclipse = ImageTexture.create_from_image(image)


func _draw() -> void:
	draw_rect(Rect2(0, 0, WIDTH, HEIGHT), PAPER)
	draw_rect(Rect2(30, 27, 1380, 705), RULE, false, 2.0)
	for origin: Vector2 in [Vector2(36, 33), Vector2(1395, 33), Vector2(36, 717), Vector2(1395, 717)]:
		draw_rect(Rect2(origin, Vector2(9, 9)), ACCENT)
	text_at("THE DEFLECTION OF STARLIGHT", Vector2(76, 76), 31, ACCENT)
	text_at("29 MAY 1919", Vector2(1195, 76), 25, ACCENT)
	draw_line(Vector2(73, 96), Vector2(1367, 96), RULE, 2.0)
	draw_line(Vector2(73, 666), Vector2(1367, 666), RULE, 2.0)
	text_at("ROYAL SOCIETY  /  ROYAL ASTRONOMICAL SOCIETY", Vector2(76, 704), 25, ACCENT)
	text_at(["I", "II", "III", "IV"][slide], Vector2(1323, 704), 27, ACCENT)
	match slide:
		0: draw_newton()
		1: draw_principe()
		2: draw_sobral()
		3: draw_verdict()


func draw_newton() -> void:
	text_at("Newton’s prediction", Vector2(750, 237), 63)
	text_at("0.87″", Vector2(750, 404), 170, ACCENT)
	text_at("Deflection at the Sun’s limb", Vector2(756, 487), 40)
	text_at("The corpuscular calculation", Vector2(756, 548), 32, RULE)
	var sun := Vector2(390, 420)
	draw_arc(sun, 93, 0, TAU, 120, INK, 3, true)
	draw_arc(sun, 100, 0, TAU, 120, RULE, 1, true)
	for i in range(20):
		var a := TAU * i / 20
		draw_line(sun + Vector2.from_angle(a) * 110, sun + Vector2.from_angle(a) * 120, RULE, 1.0)
	for j in range(3):
		var curve := PackedVector2Array()
		for i in range(90):
			var f := i / 89.0
			curve.append(Vector2(119 + 548 * f, 270 - j * 28 + f * f * 68))
		draw_polyline(curve, INK, 3.0, true)
		arrow(curve[-5], curve[-1], INK)
	text_at("SUN", sun + Vector2(-29, 11), 29, RULE)
	text_at("Apparent bending shown enlarged", Vector2(160, 600), 27, RULE)


func draw_principe() -> void:
	var photo := Rect2(78, 157, 776, 389)
	draw_rect(photo.grow(5), RULE)
	draw_texture_rect_region(eclipse, photo, Rect2(103, 0, 717, 360), Color("#eddeb8"))
	for point: Vector2 in [Vector2(225, 253), Vector2(346, 214), Vector2(589, 229),
			Vector2(697, 372), Vector2(540, 485)]:
		draw_circle(point, 4.0, PAPER, true, -1, true)
		arrow(point + (point - photo.get_center()).normalized() * 8,
			point + (point - photo.get_center()).normalized() * 30, PAPER)
	text_at("Príncipe plate", Vector2(908, 230), 57)
	text_at("1.61″", Vector2(899, 369), 118, ACCENT)
	text_at("± 0.30″ probable error", Vector2(908, 430), 39)
	text_at("Two measurable plates", Vector2(908, 501), 35, RULE)
	text_at("Príncipe eclipse photograph  /  Hyades vectors shown schematically", Vector2(79, 594), 29, RULE)


func draw_sobral() -> void:
	text_at("Sobral’s four-inch lens", Vector2(78, 186), 57)
	text_at("1.98″ ± 0.12″", Vector2(959, 184), 55, ACCENT)
	var newton_x := chart_x(0.87)
	var einstein_x := chart_x(1.75)
	for i in range(5):
		var value := 0.5 + 0.5 * i
		var x := chart_x(value)
		draw_line(Vector2(x, 319), Vector2(x, 548), Color("#b29b71"), 1.0)
		text_at("%.1f″" % value, Vector2(x - 25, 595), 25, RULE)
	draw_line(Vector2(356, 548), Vector2(1302, 548), INK, 2.0)
	draw_dashed_line(Vector2(newton_x, 294), Vector2(newton_x, 548), RULE, 2, 11)
	draw_line(Vector2(einstein_x, 294), Vector2(einstein_x, 548), ACCENT, 4)
	text_at("Newton  0.87″", Vector2(newton_x - 97, 271), 28, RULE)
	text_at("Einstein  1.75″", Vector2(einstein_x - 97, 271), 30, ACCENT)
	error_bar("Príncipe", 1.61, 0.30, 382)
	error_bar("Sobral 4-inch", 1.98, 0.12, 477)
	text_at("Estimated deflection at the Sun’s limb  /  bars show probable error", Vector2(78, 634), 29, RULE)


func draw_verdict() -> void:
	var eclipse_center := Vector2(319, 393)
	for i in range(18):
		var a := TAU * i / 18
		draw_arc(eclipse_center, 137 + i * 1.4, a, a + 1.35, 43, Color(0.50, 0.28, 0.15, 0.28), 2, true)
	draw_circle(eclipse_center, 122, INK, true, -1, true)
	draw_arc(eclipse_center, 129, 0, TAU, 120, ACCENT, 4, true)
	for i in range(7):
		var p := Vector2(77 + i * 76, 220 + 15 * sin(i * 4.6))
		draw_line(p - Vector2(5, 0), p + Vector2(5, 0), RULE, 2.0)
		draw_line(p - Vector2(0, 5), p + Vector2(0, 5), RULE, 2.0)
	text_at("The verdict", Vector2(587, 282), 94)
	text_at("Starlight bends.", Vector2(595, 401), 76, ACCENT)
	text_at("The measurements favour Einstein’s", Vector2(602, 485), 39)
	text_at("prediction of curved spacetime.", Vector2(602, 535), 39)


func text_at(label: String, origin: Vector2, height: int, color := INK) -> void:
	draw_string(serif, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, height, color)


func chart_x(value: float) -> float:
	return 355.0 + (value - 0.5) * 458.0


func error_bar(label: String, value: float, error: float, y: float) -> void:
	var left := chart_x(value - error)
	var right := chart_x(value + error)
	var x := chart_x(value)
	text_at(label, Vector2(79, y + 15), 38)
	draw_line(Vector2(left, y), Vector2(right, y), INK, 5.0, true)
	for end in [left, right]:
		draw_line(Vector2(end, y - 13), Vector2(end, y + 13), INK, 3.0, true)
	draw_circle(Vector2(x, y), 13, ACCENT, true, -1, true)
	draw_circle(Vector2(x, y), 6, PAPER, true, -1, true)


func arrow(from: Vector2, to: Vector2, color: Color) -> void:
	draw_line(from, to, color, 2.5, true)
	var d := (to - from).normalized()
	for angle in [-0.60, 0.60]:
		draw_line(to, to - 11.0 * d.rotated(angle), color, 2.0, true)
