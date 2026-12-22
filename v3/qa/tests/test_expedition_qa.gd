extends SceneTree

const Simulator := preload("res://v3/qa/scripts/persona_simulator.gd")
const PERSONAS := ["physics_novice", "rigorous_scientist", "keyboard_only_accessibility", "storm_unlucky_route"]
const LOCALES := ["en", "ja", "zh_TW", "ko"]

var checks := 0
var failures := 0
var context := ""


func _init() -> void:
	var rows: Array[Dictionary] = []
	var baseline := {}
	var localized_fallbacks := {}
	var exposed_counts := {}
	var measurable_counts := {}
	var reached := 0
	var blank := 0
	var all_cloud := 0
	for persona: String in PERSONAS:
		for locale: String in LOCALES:
			for motion: bool in [false, true]:
				var runs: Array[Dictionary] = []
				for seed in 64:
					context = "%s %s reduced_motion=%s seed=%d" % [persona, locale, motion, seed]
					var run := Simulator.play(seed, persona, locale, motion)
					runs.append(run)
					expect(run.ending_reached, "expedition reaches its ending from %s" % run.stage)
					if not run.ending_reached:
						continue
					reached += 1
					blank += int(run.personal.n == 0)
					all_cloud += int(run.all_cloud)
					check_run(run, persona, locale, motion, seed)
					var key := [persona, seed]
					var evidence := [run.plates, run.personal, run.archive, run.burlington_beat_1, run.headline]
					if locale == "en" and not motion:
						baseline[key] = evidence
					else:
						expect(evidence == baseline[key], "locale and motion preserve the same seeded evidence")
					if persona == "physics_novice":
						exposed_counts[run.exposed] = true
						measurable_counts[run.personal.n] = true
					if persona == "rigorous_scientist" and run.personal.n > 0:
						expect(run.personal.sigma < baseline[["physics_novice", seed]][1].sigma,
							"scientist has tighter personal error bars with the same weather and allocation")
					if run.personal.n == 0:
						localized_fallbacks[run.ledger.personal_label] = true
				rows.append(Simulator.summarize(persona, locale, motion, runs))
	context = "matrix"
	expect(reached == 2048 and rows.size() == 32, "all 64 seeds × 4 personas × 4 locales × 2 motion modes reach an ending")
	expect(all_cloud == 536 and blank >= all_cloud and blank < reached, "seed zero and the storm persona exercise the blank route")
	expect(exposed_counts.size() >= 3 and measurable_counts.size() >= 3, "weather varies both exposed and measurable counts")
	expect(localized_fallbacks.size() == 4 and not localized_fallbacks.has(""),
		"all four locales have distinct blank-ledger copy")
	expect(Simulator.play(0, "keyboard_only_accessibility", "en").get("reduced_motion", false),
		"keyboard persona defaults to reduced motion")
	if failures == 0:
		expect(Simulator.write_report(rows) == OK, "JSON matrix report is written")
	print("Expedition QA: %d/%d endings, %d zero-reading runs (%d all-cloud), %d checks, %d failures"
		% [reached, 2048, blank, all_cloud, checks, failures])
	quit(int(failures > 0))


