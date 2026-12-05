extends Node2D

const Copy := preload("res://v3/journal/journal_copy.gd")
const PAPER := preload("res://v3/journal/assets/laid_paper.png")
const SIZE := Vector2i(768, 1088)
const INK := Color("#342920")
const FAINT_INK := Color("#746352")
const RULE := Color(0.36, 0.29, 0.22, 0.20)
const RED := Color("#894736")
const FONTS := {
	"en": preload("res://slice3d/assets/ledger/IMFeENrm28P.ttf"),
	"ja": preload("res://assets/fonts/NotoSansJP-Regular.otf"),
	"zh_TW": preload("res://assets/fonts/LXGWWenKaiTC-Regular.ttf"),
	"zh_CN": preload("res://assets/fonts/NotoSansTC-Regular.otf"),
	"ko": preload("res://assets/fonts/NotoSansKR-Regular.otf"),
}

var locale := "en"
var spread := 0
var _right := false
var _record: Dictionary


func set_page(index: int, right: bool, language: String, record: Dictionary) -> void:
	spread = index
	_right = right
	locale = language
	_record = record
	queue_redraw()


func heading() -> String:
	return Copy.SPREADS[locale][spread][int(_right)]


func note() -> String:
	return Copy.SPREADS[locale][spread][3 + int(_right)]


func plate_row(row: int) -> Array[String]:
	var plate := row + (9 if _right else 1)
	var plates: Dictionary = _record.get("plates", {})
	return ["%02d" % plate, "%d%%" % roundi(float(plates[plate]) * 100) if plates.has(plate) else "—"]


func is_highlighted(row: int) -> bool:
	return _right and row == 7


func methodology() -> String:
	return "%s   /   %s" % [Copy.LABELS[locale][3], _record.get("astro_weight", "—")]


func _draw() -> void:
	var margin := 106.0 if _right else 65.0
	var outer := 696.0 if _right else 662.0
	draw_texture(PAPER, Vector2.ZERO)
	for y in range(218, 973, 47):
		draw_line(Vector2(margin, y), Vector2(outer, y), RULE, 1.0)
	draw_line(Vector2(margin, 183), Vector2(outer, 183), RED, 1.4)
	_write(Copy.LABELS[locale][0] + "   ·   1919", Vector2(margin, 57), 26, FAINT_INK)
	_write(heading(), Vector2(margin, 108), 42, INK)
	_write("%02d" % (spread * 2 + 1 + int(_right)), Vector2(margin, 998), 28, FAINT_INK)
	if (spread > 0 and not _right) or (spread < 5 and _right):
		var tip := Vector2(outer - 10, 1018)
		var direction := 1.0 if _right else -1.0
		_arrow(tip - Vector2(44 * direction, 0), tip, FAINT_INK)

	if spread == 3:
		_plate_register(margin, outer)
		return
	if _right:
		_facing_page(margin)
	else:
		_illustrated_page(margin)


func _illustrated_page(margin: float) -> void:
	var center := Vector2(margin + 292, 408)
	match spread:
		0:
			_rosette(center)
		1:
			_box(center)
		2:
			_deflection(center)
		4:
			_star_images(center)
		5:
			_write("Príncipe  /  Sobral", Vector2(margin, 239), 52, RED)
			_write(note(), Vector2(margin, 347), 40, INK)
			return
	_write(Copy.SPREADS[locale][spread][2], Vector2(margin, 626), 28, RED)
	_write(note(), Vector2(margin, 708), 37, INK)


func _facing_page(margin: float) -> void:
	var mark_y := 252
	match spread:
		0:
			_write("43″", Vector2(margin, mark_y), 108, RED)
		1:
			_box(Vector2(margin + 290, 420), true)
			_write(Copy.LABELS[locale][6], Vector2(margin, 570), 28, RED)
		2:
			_write(Copy.LABELS[locale][4], Vector2(margin, mark_y), 28, FAINT_INK)
			_write("0.87″", Vector2(margin, mark_y + 46), 70, INK)
			_write(Copy.LABELS[locale][5], Vector2(margin + 282, mark_y), 28, RED)
			_write("1.75″", Vector2(margin + 282, mark_y + 46), 70, RED)
		4:
			_write("0.93″   /   1.52″", Vector2(margin, mark_y), 65, RED)
		5:
			_write(Copy.SPREADS[locale][spread][2], Vector2(margin, mark_y), 34, RED)
			_write("19   /   16", Vector2(margin, mark_y + 65), 68, INK)
	var note_y := 633 if spread == 1 else 445
	_write(note(), Vector2(margin, note_y), 39, INK)
	if spread == 4:
		_write(methodology(), Vector2(margin, 859), 31, RED)


func _plate_register(margin: float, outer: float) -> void:
	var labels: Array = Copy.LABELS[locale]
	_write(Copy.SPREADS[locale][spread][2], Vector2(margin, 212), 29, RED)
	_write(labels[1], Vector2(margin + 12, 294), 30, INK)
	_write(labels[2], Vector2(margin + 165, 294), 30, INK)
	draw_line(Vector2(margin + 135, 286), Vector2(margin + 135, 817), RULE, 1.8)
	for row in range(8):
		var y := 350.0 + row * 58
		var marked := is_highlighted(row)
		if marked:
			draw_rect(Rect2(margin, y - 2, outer - margin, 53), Color(0.56, 0.25, 0.16, 0.13))
			draw_rect(Rect2(margin, y - 2, 3, 53), RED)
		draw_line(Vector2(margin, y + 53), Vector2(outer, y + 53), RULE, 1.4)
		var plate := plate_row(row)
		var ink := RED if marked else INK
		_write(plate[0], Vector2(margin + 13, y + 6), 34, ink)
		_write(plate[1], Vector2(margin + 165, y + 6), 34, ink)
	_write(note(), Vector2(margin, 832), 30, INK)


