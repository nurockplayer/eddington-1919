extends CanvasLayer
## The scene director calls show_caption() at its beat and clear_caption()
## when the line has had its hold. Locale and scale follow the game at entry.

const WORDS := preload("data/acts_1_to_5.json")
const ENGLISH := preload("res://slice3d/assets/ledger/IMFeENrm28P.ttf")
const TRADITIONAL_CHINESE := preload("res://assets/fonts/NotoSerifTC-Variable.ttf")

var _localized: Dictionary
var _key := ""
var _scale := 1.0

@onready var _label: Label = $Caption


func _ready() -> void:
	set_locale(L.current())
	set_text_scale(GameSettings.text_scale)
	get_viewport().size_changed.connect(_resize)


func set_locale(locale: String) -> void:
	_localized = WORDS.data[locale]
	var font: Font = Fonts.SERIF_FACES.get(locale)
	if locale == "en":
		var english := SystemFont.new()
		english.font_names = PackedStringArray(["Baskerville", "Georgia"])
		english.fallbacks = [ENGLISH]
		font = english
	elif locale == "zh_TW":
		font = TRADITIONAL_CHINESE
	_label.add_theme_font_override("font", font)
	if not _key.is_empty():
		show_caption(_key)


func set_text_scale(value: float) -> void:
	_scale = clampf(value, 1.0, 1.2)
	_resize()


func show_caption(key: String) -> void:
	_label.text = _localized[key]
	_key = key


func clear_caption() -> void:
	_label.text = ""
	_key = ""


func _resize() -> void:
	var base := maxi(16, roundi(get_viewport().get_visible_rect().size.y * 0.029))
	_label.add_theme_font_size_override("font_size", roundi(base * _scale))
