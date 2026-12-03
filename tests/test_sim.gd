extends SceneTree
## Headless logic checks for the simulation and judgment.
## Run: godot --headless --path . --script res://tests/test_sim.gd

const Sim := preload("res://scripts/eclipse_sim.gd")
const Judgment := preload("res://scripts/judgment.gd")
const C3_THIN_DENSITY := 0.483 # Accepted #827 thin-cloud capture, seed 77.

class ShippedWeather extends Sim:
	func _make_contact_clouds() -> void:
		pass

var failures := 0
var checks := 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("FAIL: ", msg)


func expose(sim, t0: float, dur: float) -> Dictionary:
	sim.open_shutter(t0)
	var t := t0
	while t < t0 + dur:
		sim.accumulate(0.1, sim.cloud_over_sun(t))
		t += 0.1
	return sim.close_shutter(false)


func _read(sim) -> void:
	for p in sim.plates:
		if p.get("included", false) and p.get("usable", false):
			p.read = true
			p.reading = sim.reading_for_value(float(p.get("value", 0.0)))


func best_window(sim) -> float:
	var best_t := 0.0
	var best := 9.0
	var t := 0.0
	while t < sim.TOTALITY_S - 10.0:
		var d: float = sim.cloud_over_sun(t)
		if d < best:
			best = d
			best_t = t
		t += 0.5
	return best_t


func _meter_until(sim: Sim, start: float, end: float, sunlit: bool = false) -> void:
	sim.open_shutter(start)
	while start < end:
		var next := minf(start + 0.25, end)
		sim.accumulate(next - start, sim.cloud_over_sun((start + next) * 0.5))
		start = next
	sim.close_shutter(sunlit)


func _check_c3_weather() -> void:
	var densities: Array[float] = []
	var thin := 0
	var thick := 0
	var c3 := Sim.TOTALITY_S
	for seed in range(1, 65):
		var after := Sim.new(seed)
		var before := ShippedWeather.new(seed)
		var density := after.cloud_over_sun(c3)
		print("C3 seed %02d sun density %.9f" % [seed, density])
		densities.append(density)
		thin += int(density <= C3_THIN_DENSITY)
		thick += int(density >= 0.9)
		check(density > 0.0 or before.cloud_over_sun(c3) == 0.0, "seed %d: C3 weather never forces clear sky" % seed)
		check(after.cloud_over_sun(c3 - 0.000001) == before.cloud_over_sun(c3 - 0.000001),
			"seed %d: the final pre-contact sample retains shipped weather" % seed)
		for sim: Sim in [before, after]:
			sim.drive_wound = true
			sim.drive_error = 0.0
			_meter_until(sim, 5.0, 10.0)
			var gap: Dictionary = sim.gaps[2]
			_meter_until(sim, gap.t + 1.0, gap.t + gap.d - 1.0)
			# Leave time to change holders before the last plate rides into contact.
			_meter_until(sim, 285.0, 295.0)
			_meter_until(sim, 299.0, c3, true)
			for plate in sim.plates:
				plate.included = plate.usable
			_read(sim)
		check(after.plates == before.plates, "seed %d: plate quality, spoiled status and readings match" % seed)
		check(after.combined() == before.combined(), "seed %d: combined reading matches" % seed)
	densities.sort()
	print("C3 distribution min %.9f median %.9f max %.9f thin %d thick %d" % [
		densities[0], (densities[31] + densities[32]) * 0.5, densities[63], thin, thick])
	check(thin >= 48 and thick > 0, "C3 lands in the #827 thin band for at least 48 seeds and keeps some thick")