func _rosette(center: Vector2) -> void:
	var a := 171.0
	var eccentricity := 0.40
	var b := a * sqrt(1.0 - eccentricity * eccentricity)
	for orbit in range(12):
		var rotation := orbit * TAU / 12
		var points := PackedVector2Array()
		for step in range(129):
			var angle := step * TAU / 128
			var point := Vector2(a * (cos(angle) - eccentricity), b * sin(angle))
			points.append(center + point.rotated(rotation))
		var stroke := RED if orbit == 0 else Color(0.23, 0.16, 0.10, 0.46)
		draw_polyline(points, stroke, 2.4 if orbit == 0 else 1.35, true)
	_arrow(center, center + Vector2(a * (1.0 - eccentricity), 0), RED)
	draw_circle(center, 9, RED, true, -1, true)


func _box(center: Vector2, side_view := false) -> void:
	var face := Rect2(center - Vector2(174, 110), Vector2(348, 222))
	var offset := Vector2(44, -36)
	draw_rect(face, INK, false, 2.4, true)
	for corner in [face.position, Vector2(face.end.x, face.position.y), face.end]:
		draw_line(corner, corner + offset, INK, 2.2, true)
	draw_line(face.position + offset, Vector2(face.end.x, face.position.y) + offset, INK, 2.2, true)
	draw_line(Vector2(face.end.x, face.position.y) + offset, face.end + offset, INK, 2.2, true)
	for x in range(-164, 152, 16):
		draw_line(center + Vector2(x, 111), center + Vector2(x + 12, 95), RULE, 1.6, true)
	var ray := PackedVector2Array()
	for step in range(57):
		var t := step / 56.0
		ray.append(center + Vector2(lerpf(-174, 174, t), -68 + (0 if side_view else 153 * t * t)))
	draw_polyline(ray, RED, 3.4, true)
	_arrow(ray[-4], ray[-1], RED)
	_arrow(center + Vector2(-227, 50), center + Vector2(-227, -135), INK)


func _deflection(center: Vector2) -> void:
	var sun := center + Vector2(-12, 16)
	draw_arc(sun, 69, 0, TAU, 112, INK, 2.8, true)
	for angle in range(0, 360, 8):
		var direction := Vector2.from_angle(deg_to_rad(angle))
		draw_line(sun + direction * 72, sun + direction * (83 + 7 * sin(angle * 3.0)), RULE, 1.7, true)
	for point in [Vector2(-191, -166), Vector2(-144, -90), Vector2(-218, 91), Vector2(89, 135), Vector2(195, -148)]:
		_star(center + point, 7, FAINT_INK)
	var ray := _limb_ray(sun)
	var departure := (ray[-1] - ray[-2]).normalized()
	draw_dashed_line(ray[-1], ray[-1] - departure * 505.0, FAINT_INK, 1.4, 9.0, true, true)
	draw_polyline(ray, RED, 3.2, true)
	_arrow(ray[-5], ray[-1], RED)


func _limb_ray(sun: Vector2) -> PackedVector2Array:
	var ray := PackedVector2Array()
	for step in range(65):
		var x := lerpf(-227.0, 247.0, step / 64.0)
		# The incoming tangent is nearly horizontal. Down is positive on the page.
		var drop := 0.29 * (sqrt(x * x + 44.0 * 44.0) - 44.0 + x)
		ray.append(sun + Vector2(x, -87.0 + drop))
	return ray


func _star_images(center: Vector2) -> void:
	for series in range(2):
		var frame := center + Vector2(-141 + 279 * series, 0)
		draw_rect(Rect2(frame - Vector2(122, 121), Vector2(244, 242)), FAINT_INK, false, 2, true)
		for point in [Vector2(-54, 27), Vector2(3, -62), Vector2(47, 32), Vector2(26, 75), Vector2(-74, -39)]:
			_star(frame + point, 6, INK)
			if series == 1:
				for filament in range(5):
					var y := (filament - 2) * 4
					draw_line(frame + point + Vector2(-12, y), frame + point + Vector2(15, y + 3), RULE, 3, true)


func _star(center: Vector2, radius: float, color: Color) -> void:
	draw_circle(center, 2.6, color, true, -1, true)
	draw_line(center - Vector2(radius, 0), center + Vector2(radius, 0), color, 1.8, true)
	draw_line(center - Vector2(0, radius), center + Vector2(0, radius), color, 1.6, true)


func _arrow(from: Vector2, to: Vector2, color: Color) -> void:
	var back := (from - to).normalized() * 13
	draw_line(from, to, color, 2.1, true)
	draw_polyline(PackedVector2Array([to + back.rotated(0.46), to, to + back.rotated(-0.46)]), color, 2.1, true)


func _write(value: String, position: Vector2, size: int, color: Color) -> void:
	var paragraph := TextParagraph.new()
	paragraph.width = 594
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(value, FONTS[locale], size, locale)
	paragraph.draw(get_canvas_item(), position, color)
