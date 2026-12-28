extends CanvasLayer

const WORDS := preload("beats.json")
const ENGLISH := preload("res://slice3d/assets/ledger/IMFeENrm28P.ttf")

var _key := ""
var _locale := ""
var _scale := 0.0

@onready var _label: Label = $Caption


func _ready() -> void:
	set_process(false)


func show_caption(key: String) -> void:
	_key = key
	_sync()
	set_process(true)


func clear_caption() -> void:
	_label.text = ""
	set_process(false)


func _process(_delta: float) -> void:
	if _locale != L.current() or _scale != GameSettings.text_scale:
		_sync()


func _sync() -> void:
	var locale := L.current()
	if locale != _locale:
		var face := FontVariation.new()
		face.base_font = Fonts.SERIF_FACES.get(locale, ENGLISH)
		face.fallbacks = [Fonts.for_locale(locale)]
		_label.add_theme_font_override("font", face)
		_locale = locale
	_scale = GameSettings.text_scale
	_label.add_theme_font_size_override("font_size", GameSettings.fs(26))
	_label.text = WORDS.data[locale][_key]
