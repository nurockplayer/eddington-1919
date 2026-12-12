extends Node2D

const HINTS := {
	"en": ["Lift the glass plate.", "Seat the plate on the comparator stage.", "Return to the instrument.",
		"Look through the eyepiece.", "Turn the drum to move Star A halfway between the two fine lines.", "Throw the lever to switch plates.",
		"Turn the drum to move Star A on the Oxford plate halfway between the two fine lines."],
	"ja": ["ガラス乾板を持ち上げる。", "測定器のステージに乾板を置く。", "測定器に戻る。",
		"接眼部をのぞく。", "ドラムを回して星Aを2本の細い線の真ん中に合わせる。", "レバーで乾板を切り替える。",
		"ドラムを回してオックスフォードの乾板の星Aを2本の細い線の真ん中に合わせる。"],
	"zh": ["拿起玻璃底片。", "將底片放到測量儀的載台上。", "回到測量儀。",
		"從目鏡觀察。", "轉動測微器，把星A移到兩條細線的正中間。", "拉動拉桿切換底片。",
		"轉動測微器，把牛津底片上的星A移到兩條細線的正中間。"],
	"ko": ["유리 건판을 들어 올리세요.", "건판을 측정기의 스테이지에 놓으세요.", "측정기로 돌아가세요.",
		"접안부를 들여다보세요.", "드럼을 돌려 별 A를 두 가는 선의 정중앙으로 옮기세요.", "레버로 건판을 바꾸세요.",
		"드럼을 돌려 옥스퍼드 건판의 별 A를 두 가는 선의 정중앙으로 옮기세요."],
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
	var baseline := 0.98 if _hint >= 4 else 0.94
	draw_string(_font, Vector2((size.x - width) * 0.5, size.y * baseline), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(0.94, 0.84, 0.67))