func check_run(run: Dictionary, persona: String, locale: String, motion: bool, seed: int) -> void:
	expect(run.trace == ["cambridge_bet", "cambridge_box", "tribunal", "madeira", "principe",
		"sobral", "burlington_beat_1", "morning_paper", "ending"], "every stage advances in order")
	expect(run.locale == locale and run.reduced_motion == motion, "requested settings reach the model")
	expect(run.transition_cues.size() == 8
		and run.transition_cues.all(func(cue): return cue == ("cut" if motion else "page_turn")),
		"every transition uses the requested motion mode")
	var outcomes := {
		"physics_novice": ["bet_newton", true, "science_above_borders", "principe_share", 1.0, "full_weight"],
		"rigorous_scientist": ["bet_einstein", true, "quaker_conscience_first", "principe_share", 0.0, "set_aside_with_scale_caveat"],
		"keyboard_only_accessibility": ["bet_einstein", true, "science_above_borders", "sobral_share", 0.25, "quarter_weight"],
		"storm_unlucky_route": ["bet_newton", false, "quaker_conscience_first", "sobral_share", 0.5, "half_weight"],
	}
	expect([run.ledger.initial_prediction, run.enclosed_box_insight, run.tribunal_stance, run.spare_choice,
		run.archive.astro_weight, run.archive.methodological_stance] == outcomes[persona],
		"persona choices survive the expedition")
	expect(run.ledger.prediction_arcsec == (0.87 if run.ledger.initial_prediction == "bet_newton" else 1.75),
		"ledger preserves the initial forecast")
	if persona == "physics_novice":
		expect(run.hints_read == ["forecast", "conscience", "replication", "cloud", "scale"],
			"novice explores every hint")
	if persona == "keyboard_only_accessibility":
		expect(run.text_scale == 1.2 and run.pointer_actions == 0 and run.key_actions > 8,
			"all decisions are reachable by Tab and Enter at 1.2× text")
	expect(run.sobral_spares + run.principe_spares == 8 and run.sobral_spares == (6 if run.spare_choice == "sobral_share" else 2),
		"Madeira conserves the shared spares and honors the allocation")
	expect(run.exposed == run.plates.size() and run.exposed + run.unexposed == 4 + run.principe_spares
		and run.unexposed >= 0, "every Príncipe plate is accounted for exactly once")
	var measurable := 0
	var previous_end := -4
	var value_sum := 0.0
	var weight_sum := 0.0
	for plate: Dictionary in run.plates:
		expect(plate.start_s >= 0 and plate.start_s >= previous_end + 4 and plate.end_s <= 302
			and plate.clear_s >= 0 and plate.clear_s <= plate.end_s - plate.start_s, "exposure fits totality and plate-change time")
		previous_end = plate.end_s
		if not plate.reading.is_empty():
			measurable += 1
			expect(plate.clear_s >= 7 and is_finite(plate.reading.value)
				and is_finite(plate.reading.sigma) and plate.reading.sigma > 0.0, "readable plate has finite evidence")
			var weight: float = 1.0 / (plate.reading.sigma * plate.reading.sigma)
			value_sum += plate.reading.value * weight
			weight_sum += weight
		else:
			expect(plate.clear_s < 7, "unreadable plate lacks enough clear exposure")
	expect(run.unreadable + measurable == run.exposed and measurable == run.personal.n,
		"measurable and unreadable plates partition the exposures")
	if measurable > 0:
		expect(is_equal_approx(run.personal.value, value_sum / weight_sum)
			and is_equal_approx(run.personal.sigma, 1.0 / sqrt(weight_sum)), "personal reading combines measured plates")
	else:
		expect(run.personal == {"n": 0} and run.ledger.october_reason == "sobral_four_inch",
			"blank reading stays blank and independent evidence is available")
	expect(run.all_cloud == (seed == 0 or persona == "storm_unlucky_route"), "all-cloud fixtures are deterministic")
	if run.all_cloud:
		expect(run.exposed > 0 and measurable == 0 and run.plates.all(func(plate): return plate.clear_s == 0),
			"cloudy exposures provide zero measurable plates")
	check_ending(run)


func check_ending(run: Dictionary) -> void:
	var sobral_weight := 1.0 / pow(0.12 / 0.6745, 2)
	var personal_weight := 0.0
	var personal_term := 0.0
	if run.personal.n > 0:
		personal_weight = 1.0 / pow(run.personal.sigma, 2)
		personal_term = run.personal.value * personal_weight
	var astro_weight: float = run.archive.astro_weight / pow(0.45, 2)
	var total := sobral_weight + personal_weight + astro_weight
	var combined: Dictionary = run.archive.combined
	expect(is_finite(combined.value) and is_finite(combined.sigma)
		and combined.n == 1 + int(run.personal.n > 0) + int(astro_weight > 0.0)
		and is_equal_approx(combined.value, (1.98 * sobral_weight + personal_term + 0.93 * astro_weight) / total)
		and is_equal_approx(combined.sigma, 1.0 / sqrt(total)), "archive uses the weighted inverse variances")
	expect(run.archive.astrograph_reductions == [0.93, 1.52], "both disputed reductions remain visible")
	expect(run.headline == "Sobral 1.98″ / Príncipe 1.61″", "the newspaper always prints the historical figures")
	expect(run.ledger.personal_reading == run.personal, "personal reading stays in the ledger")
	var beat: Array = run.burlington_beat_1
	var is_blank: bool = run.personal.n == 0
	expect(beat.size() == 14 and beat.slice(0, 6) == ["L01", "L02", "L03", "L04", "L05", "L06"]
		and (beat[6] == "L11" if is_blank else beat[6] in ["L07", "L08", "L09", "L10"])
		and beat.slice(7) == ["L15", "L17" if is_blank else "L16", "L85", "L86", "L87", "L12", "L13"]
		and not run.ledger.enter_meeting_label.is_empty(), "full Burlington Beat 1 plays with the correct ledger branch")


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures <= 12:
			printerr("FAIL [%s] %s" % [context, message])