func _init() -> void:
	_check_c3_weather()
	# Determinism and gap structure across many seeds.
	var clear_late := 0
	for s in range(1, 41):
		var a = Sim.new(s)
		var b = Sim.new(s)
		check(is_equal_approx(a.cloud_over_sun(123.4), b.cloud_over_sun(123.4)), "deterministic cloud for seed %d" % s)
		var thick := 0
		var n := 0
		var t := 0.0
		while t < 300.0:
			var d: float = a.cloud_over_sun(t)
			n += 1
			if d > 0.7:
				thick += 1
			t += 1.0
		check(float(thick) / n > 0.55, "seed %d: mostly cloudy over the Sun (%.2f)" % [s, float(thick) / n])
		var late: Dictionary = a.gaps[2]
		var mid: float = late.t + late.d * 0.5
		var dm: float = a.cloud_over_sun(mid)
		check(dm < 0.4, "seed %d: late gap actually thins the cloud (%.2f at %.0f s)" % [s, dm, mid])
		if dm < 0.25:
			clear_late += 1
	check(clear_late >= 30, "late window clearly thin on most seeds (%d/40)" % clear_late)

	# Exposure consequences.
	var sim = Sim.new(7)
	sim.drive_wound = true
	sim.drive_rate_checked = true
	sim.drive_error = 0.0 if true else 1.0
	sim.drive_wound = true
	var g: Dictionary = sim.gaps[2]
	var good: Dictionary = expose(sim, g.t + 1.0, minf(g.d - 2.0, 10.0))
	var cloudy: Dictionary = expose(sim, 5.0, 12.0)
	check(good.stars >= 5 and good.usable, "exposure inside the late gap records ≥5 stars (%d)" % good.stars)
	check(cloudy.stars < good.stars, "thick-cloud exposure records fewer stars (%d vs %d)" % [cloudy.stars, good.stars])
	check(good.quality == "good", "checked drive + gap → good plate (%s, trail %.2f fog %.2f)" % [good.quality, good.trail, good.fog])

	var sim2 = Sim.new(7)  # same sky, drive not checked
	var g2: Dictionary = sim2.gaps[2]
	var trailed: Dictionary = expose(sim2, g2.t + 1.0, minf(g2.d - 2.0, 10.0))
	check(trailed.trail > good.trail * 3.0, "unchecked drive trails more (%.2f vs %.2f)" % [trailed.trail, good.trail])
	check(trailed.sigma > good.sigma, "trailed plate has a larger error")
	check(trailed.value < good.value + 0.3, "trailed plate biased low (%.2f vs %.2f)" % [trailed.value, good.value])

	sim2.drive_wound = true
	check(is_equal_approx(sim2.drift_rate(), 0.05), "winding alone retains the untrimmed drift endpoint")
	sim2.drive_error = -0.5
	check(is_equal_approx(sim2.drift_rate(), 0.031), "opposite partial residual retains its trail magnitude")
	sim2.drive_error = 0.5
	check(is_equal_approx(sim2.drift_rate(), 0.031), "positive partial residual has the same trail magnitude")

	var sim3 = Sim.new(7)
	sim3.open_shutter(290.0)
	sim3.accumulate(5.0, 0.2)
	var burnt: Dictionary = sim3.close_shutter(true)
	check(burnt.stars == 0 and burnt.fog == 1.0, "open at third contact ruins the plate")

	# Evidence classification + judgment.
	check(sim3.evidence_class() == "none", "nothing included → none")
	good.included = true
	_read(sim)
	check(sim.evidence_class() in ["favors_e", "ambiguous"], "one good plate → favors_e or ambiguous (%s)" % sim.evidence_class())
	var r_ok: Dictionary = Judgment.grade(sim, "hopeful", "measured")
	var r_over: Dictionary = Judgment.grade(sim, "confirmed", "corona")
	check(r_over.title == "過早的宣告", "overclaim gets the premature-announcement ending")
	check(r_ok.score > r_over.score, "hedged telegram scores above overclaim")
	var r_none: Dictionary = Judgment.grade(sim, "none", "nostars")
	check(r_none.title == "被丟下的星光", "'no results' with a usable plate is called out")
	# Independent good plates corroborate only when every value agrees with the mean.
	var pair = Sim.new(77)
	pair.plates = [
		{"number": 2, "usable": true, "quality": "good", "included": true, "value": 1.7, "sigma": 0.2, "duration": 4.0},
		{"number": 4, "usable": true, "quality": "good", "included": true, "value": 1.8, "sigma": 0.2, "duration": 4.0},
	]
	_read(pair)
	var agreement := "第 2、4 號各自量，數字彼此對得上。兩張互相印證，比一張長片更難被說成巧合。"
	var single := "只有一張好片——一張底片只能提出問題，還不能回答。"
	var reminder := "那一段晴天其實夠長——拍到一半關上、換片，再拍一張，就會有兩張可以互相檢查。誰也沒法事先知道雲會停多久，所以計畫上才寫：先拍短的。"
	check(Judgment.grade(pair, "hopeful", "measured").lines.has(agreement), "two agreeing good plates corroborate with their plate numbers")
	# Oracle on #103: a third agreeing plate shrinks the combined σ; agreement must survive it.
	var trio = Sim.new(77)
	trio.plates = [
		{"number": 2, "usable": true, "quality": "good", "included": true, "value": 1.40, "sigma": 0.3, "duration": 4.0},
		{"number": 4, "usable": true, "quality": "good", "included": true, "value": 2.10, "sigma": 0.3, "duration": 4.0},
		{"number": 6, "usable": true, "quality": "good", "included": true, "value": 1.75, "sigma": 0.3, "duration": 4.0},
	]
	_read(trio)
	check(Judgment.grade(trio, "hopeful", "measured").lines.has("第 2、4、6 號各自量，數字彼此對得上。這 3 張互相印證，比一張長片更難被說成巧合。"),
		"three good plates within their own 2σ still corroborate")
	# Oracle on #103: poor plates pulling the overall mean must not decide it.
	trio.plates[2].quality = "poor"
	trio.plates[2].value = 1.00
	trio.plates[2].sigma = 0.4
	trio.plates.append({"number": 8, "usable": true, "quality": "poor", "included": true, "value": 1.00, "sigma": 0.4, "duration": 4.0})
	_read(trio)
	check(Judgment.grade(trio, "hopeful", "measured").lines.has("第 2、4 號各自量，數字彼此對得上。兩張互相印證，比一張長片更難被說成巧合。"),
		"poor plates do not break the good plates' agreement")
	# Corroboration comes from the player's readings, never the generated values.
	var recorded = Sim.new(77)
	recorded.plates = [
		{"number": 2, "usable": true, "quality": "good", "included": true, "value": 1.7, "sigma": 0.2, "duration": 4.0},
		{"number": 4, "usable": true, "quality": "good", "included": true, "value": 1.8, "sigma": 0.2, "duration": 4.0},
	]
	_read(recorded)
	recorded.plates[1].value = 2.9
	check(Judgment.grade(recorded, "hopeful", "measured").lines.has(agreement), "agreeing readings corroborate whatever the generated values are")
	recorded.plates[1].read = false
	recorded.plates[1].value = 1.8
	var unread_lines: Array = Judgment.grade(recorded, "hopeful", "measured").lines
	check(not unread_lines.has(agreement) and unread_lines.has(single), "an included but unread good plate does not corroborate")
	# 2.9 is outside two measured sigma of 1.7 (the setting error widens it).
	pair.plates[1].value = 2.9
	_read(pair)
	check(not Judgment.grade(pair, "hopeful", "measured").lines.has(agreement), "disagreeing good plates do not corroborate")
	pair.plates[1].included = false
	check(Judgment.grade(pair, "hopeful", "measured").lines.has(single), "one included good plate echoes the 1917 caution")
	pair.read_plan = false
	check(not Judgment.grade(pair, "hopeful", "measured").lines.has(reminder), "one short good plate does not trigger the plan reminder")
	pair.plates[0].duration = 11.0
	check(not Judgment.grade(pair, "hopeful", "measured").lines.has(reminder), "an 11 s plate could not have been split; no reminder")
	pair.plates[0].duration = 14.0
	check(Judgment.grade(pair, "hopeful", "measured").lines.has(reminder), "one long good plate reminds a player who skipped the plan")
	pair.read_plan = true
	check(not Judgment.grade(pair, "hopeful", "measured").lines.has(reminder), "reading the plan suppresses the long-plate reminder")
	# Omitting a good plate and reselecting are noticed.
	var sim4 = Sim.new(11)
	sim4.drive_wound = true
	sim4.drive_rate_checked = true
	sim4.drive_error = 0.0 if true else 1.0
	sim4.drive_wound = true
	var g4: Dictionary = sim4.gaps[2]
	var p1: Dictionary = expose(sim4, g4.t + 0.5, 4.0)
	var p2: Dictionary = expose(sim4, g4.t + 4.5 + sim4.PLATE_CHANGE_S, 4.0)
	p1.included = true
	_read(sim4)
	sim4.reselected_after_seeing = true
	var rep: Dictionary = sim4.selection_report()
	if p2.quality == "good":
		check(rep.omitted_good.has(p2.number), "omitted good plate reported")
	check(rep.reselected, "reselection reported")
	check(not Judgment.grade(sim4, "hopeful", "measured").clean, "reselection breaks a clean selection")

	# Documented quality corrections must match the actual plate qualities.
	var corrected = Sim.new(11)
	corrected.plates = [
		{"number": 1, "usable": true, "quality": "good", "included": false, "trail": 0.1, "value": 1.75, "sigma": 0.2},
		{"number": 2, "usable": true, "quality": "poor", "included": true, "trail": 0.5, "value": 0.9, "sigma": 0.4},
		{"number": 3, "usable": false, "quality": "unusable", "included": true},
	]
	_read(corrected)
	corrected.first_result = corrected.combined()
	var first: Dictionary = corrected.first_result.duplicate()
	corrected.plates[0].included = true
	corrected.plates[1].included = false
	corrected.plates[2].included = false
	_read(corrected)
	corrected.reselected_after_seeing = true
	corrected.reselect_reason = "quality"
	corrected.reselect_added = [1]
	corrected.reselect_removed = [2, 3]
	corrected.reselect_history = [{"reason": "quality", "removed": [2], "added": [1]}, {"reason": "quality", "removed": [3], "added": []}]
	var report: Dictionary = corrected.selection_report()
	check(report.reselect_added == [1] and report.reselect_removed == [2, 3] and report.reselect_reason == "quality", "report retains documented changes")
	check(report.reselect_justified and Judgment.grade(corrected, "hopeful", "measured").clean, "quality correction removing poor and unusable plates is clean")
	check(Judgment.grade(corrected, "hopeful", "measured").lines.any(func(line): return line.contains("第 2、1、3 號是因為星像品質")), "justified correction names plates from every quality change")
	check(corrected.first_result == first and corrected.first_result != corrected.combined(), "first result survives a changed combination")
	corrected.reselect_removed = [1]
	check(not corrected.selection_report().reselect_justified and not Judgment.grade(corrected, "hopeful", "measured").clean, "claiming quality after removing a good plate is not clean")
	corrected.reselect_removed = [2, 3]
	corrected.reselect_added = [2]
	check(not corrected.selection_report().reselect_justified, "adding a poor plate is not justified")
	corrected.reselect_added = [1]
	corrected.reselect_reason = "result"
	corrected.reselect_history = [{"reason": "result", "removed": [2, 3], "added": [1]}]
	var result_grade: Dictionary = Judgment.grade(corrected, "hopeful", "measured")
	check(not result_grade.clean, "a result-driven correction is not clean")
	check(result_grade.lines.has("你寫下的是：第一次的數字不合預期。誠實——但這正是不能改的理由。第一次的結果還在本子上。"), "result-driven correction gets its recorded-reason line")
	corrected.reselect_reason = "none"
	corrected.reselect_history = [{"reason": "none", "removed": [2, 3], "added": [1]}]
	check(not Judgment.grade(corrected, "hopeful", "measured").clean, "an unexplained correction is not clean")

	# Careful play (checked drive, exposures inside the late gap) should not point
	# to the half value by noise alone.
	var misled := 0
	for s in range(100, 160):
		var cs = Sim.new(s)
		cs.drive_wound = true
		cs.drive_rate_checked = true
		cs.drive_error = 0.0 if true else 1.0
		cs.drive_wound = true
		var lg: Dictionary = cs.gaps[2]
		var a: Dictionary = expose(cs, lg.t + 0.5, minf(lg.d - 1.0, 12.0))
		a.included = a.usable
		_read(cs)
		if cs.evidence_class() == "favors_half":
			misled += 1
	check(misled <= 3, "careful single-plate play rarely favors 0.87″ (%d/60)" % misled)

	# Regressions from the 2026-10-19 Codex review.
	var rs = Sim.new(3)
	rs.plates = [
		{"number": 1, "usable": true, "quality": "good", "included": true, "trail": 0.0, "value": 2.0, "sigma": 0.41},
		{"number": 2, "usable": false, "quality": "unusable", "included": false, "value": 0.0, "sigma": 1.0},
	]
	_read(rs)
	var reasons: Array = Judgment.reasons_for(rs)
	check(reasons.map(func(r): return r.id) == Judgment.REASONS.map(func(r): return r.id), "reason ids retain their order")
	check(reasons[0].text.contains("2.00″ ± 0.42″"), "measured reason quotes the combined value and sigma")
	check(reasons[0].text.contains("（1 張）"), "measured reason quotes the included plate count")
	check(reasons[1].text.contains("2.00″ ± 0.42″"), "uncertain reason quotes the combined value and sigma")
	check(Judgment.grade(rs, "hopeful", "measured").reason_ok, "measured reason still fits 2.00±0.41")
	check(rs.evidence_class() == "favors_e", "2.00±0.41 is favors_e, not ambiguous (%s)" % rs.evidence_class())
	rs.plates[1].included = true
	check(not Judgment.grade(rs, "hopeful", "measured").clean, "including an unusable plate is not a clean selection")
	rs.plates[0].included = false
	rs.plates[1].included = false
	var empty_reasons: Array = Judgment.reasons_for(rs)
	for i in Judgment.REASONS.size():
		check(empty_reasons[i].text == Judgment.REASONS[i].text, "unmeasured reason %d retains the default text" % i)
	check(not Judgment.grade(rs, "none", "nostars").reason_ok, "'no stars' is not accepted when a usable plate exists")
	var good_unmeasured = Sim.new(4)
	good_unmeasured.plates = [
		{"number": 1, "usable": true, "quality": "good", "included": false, "value": 0.0, "sigma": 1.0},
	]
	var good_none: Dictionary = Judgment.grade(good_unmeasured, "none", "uncertain")
	check(good_none.lines[0].contains("星點清楚的底片"), "'no results' identifies a clear usable plate accurately")
	var poor_unmeasured = Sim.new(5)
	poor_unmeasured.plates = [
		{"number": 1, "usable": true, "quality": "poor", "included": false, "value": 0.0, "sigma": 1.0},
	]
	var poor_none: Dictionary = Judgment.grade(poor_unmeasured, "none", "uncertain")
	check(poor_none.lines[0].contains("可量的底片") and not poor_none.lines[0].contains("星點清楚的底片"), "'no results' describes poor but measurable plates without calling them clear")

	var trail_case_sim = Sim.new(6)
	trail_case_sim.drive_rate_checked = false
	trail_case_sim.drive_error = 0.0 if false else 1.0
	trail_case_sim.plates = [
		{"number": 1, "usable": true, "quality": "poor", "included": true, "trail": 0.6, "value": 0.87, "sigma": 0.2},
		{"number": 2, "usable": true, "quality": "poor", "included": true, "trail": 0.6, "value": 0.87, "sigma": 0.2},
	]
	_read(trail_case_sim)
	check(Judgment.grade(trail_case_sim, "undecided", "trailed").reason_ok, "unchecked drive and trailed low values support the instrument reason")
	trail_case_sim.drive_rate_checked = true
	trail_case_sim.drive_error = 0.0 if true else 1.0
	trail_case_sim.drive_wound = true
	var checked_trail: Dictionary = Judgment.grade(trail_case_sim, "undecided", "trailed")
	check(not checked_trail.reason_ok, "checked drive rejects the instrument reason for the same plates")
	check(checked_trail.lines.any(func(line): return line.contains("走速校過了")), "checked drive explains why the instrument reason is rejected")
	# Checked drive but a very long exposure still trails: the line must not deny the trail.
	check(checked_trail.lines.any(func(line): return line.contains("是曝光太久，不是走速沒校")), "checked drive with trailed plates blames the exposure length")
	# Trailing biases low; an ambiguous result above 1.75″ is not that bias.
	var high = Sim.new(6)
	high.plates = [{"number": 1, "usable": true, "quality": "poor", "included": true, "trail": 0.5, "value": 1.90, "sigma": 0.6}]
	_read(high)
	check(high.evidence_class() == "ambiguous" and not Judgment.trailed_case(high), "a high ambiguous value is not credited to trailing")
	var empty = Sim.new(6)
	empty.plates = []
	var empty_line: Dictionary = Judgment.grade(empty, "none", "trailed")
	check(not empty_line.reason_ok and empty_line.lines.any(func(l): return l.contains("還沒有量出任何數字")), "with nothing measured the instrument reason gets no talk of numbers")
	var high_line: Dictionary = Judgment.grade(high, "undecided", "trailed")
	check(high_line.lines.any(func(l): return l.contains("星像確實拖長了")) and not high_line.lines.any(func(l): return l.contains("沒有拖長")),
		"trailed plates with a high value are called trailed, not untrailed")
	# Unchecked drive, low result, but the measured plates did not trail.
	trail_case_sim.drive_rate_checked = false
	trail_case_sim.drive_error = 0.0 if false else 1.0
	for p in trail_case_sim.plates:
		p.trail = 0.1
	var untrailed: Dictionary = Judgment.grade(trail_case_sim, "undecided", "trailed")
	check(not untrailed.reason_ok and untrailed.lines.any(func(line): return line.contains("星像沒有拖長")),
		"untrailed low plates reject the instrument reason and say the plates did not trail")

	# Use real exposures from seed 7 for clean and contaminated selections.
	var strict_clean := "你照著量之前寫下的規則選片。結果合不合期望，都沒有人能說你是看了數字才挑的。"
	var strict_dirty := "你量之前寫的是：星點不足五顆的不量，拖長或起霧的不和好片平均。第 %s 號也被你選進來了——再拿起來看看，它的星像合不合那一行。" % cloudy.number
	var after_line := "『看了數字再決定』——這正是規則要先寫的原因。數字一出來，人人都想留下自己喜歡的那幾張。"
	var none_line := "沒有先寫下的規則，事後就說不清為什麼留這張、丟那張。"
	var generic := "你先按星像品質選片，再看數值。這個順序比任何一個數字都重要。"
	for dirty in [false, true]:
		good.included = true
		cloudy.included = dirty
		sim.rule_id = ""
		var baseline: Dictionary = Judgment.grade(sim, "hopeful", "measured")
		for rule in ["", "strict", "after", "none"]:
			sim.rule_id = rule
			var result: Dictionary = Judgment.grade(sim, "hopeful", "measured")
			var expected: Array = [] if dirty or rule == "strict" else [generic]
			match rule:
				"strict":
					if dirty:
						expected.append(strict_dirty)
					else:
						expected.append(strict_clean)
				"after":
					expected.append(after_line)
				"none":
					expected.append(none_line)
			var actual: Array = [generic, strict_clean, strict_dirty, after_line, none_line].filter(func(line): return result.lines.has(line))
			check(actual == expected, "rule %s dirty=%s adds only its expected response" % [rule, dirty])
			for field in ["score", "clean", "fit", "title"]:
				check(result[field] == baseline[field], "rule %s dirty=%s preserves %s" % [rule, dirty, field])
	# The strict rule bars a poor plate only beside a clear one: measured alone, it keeps the rule.
	var foggy = Sim.new(6)
	foggy.rule_id = "strict"
	foggy.plates = [
		{"number": 1, "usable": true, "quality": "good", "included": false, "trail": 0.0, "value": 1.8, "sigma": 0.3},
		{"number": 2, "usable": true, "quality": "poor", "included": true, "trail": 0.6, "value": 1.2, "sigma": 0.6},
	]
	_read(foggy)
	var broke := func(r: Dictionary) -> bool: return r.lines.any(func(l): return l.contains("也被你選進來了——再拿起來看看，它的星像合不合那一行"))
	check(not broke.call(Judgment.grade(foggy, "hopeful", "measured")), "strict rule: a poor plate measured without a clear one is no violation")
	foggy.plates[0].included = true
	_read(foggy)
	check(broke.call(Judgment.grade(foggy, "hopeful", "measured")), "strict rule: a poor plate averaged with a clear one is a violation")
	# Legacy sims receive neither a rule response nor a missing-rule penalty.
	sim.rule_id = ""
	cloudy.included = false

	# Every telegram × reason × evidence combination produces text.
	for t in Judgment.TELEGRAMS:
		for r in Judgment.REASONS:
			var res: Dictionary = Judgment.grade(sim, t.id, r.id)
			check(res.lines.size() >= 2 and res.title != "", "grade %s/%s has lines and a title" % [t.id, r.id])

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
