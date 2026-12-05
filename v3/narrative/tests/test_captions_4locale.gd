extends SceneTree

const CAPTIONS := "res://v3/narrative/cinema_captions.tscn"
const LOCALES := ["en", "ja", "zh_TW", "ko"]
const MIDPOINT := {
	"en": ["Star A", "midpoint"],
	"ja": ["星A", "真ん中"],
	"zh_TW": ["星A", "正中間"],
	"ko": ["별 A", "정중앙"],
}
const KEYS := [
	"act1.dome", "act1.hyades", "act1.mercury", "act1.forecast",
	"act2.departure", "act2.passage", "act2.split", "act2.promise",
	"act3.storm", "act3.c2", "act3.plates", "act3.c3",
	"act4.comparison", "act4.measurement", "act4.limits", "act4.dispatch",
	"act5.meeting", "act5.results", "act5.reservation", "act5.chair",
]

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ResourceLoader.exists(CAPTIONS):
		_expect(false, "The cinema caption scene must load")
		quit(1)
		return
	var overlay: CanvasLayer = load(CAPTIONS).instantiate()
	root.add_child(overlay)
	var label: Label = overlay.get_node("Caption")
	var script_data: JSON = load("res://v3/narrative/data/acts_1_to_5.json")
	var captions: Dictionary = script_data.data
	_expect(captions.size() == LOCALES.size(), "Exactly four locales")
	_expect(label.autowrap_mode == TextServer.AUTOWRAP_OFF, "Captions occupy a single line")
	_expect(label.get_theme_color("font_shadow_color").a > 0.0, "Caption text has a shadow")

	for locale in LOCALES:
		var localized: Dictionary = captions.get(locale, {})
		_expect(localized.size() == KEYS.size(), "%s has exact key parity" % locale)
		overlay.set_locale(locale)
		overlay.set_text_scale(1.0)
		var normal := label.get_theme_font_size("font_size")
		overlay.set_text_scale(1.2)
		_expect(label.get_theme_font_size("font_size") in [floori(normal * 1.2), ceili(normal * 1.2)],
			"%s supports 1.2x text" % locale)
		var font := label.get_theme_font("font")
		for key in KEYS:
			var line: String = localized.get(key, "")
			_expect(not line.strip_edges().is_empty(), "%s/%s exists" % [locale, key])
			_expect(line.length() <= (76 if locale == "en" else 44)
				and "\n" not in line and "\r" not in line, "%s/%s fits one line" % [locale, key])
			overlay.show_caption(key)
			_expect(label.text == line, "%s/%s renders its own translation" % [locale, key])
			for character in line:
				_expect(font.has_char(character.unicode_at(0)),
					"%s/%s has a serif glyph for %s" % [locale, key, character])
			_expect(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x <= 1152.0,
				"%s/%s fits at 1280×720 and 1.2x" % [locale, key])
		for phrase: String in MIDPOINT[locale]:
			_expect(phrase in localized.get("act4.measurement", ""),
				"%s names Star A and the exact midpoint" % locale)

	overlay.set_locale("ja")
	overlay.set_text_scale(1.2)
	overlay.show_caption("act5.results")
	root.size = Vector2i(720, 900)
	await process_frame
	_expect_fits_viewport(label, "The Japanese results caption fits after narrowing the viewport")
	overlay.show_caption("act4.measurement")
	_expect_fits_viewport(label, "A replacement caption fits the narrow viewport")

	overlay.clear_caption()
	_expect(label.text.is_empty(), "Clearing a caption hides its text")
	print("Cinema captions: %d locales, %d keys per locale, narrow fit and midpoint, %d failures" % [
		LOCALES.size(), KEYS.size(), failures])
	quit(1 if failures else 0)


func _expect_fits_viewport(label: Label, message: String) -> void:
	var font := label.get_theme_font("font")
	var points := label.get_theme_font_size("font_size")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	_expect(width <= root.get_visible_rect().size.x * 0.90, message)


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
