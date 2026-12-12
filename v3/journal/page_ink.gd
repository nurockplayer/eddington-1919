extends Node2D

const Copy := preload("res://v3/journal/journal_copy.gd")
const PAPER := preload("res://v3/journal/assets/laid_paper.png")
const INK := Color("#342920")
const FAINT_INK := Color("#746352")
const RULE := Color(0.36, 0.29, 0.22, 0.20)
const RED := Color("#894736")
const INK_WIDTH := 594.0
const FIGURE_FONT := preload("res://v3/journal/assets/JournalFigures-Regular.ttf")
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
	if spread == 4:
		return Copy.verdict(locale, _record.get("deflection_arcsec")) if _right else Copy.VERDICT_NOTES[locale]
	if spread == 3:
		var reading: Variant = _record.get("deflection_arcsec")
		if reading == null:
			return ""
		return "%.2f″" % reading if _right else Copy.OBSERVATIONS[locale][spread]
	if spread >= _record.get("unlocked_act", 0):
		return ""
	if not _right:
		return Copy.OBSERVATIONS[locale][spread]
	if spread == 1:
		return Copy.OBSERVATIONS[locale][4]
	return ""


func plate_row(row: int) -> Array[String]:
	var plate := row + 1
	var plates: Dictionary = _record.get("plates", {})
	if not plates.has(plate):
		return ["", ""]
	return ["%02d" % plate, "%d%%" % roundi(float(plates[plate]) * 100)]


func _draw() -> void:
	var margin := 106.0 if _right else 65.0
	var outer := 696.0 if _right else 662.0
	draw_texture(PAPER, Vector2.ZERO)
	for y in range(218, 973, 47):
		draw_line(Vector2(margin, y), Vector2(outer, y), RULE, 1.0)
	draw_line(Vector2(margin, 183), Vector2(outer, 183), RED, 1.4)
	_write(Copy.LABELS[locale][0], Vector2(margin, 57), 26, FAINT_INK)
	_write(heading(), Vector2(margin, 108), 42, INK)
	_write("%02d" % (spread * 2 + 1 + int(_right)), Vector2(margin, 998), 28, FAINT_INK, true)
	if (spread > 0 and not _right) or (spread < Copy.last_spread(_record) and _right):
		var tip := Vector2(outer - 10, 1018)
		var direction := 1.0 if _right else -1.0
		_arrow(tip - Vector2(44 * direction, 0), tip)

	if spread == 2 and _right:
		_plate_register(margin)
	elif spread == 4 and _right:
		var face := FontVariation.new()
		face.base_font = FONTS[locale]
		face.fallbacks = [FIGURE_FONT, V2Palette.NOTO_SERIF]
		var lines := note().split("\n")
		for index in lines.size():
			draw_text(lines[index], Vector2(margin, 239 + index * 70), 37, INK, face, locale)
	else:
		var value := note()
		var figures := spread == 3 and _right
		var size := 72 if figures else 39
		if spread == 3 and not _right and not value.is_empty():
			var font: Font = FONTS[locale]
			var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			if width > INK_WIDTH:
				size = floori(size * (INK_WIDTH - 8.0) / width)
		_write(value, Vector2(margin, 239), size, INK, figures)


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


func _write(value: String, position: Vector2, size: int, color: Color, figures := false) -> void:
	var language := "en" if figures else locale
	var font: Font = FIGURE_FONT if figures else FONTS[language]
	draw_text(value, position, size, color, font, language)


func draw_text(value: String, position: Vector2, size: int, color: Color, font: Font, language: String) -> TextParagraph:
	var paragraph := TextParagraph.new()
	paragraph.width = INK_WIDTH
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(value, font, size, language)
	paragraph.draw(get_canvas_item(), position, color)
	return paragraph
