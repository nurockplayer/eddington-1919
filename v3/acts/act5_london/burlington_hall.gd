extends Node3D

const WORDS := {
	"en": {
		"meeting": "Burlington House · Joint meeting of the Royal Society and Royal Astronomical Society",
		"comparison": "The numbers after ± are the report’s probable errors.",
		"action": "Set the results on the board",
		"board": "Deflection at the Sun’s limb\nNewtonian  %s    Einstein  %s\nSobral (4-inch)  %s\nPríncipe  %s",
		"reading": "Your Act 4 measurement  %.2f″",
	},
	"ja": {
		"meeting": "バーリントン・ハウス · 王立協会と王立天文学会の合同会合",
		"comparison": "± に続く数値は、報告書に記載された確率誤差です。",
		"action": "結果を掲示する",
		"board": "太陽の縁での光の偏向\nニュートン  %s    アインシュタイン  %s\nソブラル（4インチ）  %s\nプリンシペ島  %s",
		"reading": "第4幕での測定値  %.2f″",
	},
	"zh_TW": {
		"meeting": "伯靈頓宮 · 皇家學會與皇家天文學會聯合會議",
		"comparison": "± 後的數字是報告所列的概然誤差。",
		"action": "將結果放上展示板",
		"board": "太陽邊緣的光線偏折\n牛頓理論  %s    愛因斯坦  %s\n索布拉爾（4 吋）  %s\n普林西比島  %s",
		"reading": "你在第四幕的測量值  %.2f″",
	},
	"ko": {
		"meeting": "벌링턴 하우스 · 왕립학회와 왕립천문학회 합동 회의",
		"comparison": "± 뒤의 숫자는 보고서에 적힌 확률오차입니다.",
		"action": "결과를 게시판에 놓기",
		"board": "태양 가장자리에서의 빛의 편향\n뉴턴 이론  %s    아인슈타인  %s\n소브랄(4인치)  %s\n프린시페섬  %s",
		"reading": "4막에서 측정한 값  %.2f″",
	},
}
# Dyson, Eddington & Davidson (1920), §§1 and 39, doi:10.1098/rsta.1920.0009.
const FIGURES := ["0.87″", "1.75″", "1.98″ ± 0.12″", "1.61″ ± 0.30″"]

var deflection_arcsec: Variant = null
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
		func() -> String: return _words[_caption_key])
	_action.text = _words.action
	_action.add_theme_font_override("font", V2Palette.serif_font())
	_action.pressed.connect(_set_results)
	_results.font = V2Palette.serif_font()
	_bus.caption_requested.connect(_show_caption)
	_bus.enter_act(EpicEventBus.Act.LONDON)
	_bus.caption_requested.emit("meeting", EpicEventBus.Act.LONDON)


func _show_caption(key: String, _act: EpicEventBus.Act) -> void:
	_caption_key = key
	V2Palette.refresh_caption(_caption)


func _set_results() -> void:
	_results.text = _words.board % FIGURES
	if deflection_arcsec != null:
		_results.text += "\n" + (_words.reading % deflection_arcsec)
	_action.hide()
	_bus.caption_requested.emit("comparison", EpicEventBus.Act.LONDON)
	_bus.complete_act(EpicEventBus.Act.LONDON, {})


func _build_hall() -> void:
	var plaster := Color("#77777c")
	var timber := Color("#564e4b")
	_box(Vector3(0, -0.12, 1), Vector3(11, 0.24, 15), timber)
	_box(Vector3(0, 6.6, 1), Vector3(11, 0.2, 15), plaster)
	_box(Vector3(0, 3.3, 8.5), Vector3(11, 6.6, 0.2), plaster)
	for side in [-1, 1]:
		_box(Vector3(side * 5.5, 3.3, 1), Vector3(0.2, 6.6, 15), plaster)
		_box(Vector3(side * 3.5, 3.3, -5), Vector3(4, 6.6, 0.2), plaster)
		for row in 4:
			var rise := 0.18 * (row + 1)
			var z := 1.7 + row * 1.35
			_box(Vector3(side * 3.1, rise / 2, z), Vector3(3.6, rise, 1.35), timber)
			_box(Vector3(side * 3.1, rise + 0.22, z), Vector3(3.5, 0.44, 0.46), timber)
			_box(Vector3(side * 3.1, rise + 0.48, z + 0.22), Vector3(3.5, 0.38, 0.13), timber)
	_box(Vector3(0, 1.95, -5), Vector3(3, 3.9, 0.2), plaster)
	_box(Vector3(0, 6.1, -5), Vector3(3, 1, 0.2), plaster)
	_box(Vector3(0, 4.75, -5), Vector3(3, 1.7, 0.1), Color("#819bc1"), true)
	_box(Vector3(0, 4.75, -4.91), Vector3(0.07, 1.7, 0.1), timber)
	_box(Vector3(0, 0.12, -3.4), Vector3(9, 0.24, 2.7), timber)
	_box(Vector3(-2.35, 0.81, -2.9), Vector3(0.6, 1.15, 0.54), timber)
	_box(Vector3(-2.35, 1.42, -2.9), Vector3(0.86, 0.13, 0.67), timber)
	_box(Vector3(-2.35, 1.65, -2.9), Vector3(0.05, 0.34, 0.05), timber)
	_box(Vector3(-2.35, 1.84, -2.9), Vector3(0.31, 0.09, 0.19), Color("#dfac69"), true)
	_box($Board.position, Vector3(4.3, 2.45, 0.1), Color("#31383d"))


func _box(at: Vector3, dimensions: Vector3, color: Color, unshaded := false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
