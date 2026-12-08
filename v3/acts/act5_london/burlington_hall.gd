extends "meeting_room.gd"

const WORDS := {
	"en": {
		"meeting": "Burlington House · Joint meeting of the Royal Society and Royal Astronomical Society",
		"comparison": "The numbers after ± are the report’s probable errors.",
		"action": "Seat the lantern slide",
		"board": "Deflection at the Sun’s limb\nNewtonian  %s    Einstein  %s\nSobral (4-inch)  %s\nPríncipe  %s",
		"reading": "Your measurement (plate W)  %.2f″",
	},
	"ja": {
		"meeting": "バーリントン・ハウス · 王立協会と王立天文学会の合同会合",
		"comparison": "± に続く数値は、報告書に記載された確率誤差です。",
		"action": "幻灯機にスライドを差し込む",
		"board": "太陽の縁での光の偏向\nニュートン  %s    アインシュタイン  %s\nソブラル（4インチ）  %s\nプリンシペ島  %s",
		"reading": "あなたの測定（乾板W）  %.2f″",
	},
	"zh_TW": {
		"meeting": "伯靈頓宮 · 皇家學會與皇家天文學會聯合會議",
		"comparison": "± 後的數字是報告所列的概然誤差。",
		"action": "插入幻燈片",
		"board": "太陽邊緣的光線偏折\n牛頓理論  %s    愛因斯坦  %s\n索布拉爾（4 吋）  %s\n普林西比島  %s",
		"reading": "你的測量（底片 W）  %.2f″",
	},
	"ko": {
		"meeting": "벌링턴 하우스 · 왕립학회와 왕립천문학회 합동 회의",
		"comparison": "± 뒤의 숫자는 보고서에 적힌 확률오차입니다.",
		"action": "환등기에 슬라이드 끼우기",
		"board": "태양 가장자리에서의 빛의 편향\n뉴턴 이론  %s    아인슈타인  %s\n소브랄(4인치)  %s\n프린시페섬  %s",
		"reading": "당신의 측정 (건판 W)  %.2f″",
	},
}
# Dyson, Eddington & Davidson (1920), §§1 and 39, doi:10.1098/rsta.1920.0009.
const FIGURES := ["0.87″", "1.75″", "1.98″ ± 0.12″", "1.61″ ± 0.30″"]

var deflection_arcsec: Variant = null
var slide_change: Tween
var _caption_key := "meeting"
@onready var _words: Dictionary = WORDS[L.current()]
@onready var _bus: EpicEventBus = $EpicEventBus
@onready var _caption: Label = $HUD/Caption
@onready var _action: Button = $HUD/BoardAction
@onready var _results: Label3D = $Board/Results


func _ready() -> void:
	_build_hall()
	GameSettings.track_font(_caption, 25)
	GameSettings.track_font(_action, 23)
	V2Palette.bind_caption(_caption, V2Palette.serif_font,
		func() -> String:
			if _caption_key == "comparison":
				return _results.text + "\n" + _words.comparison
			return _words[_caption_key])
	_action.text = _words.action
	_action.add_theme_font_override("font", V2Palette.serif_font())
	_action.pressed.connect(_seat_slide)
	_bus.caption_requested.connect(_show_caption)
	_bus.enter_act(EpicEventBus.Act.LONDON)
	_bus.caption_requested.emit("meeting", EpicEventBus.Act.LONDON)


func _show_caption(key: String, _act: EpicEventBus.Act) -> void:
	_caption_key = key
	V2Palette.refresh_caption(_caption)


func _seat_slide() -> void:
	_action.hide()
	if GameSettings.reduced_motion:
		_show_slide_change(CHANGE_SECONDS)
		_finish_seating()
	else:
		slide_change = create_tween()
		slide_change.tween_method(_show_slide_change, 0.0, SEATING_SECONDS, SEATING_SECONDS)
		slide_change.tween_callback(_finish_seating)
		slide_change.tween_method(_show_slide_change, SEATING_SECONDS, CHANGE_SECONDS,
			CHANGE_SECONDS - SEATING_SECONDS)
		await slide_change.finished
	_bus.complete_act(EpicEventBus.Act.LONDON, {})


func _finish_seating() -> void:
	_results.text = _words.board % FIGURES
	if deflection_arcsec != null:
		_results.text += "\n" + (_words.reading % deflection_arcsec)
	_caption.offset_top = -250.0
	_bus.caption_requested.emit("comparison", EpicEventBus.Act.LONDON)
