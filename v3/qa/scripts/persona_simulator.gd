extends RefCounted
## Drives the model with persona choices and writes the seed-by-seed QA summary.

const Matrix := preload("res://v3/qa/scripts/expedition_matrix.gd")
const REPORT_PATH := "res://v3/qa/qa_matrix_report.json"
const PROFILES := {
	"physics_novice": {
		"choices": ["bet_newton", "observe_box", "science_above_borders", "principe_share", "full_astrograph"],
		"setting_sigma": 0.18,
	},
	"rigorous_scientist": {
		"choices": ["bet_einstein", "observe_box", "quaker_conscience_first", "principe_share", "exclude_astrograph"],
		"setting_sigma": 0.05,
	},
	"keyboard_only_accessibility": {
		"choices": ["bet_einstein", "observe_box", "science_above_borders", "sobral_share", "quarter_astrograph"],
		"setting_sigma": 0.12,
	},
	"storm_unlucky_route": {
		"choices": ["bet_newton", "leave_box", "quaker_conscience_first", "sobral_share", "half_astrograph"],
		"setting_sigma": 0.12,
	},
}


static func play(seed: int, persona: String, locale: String, motion: Variant = null) -> Dictionary:
	var profile: Dictionary = PROFILES[persona]
	var keyboard := persona == "keyboard_only_accessibility"
	var reduced_motion := keyboard if motion == null else bool(motion)
	var matrix := Matrix.new(seed, locale, reduced_motion, 1.2 if keyboard else 1.0,
		persona == "storm_unlucky_route", profile.setting_sigma)
	var route: Array = profile.choices.duplicate()
	route.insert(4, "observe_totality")
	route.append_array(["enter_meeting", "read_morning_paper"])
	for action: String in route:
		if persona == "physics_novice" and "read_hint" in matrix.actions():
			matrix.click("read_hint")
		var advanced := _choose_by_keyboard(matrix, action) if keyboard else matrix.click(action)
		if not advanced:
			break
	return matrix.state


static func _choose_by_keyboard(matrix: Matrix, action: String) -> bool:
	for stop in matrix.actions().size():
		if matrix.focused_action() == action:
			return matrix.press_key(KEY_ENTER)
		matrix.press_key(KEY_TAB)
	return false


static func summarize(persona: String, locale: String, motion: bool, runs: Array[Dictionary]) -> Dictionary:
	var seeds: Array[Dictionary] = []
	var reached := 0
	var blank := 0
	for run in runs:
		reached += int(run.ending_reached)
		blank += int(run.has("personal") and run.personal.n == 0)
		seeds.append({
			"seed": run.seed, "all_cloud": run.all_cloud, "stage": run.stage,
			"exposed": run.get("exposed"), "measurable": run.personal.n if run.has("personal") else null,
		})
	return {"persona": persona, "locale": locale, "reduced_motion": motion, "text_scale": runs[0].text_scale,
		"ending_reached": reached, "softlocks": runs.size() - reached, "zero_readings": blank, "seeds": seeds}


static func write_report(rows: Array[Dictionary]) -> Error:
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"seed_count": Matrix.SEED_COUNT, "matrix": rows}) + "\n")
	return file.get_error()
