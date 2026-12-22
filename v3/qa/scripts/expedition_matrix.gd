extends RefCounted
## Headless model of the v3 choices and evidence across the five acts.

const SEED_COUNT := 64
const TOTALITY_S := 302
const EXPOSURE_S := 12
const HEADLINE := "Sobral 1.98″ / Príncipe 1.61″" # Historical record
const ASTROGRAPH_SIGMA := 0.45 # Illustrative σ for the QA sensitivity calculation.
const STAGES := {
	"cambridge_bet": ["bet_newton", "bet_einstein"],
	"cambridge_box": ["observe_box", "leave_box"],
	"tribunal": ["science_above_borders", "quaker_conscience_first"],
	"madeira": ["sobral_share", "principe_share"],
	"principe": ["observe_totality"],
	"sobral": ["exclude_astrograph", "quarter_astrograph", "half_astrograph", "full_astrograph"],
	"burlington_beat_1": ["enter_meeting"],
	"morning_paper": ["read_morning_paper"],
	"ending": [],
}
const HINTS := {"cambridge_bet": "forecast", "tribunal": "conscience", "madeira": "replication",
	"principe": "cloud", "sobral": "scale"}
const ASTROGRAPH_CHOICES := {
	"exclude_astrograph": [0.0, "set_aside_with_scale_caveat"],
	"quarter_astrograph": [0.25, "quarter_weight"],
	"half_astrograph": [0.5, "half_weight"],
	"full_astrograph": [1.0, "full_weight"],
}
# The model projects the ledger and advance control for each supported locale.
const BURLINGTON_COPY := {
	"en": ["Your plates · Simulation", "No deflection could be measured from your plates.", "Enter the meeting"],
	"ja": ["あなたの乾板・シミュレーション", "あなたの乾板からは偏向を測定できませんでした。", "会場に入る"],
	"zh_TW": ["你的底片・模擬", "你的底片未能測出偏折。", "進入會場"],
	"ko": ["당신의 건판 · 시뮬레이션", "당신의 건판에서는 빛의 휘어짐을 측정할 수 없었습니다.", "회의장에 들어가기"],
}

var state := {
	"stage": "cambridge_bet", "trace": ["cambridge_bet"], "transition_cues": [], "hints_read": [],
	"pointer_actions": 0, "key_actions": 0, "ending_reached": false,
}
var _focus := 0
var _setting_sigma: float


func _init(seed: int, locale: String, motion: bool, text_scale: float, storm: bool, setting_sigma: float) -> void:
	state.merge({"seed": seed, "locale": locale, "reduced_motion": motion, "text_scale": text_scale,
		"all_cloud": seed == 0 or storm})
	_setting_sigma = setting_sigma


func actions() -> Array:
	var candidates: Array = STAGES[state.stage].duplicate()
	if state.stage in HINTS and HINTS[state.stage] not in state.hints_read:
		candidates.append("read_hint")
	return candidates


func focused_action() -> String:
	return actions()[_focus]


func press_key(key: Key) -> bool:
	state.key_actions += 1
	if key == KEY_TAB:
		_focus = (_focus + 1) % actions().size()
		return true
	return key == KEY_ENTER and _activate(focused_action())


func click(action: String) -> bool:
	if action not in actions():
		return false
	state.pointer_actions += 1
	return _activate(action)


func _activate(action: String) -> bool:
	if action == "read_hint":
		state.hints_read.append(HINTS[state.stage])
		_focus = 0
		return true
	match state.stage:
		"cambridge_bet":
			state.initial_prediction = action
		"cambridge_box":
			state.enclosed_box_insight = action == "observe_box"
		"tribunal":
			state.tribunal_stance = action
		"madeira":
			state.spare_choice = action
			state.sobral_spares = 6 if action == "sobral_share" else 2
			state.principe_spares = 8 - state.sobral_spares
		"principe":
			_observe_totality()
		"sobral":
			_review_archive(action)
		"burlington_beat_1":
			_open_workbook()
		"morning_paper":
			state.headline = HEADLINE
			state.ending_reached = true
	state.stage = STAGES.keys()[state.trace.size()]
	state.trace.append(state.stage)
	state.transition_cues.append("cut" if state.reduced_motion else "page_turn")
	_focus = 0
	return true


