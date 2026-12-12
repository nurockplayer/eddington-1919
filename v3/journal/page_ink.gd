extends Node2D

const Copy := preload("res://v3/journal/journal_copy.gd")
const PAPER := preload("res://v3/journal/assets/laid_paper.png")
const INK := Color("#342920")
const FAINT_INK := Color("#746352")
const RULE := Color(0.36, 0.29, 0.22, 0.20)
const RED := Color("#894736")
const FONTS := {
	"en": preload("res://slice3d/assets/ledger/IMFeENrm28P.ttf"),
	"ja": preload("res://assets/fonts/NotoSansJP-Regular.otf"),
	"zh_TW": preload("res://assets/fonts/LXGWWenKaiTC-Regular.ttf"),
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
	if _right and spread == 3:
		var reading: Variant = _record.get("deflection_arcsec")
		return var_to_str(reading) + "″" if reading != null else ""
	if spread >= _record.get("unlocked_act", 0):
		return ""
	if not _right and spread < 3:
		return Copy.OBSERVATIONS[locale][spread]
	if _right and spread == 1:
		return Copy.OBSERVATIONS[locale][3]
	return ""


func plate_row(row: int) -> Array[String]:
	var plate := row + 1
	var plates: Dictionary = _record.get("plates", {})
	return ["%02d" % plate, "%d%%" % roundi(float(plates[plate]) * 100) if plates.has(plate) else ""]


func _draw() -> void:
	var margin := 106.0 if _right else 65.0
	var outer := 696.0 if _right else 662.0
	draw_texture(PAPER, Vector2.ZERO)
	for y in range(218, 973, 47):
		draw_line(Vector2(margin, y), Vector2(outer, y), RULE, 1.0)
	draw_line(Vector2(margin, 183), Vector2(outer, 183), RED, 1.4)
	_write(Copy.LABELS[locale][0], Vector2(margin, 57), 26, FAINT_INK)
	_write(heading(), Vector2(margin, 108), 42, INK)
	_write("%02d" % (spread * 2 + 1 + int(_right)), Vector2(margin, 998), 28, FAINT_INK)
	if (spread > 0 and not _right) or (spread < Copy.SPREADS[locale].size() - 1 and _right):
		var tip := Vector2(outer - 10, 1018)
		var direction := 1.0 if _right else -1.0
		_arrow(tip - Vector2(44 * direction, 0), tip)

	if spread == 2 and _right:
		_plate_register(margin)
	else:
		var size := 72 if spread == 3 and _right else 39
		_write(note(), Vector2(margin, 239), size, INK)


func _plate_register(margin: float) -> void:
	var labels: Array = Copy.LABELS[locale]
	_write(labels[1], Vector2(margin + 12, 224), 30, INK)
	_write(labels[2], Vector2(margin + 165, 224), 30, INK)
	draw_line(Vector2(margin + 135, 218), Vector2(margin + 135, 970), RULE, 1.8)
	for row in range(16):
		var y := 271.0 + row * 47
		var plate := plate_row(row)
		_write(plate[0], Vector2(margin + 13, y), 30, FAINT_INK)
		_write(plate[1], Vector2(margin + 165, y), 30, INK)


func _arrow(from: Vector2, to: Vector2) -> void:
	var back := (from - to).normalized() * 13
	draw_line(from, to, FAINT_INK, 2.1, true)
	draw_polyline(PackedVector2Array([to + back.rotated(0.46), to, to + back.rotated(-0.46)]), FAINT_INK, 2.1, true)


func _write(value: String, position: Vector2, size: int, color: Color) -> void:
	var paragraph := TextParagraph.new()
	paragraph.width = 594
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(value, FONTS[locale], size, locale)
	paragraph.draw(get_canvas_item(), position, color)
