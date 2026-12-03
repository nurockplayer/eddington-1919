extends Node2D

const HINTS := {
	"en": ["Lift the glass plate.", "Seat it in the opal tray.", "Return to the instrument.",
		"Look through the eyepiece.", "Turn the drum to centre Star A.", "Throw the lever to switch plates.",
		"Centre Star A on the Oxford plate."],
	"ja": ["ガラス乾板を持ち上げる。", "受け皿に乾板を置く。", "測定器に戻る。",
		"接眼部をのぞく。", "ドラムを回して星Aを中央に合わせる。", "レバーで乾板を切り替える。",
		"オックスフォードの乾板で星Aを中央に合わせる。"],
	"zh": ["拿起玻璃底片。", "將底片放入盤中。", "回到測量儀。",
		"從目鏡觀察。", "轉動滾輪，將星A對準細線。", "拉動拉桿切換底片。",
		"將牛津底片上的星A對準細線。"],
	"ko": ["유리 건판을 들어 올리세요.", "건판을 받침대에 놓으세요.", "측정기로 돌아가세요.",
		"접안부를 들여다보세요.", "드럼을 돌려 별 A를 중앙에 맞추세요.", "레버로 건판을 바꾸세요.",
		"옥스퍼드 건판의 별 A를 중앙에 맞추세요."],
}
const SERIFS := {
	"ja": preload("res://assets/fonts/NotoSerifJP-Game.otf"),
	"zh": preload("res://assets/fonts/NotoSerifTC-Game.otf"),
	"ko": preload("res://assets/fonts/NotoSerifKR-Game.otf"),
}

var _font: Font
var _hints: Array
var _hint := -1


func _ready() -> void:
	var language := TranslationServer.get_locale().get_slice("_", 0)
	_hints = HINTS.get(language, HINTS.en)
	var english := SystemFont.new()
	english.font_names = PackedStringArray(["Baskerville", "Georgia"])
	english.fallbacks = [preload("res://slice3d/assets/ledger/IMFeENrm28P.ttf")]
	_font = SERIFS.get(language, english)
	get_viewport().size_changed.connect(queue_redraw)


func show_hint(index: int) -> void:
	_hint = index
	queue_redraw()


func _draw() -> void:
	if _hint < 0:
		return
	var size := get_viewport_rect().size
	var text: String = _hints[_hint]
	var points := maxi(16, roundi(size.y * 0.029))
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var opacity := 0.36 if _hint >= 4 else 1.0
	draw_string(_font, Vector2((size.x - width) * 0.5, size.y * 0.94), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(0.94, 0.84, 0.67, opacity))