func _observe_totality() -> void:
	var weather := RandomNumberGenerator.new()
	weather.seed = state.seed
	var measurement := RandomNumberGenerator.new()
	measurement.seed = 64 + state.seed
	var opening := weather.randf_range(0.05, 0.35)
	var stock: int = 4 + state.principe_spares
	var plates: Array[Dictionary] = []
	var readings: Array[Dictionary] = []
	# Observe in 12-second slots, with time to change holders. Cloud thins later.
	for start in range(12, TOTALITY_S - EXPOSURE_S + 1, 18):
		var roll := weather.randf()
		var clear_s := 0
		if not state.all_cloud:
			var chance := opening + 0.16 * float(start) / TOTALITY_S
			if roll < chance:
				clear_s = weather.randi_range(9, EXPOSURE_S)
			elif roll < chance + 0.28:
				clear_s = weather.randi_range(2, 8)
		# Keep a timed attempt every fifth slot even when the sky stays overcast.
		if clear_s == 0 and (start - 12) % 90 != 0:
			continue
		var reading := {}
		if clear_s >= 7:
			var haze_sigma := 0.25 + 0.08 * (EXPOSURE_S - clear_s)
			var sigma := sqrt(haze_sigma * haze_sigma + _setting_sigma * _setting_sigma)
			var value := 1.75 - 0.03 * (EXPOSURE_S - clear_s) + measurement.randfn(0.0, sigma)
			reading = {"value": value, "sigma": sigma}
			readings.append(reading)
		plates.append({"start_s": start, "end_s": start + EXPOSURE_S, "clear_s": clear_s, "reading": reading})
		if plates.size() == stock:
			break
	state.plates = plates
	state.exposed = plates.size()
	state.unexposed = stock - plates.size()
	state.unreadable = plates.size() - readings.size()
	state.personal = _combine(readings)


func _review_archive(action: String) -> void:
	var choice: Array = ASTROGRAPH_CHOICES[action]
	var weight: float = choice[0]
	# Historical 4-inch probable error converted to σ. The disputed astrograph
	# lacks reliable error bars, so its nominal σ belongs to the model only.
	var series: Array[Dictionary] = [{"value": 1.98, "sigma": 0.12 / 0.6745}]
	if state.personal.n > 0:
		series.append(state.personal)
	if weight > 0.0:
		series.append({"value": 0.93, "sigma": ASTROGRAPH_SIGMA / sqrt(weight)})
	state.archive = {"astro_weight": weight, "methodological_stance": choice[1],
		"astrograph_reductions": [0.93, 1.52], "combined": _combine(series)}


func _combine(readings: Array[Dictionary]) -> Dictionary:
	if readings.is_empty():
		return {"n": 0}
	var weight_sum := 0.0
	var value_sum := 0.0
	for reading in readings:
		var weight: float = 1.0 / (reading.sigma * reading.sigma)
		weight_sum += weight
		value_sum += reading.value * weight
	return {"n": readings.size(), "value": value_sum / weight_sum, "sigma": 1.0 / sqrt(weight_sum)}


func _open_workbook() -> void:
	var personal: Dictionary = state.personal
	var has_reading: bool = personal.n > 0
	var copy: Array = BURLINGTON_COPY[state.locale]
	var reaction := "L11"
	var reason := "sobral_four_inch"
	if has_reading:
		var sees_einstein: bool = absf(personal.value - 1.75) <= 2.0 * personal.sigma
		var sees_newton: bool = absf(personal.value - 0.87) <= 2.0 * personal.sigma
		reason = "two_sites" if sees_einstein and not sees_newton else "reserve_judgment"
		if sees_einstein and not sees_newton:
			reaction = "L07"
		elif sees_newton and not sees_einstein:
			reaction = "L09"
		elif not sees_einstein and not sees_newton and absf(personal.value) <= 2.0 * personal.sigma:
			reaction = "L08"
		else:
			reaction = "L10"
	state.ledger = {
		"initial_prediction": state.initial_prediction,
		"prediction_arcsec": 0.87 if state.initial_prediction == "bet_newton" else 1.75,
		"october_reason": reason, "personal_reading": personal, "sky_entry": "cloud" if state.all_cloud else "variable",
		"personal_label": copy[0 if has_reading else 1], "enter_meeting_label": copy[2],
	}
	# London design: prediction and sky pages, personal evidence, Rook's exchange,
	# then the invitation and actual advance, including when the figure is blank.
	state.burlington_beat_1 = ["L01", "L02", "L03", "L04", "L05", "L06", reaction,
		"L15", "L16" if has_reading else "L17", "L85", "L86", "L87", "L12", "L13"]
