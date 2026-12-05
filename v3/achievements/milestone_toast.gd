extends CanvasLayer
## Mount in the active scene and bind the journey's tracker.

const Tracker := preload("res://v3/achievements/milestone_tracker.gd")
const LINES := {
	"en": "Medal earned · %s",
	"ja": "記念メダル獲得 · %s",
	"zh": "獲得紀念章 · %s",
	"zh_CN": "获得纪念章 · %s",
	"ko": "기념 메달 획득 · %s",
}

var _label := Label.new()
var _timer := Timer.new()


func _ready() -> void:
	layer = 10
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", Color("#e6d6b3"))
	_label.add_theme_color_override("font_outline_color", Color("#211b18"))
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_font_size_override("font_size", 18)
	add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_label.offset_top = -53.0
	_label.offset_bottom = -23.0
	_label.hide()
	_timer.one_shot = true
	_timer.timeout.connect(_label.hide)
	add_child(_timer)


func bind(tracker: Tracker) -> void:
	tracker.unlocked.connect(_show_medal.bind(tracker))


func _show_medal(id: String, tracker: Tracker) -> void:
	var locale := TranslationServer.get_locale()
	var language := locale.replace("-", "_").get_slice("_", 0)
	_label.text = LINES.get(locale, LINES.get(language, LINES["en"])) % tracker.localized(id, locale)["title"]
	_label.show()
	_timer.start(3.5)
