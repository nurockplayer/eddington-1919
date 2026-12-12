extends Node2D
## The offscreen drawing supplies three coverage masks to the paper surface.

const HAND := preload("res://slice3d/assets/ledger/PinyonScript-Regular.ttf")
const TYPE := preload("res://slice3d/assets/ledger/IMFeENrm28P.ttf")
const PRIME_FACE := preload("res://assets/fonts/NotoSerifJP-Game.otf")
const CHECK_SIZE := 52
const ENTRY_SIZE := 63
const PLATE_STAR_GAP := 30.0
const REFERENCES := [
	"1919 Príncipe reduction 1.61″ ± 0.30″ (probable error)",
	"Historical plates measured film to film",
]
const CHECKS := [
	["Plate II", "Star b", "+0.04"],
	["Plate II", "Star d", "−0.02"],
	["Plate III", "Star b", "+0.03"],
	["Plate III", "Star e", "−0.05"],
	["Plate IV", "Star d", "+0.02"],
	["Plate IV", "Star e", "+0.01"],
]
const PRINT := Color.RED
const INK := Color.GREEN
const RULING := Color.BLUE

var entry := PackedStringArray()
var entry_font: Font = HAND
var entry_size := ENTRY_SIZE
var _reference_type := FontVariation.new()


func _ready() -> void:
	_reference_type.base_font = TYPE
	_reference_type.fallbacks = [PRIME_FACE, HAND]


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1536, 1080), Color.BLACK)
	_heading(385, "Plate Comparison")
	_heading(1151, "Register of Measures")
	for margin in [80, 838]:
		draw_line(Vector2(margin, 276), Vector2(margin, 959), RULING, 2.2, true)
		draw_line(Vector2(margin + 8, 276), Vector2(margin + 8, 959), RULING, 1.4, true)
		for y in range(374, 960, 90):
			draw_line(Vector2(margin - 16, y), Vector2(margin + 618, y), RULING, 1.7, true)

	for line in REFERENCES.size():
		_centred(_reference_type, REFERENCES[line], 385, 844 + line * 40, 26, PRINT)
	_centred(HAND, "Check-star practice · divisions", 385, 285, 47, PRINT)
	for row in CHECKS.size():
		for column in range(3):
			var at := Vector2(check_column_x(row, column), 359 + row * 90)
			draw_string_outline(HAND, at, CHECKS[row][column], HORIZONTAL_ALIGNMENT_LEFT, -1, CHECK_SIZE, 3, INK)
			draw_string(HAND, at, CHECKS[row][column], HORIZONTAL_ALIGNMENT_LEFT, -1, CHECK_SIZE, INK)
	for line in entry.size():
		draw_string(entry_font, Vector2(869, 365 + line * 90), entry[line],
			HORIZONTAL_ALIGNMENT_LEFT, -1, entry_size, INK)


func check_column_x(row: int, column: int) -> float:
	if column == 1:
		var plate_width := HAND.get_string_size(
			CHECKS[row][0], HORIZONTAL_ALIGNMENT_LEFT, -1, CHECK_SIZE).x
		return 110.0 + plate_width + PLATE_STAR_GAP
	return 110 + column * 193


func _heading(x: float, title: String) -> void:
	_centred(HAND, title, x, 185, 74, PRINT)
	draw_line(Vector2(x - 260, 218), Vector2(x + 260, 218), PRINT, 3.0, true)
	for side in [-1, 1]:
		for i in range(1, 24):
			var dx: float = side * (24 + i * 10)
			var depth := 12.0 * sin(PI * i / 24.0)
			draw_line(Vector2(x + dx, 219), Vector2(x + dx + side * 9, 219 + depth),
				PRINT, 1.3, true)
	draw_polyline(PackedVector2Array([
		Vector2(x - 16, 218), Vector2(x, 209), Vector2(x + 16, 218),
		Vector2(x, 227), Vector2(x - 16, 218),
	]), PRINT, 2.0, true)


func _centred(font: Font, line: String, x: float, y: float, size: int, colour: Color) -> void:
	var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(x - width * 0.5, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
