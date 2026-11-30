class_name Fonts
extends RefCounted
## Every locale uses the bundled faces only, so layout gates see the same glyphs on
## every OS and a system font that fails to resolve cannot reach the player.

const L := preload("res://scripts/l10n.gd")

const TC := preload("res://assets/fonts/NotoSansTC-Regular.otf")
const JP := preload("res://assets/fonts/NotoSansJP-Regular.otf")
const KR := preload("res://assets/fonts/NotoSansKR-Regular.otf")
const SERIF_FACES := {
	"ja": preload("res://assets/fonts/NotoSerifJP-Game.otf"),
	"ko": preload("res://assets/fonts/NotoSerifKR-Game.otf"),
	"zh_TW": preload("res://assets/fonts/NotoSerifTC-Variable.ttf"),
}
## Primary face first, the rest as fallbacks.
const ORDERS := {
	"zh_TW": ["TC", "JP", "KR"],
	# The TC face uses full-em advances for curly quotes and apostrophes.
	"en": ["JP", "TC", "KR"],
	"ja": ["JP", "TC", "KR"],
	"ko": ["KR", "JP", "TC"],
}


static func cjk() -> Font:
	return for_locale(L.current())


static func paper_serif(fallback: Font) -> SystemFont:
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Baskerville", "Georgia", "serif"])
	face.fallbacks = [fallback]
	if SERIF_FACES.has(L.current()):
		face.fallbacks = [SERIF_FACES[L.current()], fallback]
	return face


static func for_locale(locale: String) -> Font:
	var order: Array = ORDERS.get(locale, ORDERS["en"])
	var bundled := FontVariation.new()
	bundled.base_font = _face(order[0])
	bundled.fallbacks = _faces(order.slice(1))
	return bundled


static func _face(key: String) -> Font:
	return {"TC": TC, "JP": JP, "KR": KR}[key]


static func _faces(keys: Array) -> Array[Font]:
	var out: Array[Font] = []
	for key in keys:
		out.append(_face(key))
	return out
