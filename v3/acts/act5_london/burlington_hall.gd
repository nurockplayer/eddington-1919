extends "meeting_room.gd"

const WORDS := {
	"en": {
		"meeting": "Burlington House · Joint meeting of the Royal Society and Royal Astronomical Society",
		"comparison": "± is the report’s probable error.\nDyson: “…there can be no doubt that they confirm Einstein’s prediction.”",
		"action": "Seat the lantern slide",
		"board": "Deflection at the Sun’s limb\nNewtonian  %s    Einstein  %s\nSobral (4-inch)  %s\nPríncipe  %s",
		"reading": "Your measurement (plate W)  %.2f″",
	},
	"ja": {
		"meeting": "バーリントン・ハウス · 王立協会と王立天文学会の合同会合",
		"comparison": "± は報告書の確率誤差。\nダイソン「……乾板がアインシュタインの予測を裏づけていることに、疑いの余地はない。」",
		"action": "幻灯機にスライドを差し込む",
		"board": "太陽の縁での光の偏向\nニュートン  %s    アインシュタイン  %s\nソブラル（4インチ）  %s\nプリンシペ島  %s",
		"reading": "あなたの測定（乾板W）  %.2f″",
	},
	"zh_TW": {
		"meeting": "伯靈頓府 · 皇家學會與皇家天文學會聯合會議",
		"comparison": "± 為報告所列的或然誤差。\n戴森：「……毫無疑問，這些底片證實了愛因斯坦的預測。」",
		"action": "插入幻燈片",
		"board": "太陽邊緣的光線偏折\n牛頓理論  %s    愛因斯坦  %s\n索布拉爾（4 吋）  %s\n普林西比島  %s",
		"reading": "你的測量（底片 W）  %.2f″",
	},
	"ko": {
		"meeting": "벌링턴 하우스 · 왕립학회와 왕립천문학회 합동 회의",
		"comparison": "±는 보고서의 확률오차입니다.\n다이슨: “…이 건판들이 아인슈타인의 예측을 확인해 준다는 데 의심의 여지가 없습니다.”",
		"action": "환등기에 슬라이드 끼우기",
		"board": "태양 가장자리에서의 빛의 편향\n뉴턴 이론  %s    아인슈타인  %s\n소브랄(4인치)  %s\n프린시페섬  %s",
		"reading": "당신의 측정 (건판 W)  %.2f″",
	},
}
# Dyson, Eddington & Davidson (1920), §§1 and 39, doi:10.1098/rsta.1920.0009.
const FIGURES := ["0.87″", "1.75″", "1.98″ ± 0.12″", "1.61″ ± 0.30″"]

var deflection_arcsec: Variant = null
var slide_change: Tween
@onready var _words: Dictionary = WORDS[L.current()]
@onready var _bus: EpicEventBus = $EpicEventBus
@onready var _caption: Label = $HUD/Caption
@onready var _action: Button = $HUD/BoardAction
@onready var _results: Label3D = $Board/Results


func _ready() -> void:
	_build_hall()
	_action.text = _words.action
	_action.pressed.connect(_seat_slide)
	_bus.caption_requested.connect(_show_caption)
	V3Soundscape.attach(self, _bus, null, true)
	_bus.enter_act(EpicEventBus.Act.LONDON)
	_bus.caption_requested.emit("meeting", EpicEventBus.Act.LONDON)


func _show_caption(key: String, _act: EpicEventBus.Act) -> void:
	_caption.text = _results.text + "\n" + _words.comparison if key == "comparison" else _words[key]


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
	var stack := _caption.get_parent() as Control
	stack.anchor_left = 0.41
	stack.anchor_right = 0.97
	stack.offset_top = -250.0
	stack.offset_bottom = -18.0
	stack.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bus.caption_requested.emit("comparison", EpicEventBus.Act.LONDON)
	_bus.audio_cue_requested.emit(&"announcement", {})
