class_name ExpeditionContext
extends Resource
## Live data shared by the acts. Empty choices and readings have yet to be recorded.

const LOCALES := ["en", "ja", "zh_TW", "ko", "zh_CN"]
const TEXT_SCALES := [1.0, 1.1, 1.2]
const PLATE_COUNT := 16
const TOTALITY_SECONDS := 302.0
const MAX_JSON_INTEGER := 9007199254740991

var locale: String = "en"
var text_scale: float = 1.0
var reduced_motion: bool = false
var volumes: Dictionary[String, float] = {"master": 1.0, "ambience": 1.0, "foley": 1.0}
var cambridge_bet: String = ""
var tribunal_stance: String = ""
var madeira_allocation: Dictionary[String, int] = {"sobral_canisters": 0, "principe_canisters": 0}
var kit_letter_opened: bool = false
var exposed_plates: Array[Dictionary] = []
var principe_reading: Dictionary = {}
var sobral_astro_weight: float = 0.0
var combined_deflection: Dictionary = {}
var zero_reading_route: bool = false


func preferences() -> Dictionary:
	return {
		"locale": locale, "text_scale": text_scale, "reduced_motion": reduced_motion,
		"volumes": volumes.duplicate(),
	}


func to_dict() -> Dictionary:
	var data := preferences()
	data.merge({
		"cambridge_bet": cambridge_bet, "tribunal_stance": tribunal_stance,
		"madeira_allocation": madeira_allocation.duplicate(), "kit_letter_opened": kit_letter_opened,
		"exposed_plates": exposed_plates.duplicate(true), "principe_reading": principe_reading.duplicate(),
		"sobral_astro_weight": sobral_astro_weight, "combined_deflection": combined_deflection.duplicate(),
		"zero_reading_route": zero_reading_route,
	})
	return data


static func from_dict(data: Variant) -> ExpeditionContext:
	var context := new()
	if data is Dictionary:
		context.zero_reading_route = _boolean(data.get("zero_reading_route"), false)
		context.apply_preferences(data)
		context.apply_expedition_data(data)
	return context


func apply_preferences(prefs: Dictionary) -> void:
	locale = _choice(prefs.get("locale"), LOCALES, locale)
	var scale := _number(prefs.get("text_scale"), text_scale)
	if scale in TEXT_SCALES:
		text_scale = scale
	reduced_motion = _boolean(prefs.get("reduced_motion"), reduced_motion)
	var levels: Variant = prefs.get("volumes")
	if levels is Dictionary:
		for bus in volumes:
			# The settings case uses the AudioServer bus names.
			var level: Variant = levels.get(bus, levels.get(bus.capitalize()))
			volumes[bus] = clampf(_number(level, volumes[bus]), 0.0, 1.0)


func apply_expedition_data(data: Dictionary) -> void:
	cambridge_bet = _choice(data.get("cambridge_bet"), ["newton", "einstein"], cambridge_bet)
	tribunal_stance = _choice(data.get("tribunal_stance"),
		["science_above_borders", "quaker_conscience_first"], tribunal_stance)
	var allocation: Variant = data.get("madeira_allocation")
	if allocation is Dictionary:
		for destination in madeira_allocation:
			var count := _count(allocation.get(destination))
			if count >= 0:
				madeira_allocation[destination] = count
	kit_letter_opened = _boolean(data.get("kit_letter_opened"), kit_letter_opened)
	var plates: Variant = data.get("exposed_plates")
	if plates is Array:
		var records: Array[Dictionary] = []
		for record in plates:
			var plate := _plate_record(record)
			if not plate.is_empty():
				records.append(plate)
		exposed_plates = records
	if data.has("principe_reading"):
		principe_reading = _principe_record(data.principe_reading)
		if not principe_reading.is_empty():
			zero_reading_route = principe_reading.measurable_count == 0
	sobral_astro_weight = clampf(_number(data.get("sobral_astro_weight"), sobral_astro_weight), 0.0, 1.0)
	if data.has("combined_deflection"):
		combined_deflection = _combined_record(data.combined_deflection)


static func _plate_record(record: Variant) -> Dictionary:
	if not record is Dictionary:
		return {}
	var number := _count(record.get("number"))
	var rating := _choice(record.get("rating"), ["measurable", "faint", "fogged"], "")
	if number < 1 or number > PLATE_COUNT or rating.is_empty() or not record.get("measurable") is bool:
		return {}
	for key in ["opened_at", "duration", "mean_transmission", "snr"]:
		if not _finite(record.get(key)):
			return {}
	var opened_at := clampf(float(record.opened_at), 0.0, TOTALITY_SECONDS)
	return {
		"number": number, "opened_at": opened_at,
		"duration": clampf(float(record.duration), 0.0, TOTALITY_SECONDS - opened_at),
		"mean_transmission": clampf(float(record.mean_transmission), 0.0, 1.0),
		"snr": maxf(0.0, float(record.snr)), "measurable": record.measurable, "rating": rating,
	}


static func _principe_record(record: Variant) -> Dictionary:
	if not record is Dictionary:
		return {}
	var count := _count(record.get("measurable_count"))
	if count < 0 or count > PLATE_COUNT:
		return {}
	if count == 0:
		return {"value": null, "error": null, "measurable_count": 0}
	if not _finite(record.get("value")) or not _finite(record.get("error")):
		return {}
	return {"value": float(record.value), "error": maxf(0.0, float(record.error)), "measurable_count": count}


static func _combined_record(record: Variant) -> Dictionary:
	if not record is Dictionary or not _finite(record.get("value")) or not _finite(record.get("error")):
		return {}
	var stance: Variant = record.get("methodology_stance")
	if not (stance is String or stance is StringName) or String(stance).is_empty():
		return {}
	return {"value": float(record.value), "error": maxf(0.0, float(record.error)), "methodology_stance": String(stance)}


static func _choice(value: Variant, allowed: Array, fallback: String) -> String:
	if (value is String or value is StringName) and String(value) in allowed:
		return String(value)
	return fallback


static func _boolean(value: Variant, fallback: bool) -> bool:
	return value if value is bool else fallback


static func _finite(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _number(value: Variant, fallback: float) -> float:
	return float(value) if _finite(value) else fallback


static func _count(value: Variant) -> int:
	var number := _number(value, -1.0)
	if number < 0.0 or number > MAX_JSON_INTEGER or number != floorf(number):
		return -1
	return int(number)
