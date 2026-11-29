extends SceneTree
## Conversion arc move D: the October 1919 epilogue. Every ledger outcome is played
## through the real dialogue, the chart overlay paints the copied rows through its own
## draw path, and the ending is the one the epilogue shows from the stored snapshot.
## Run: godot --headless --path . --script res://tests/test_epilogue.gd

const SCENE := "res://scenes/epilogue.tscn"
const CONTENT := preload("res://scripts/cambridge/content_epilogue.gd")
const MainContent := preload("res://scripts/content.gd")
const ENDING := preload("res://scripts/ending.gd")
const Settings := preload("res://scripts/settings.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)


func _run() -> void:
	var story: Node = root.get_node("Story")
	story.reset()
	await _test_reunion(story)
	story.reset()
	await _test_restart_clears_run(story)
	story.reset()
	_test_verdict_ledger()
	await _test_ledger_cases(story)
	story.reset()
	await _test_full_flow(story)
	story.reset()
	await _test_final_replies(story)
	story.reset()
	_test_final_reply_rules()
	story.reset()
	await _test_sobral_reading(story)
	story.reset()
	await _test_october_bet(story)
	story.reset()
	await _test_mercury(story)
	story.reset()
	await _test_gamepad(story)
	story.reset()
	check(not story.epilogue_done and story.ending_plate == null and story.ending_plate_caption == "",
		"Story.reset clears the epilogue state")
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _test_reunion(story: Node) -> void:
	var replies := ["那我要聽。從雲開始講。", "範圍很寬，也是一個答案。你以前不會這樣說。", "那就慢慢告訴我。今天晚上很長。"]
	for i in [0, 1, 2, -1]:
		story.reset()
		story.kit_first = i
		story.sky_promise = 0 if i == 0 else 1
		story.bond_tone = "close" if i == 0 else "warm"
		var run := _make_run({"n": 0}, {})
		run.kit_line = "給 Kit：我看見了雲。" if i == 0 else ""
		story.runs.append(run)
		var chapter = await _new_epilogue()
		var seq: Array = chapter.ui._seq
		var text := _text(chapter)
		check(chapter.world.kit.visible and (chapter.world.kit.get_meta("room_collision_shape") as CollisionShape3D).disabled, "Kit is visible without a collider")
		check(text.find("你瘦了。") >= 0 and text.find("Greenwich 來信了") > text.find("你瘦了。"), "Kit speaks before the opening")
		check(str(seq[1].s) == str(CONTENT.YOU) and str(seq[1].t) == ("我看見了雲。" if i == 0 else "……我回來了。"), "the player delivers the saved line or fallback")
		for j in 3:
			check(text.contains(replies[j]) == (i == j), "kit_first %d selects reply %d" % [i, j])
		check(text.contains("你要我寫這裡變了什麼。我寫了。") == (i == 0), "sky promise selects its reply")
		check(text.contains("你沒要我寫，我還是記下來了。") == (i != 0), "other sky promise selects its reply")
		check(text.contains("……裡面寫了什麼，以後再說。不是今晚。") == (i == 0), "close bond selects its envelope line")
		check(text.contains("反正裡面寫的，剛剛都說了。省一張郵票。") == (i != 0), "warm bond selects its envelope line")
		var count := seq.size()
		_finish(chapter)
		check(chapter.beat == chapter.Beat.LETTER, "reunion and opening reach LETTER together")
		chapter._interact("letter")
		count += chapter.ui._seq.size()
		var letter_text := _text(chapter)
		check(letter_text.contains(CONTENT.letter()[0].t), "longest reunion keeps the complete reconstructed letter")
		_finish(chapter)
		for step in 3:
			chapter.chart.button.pressed.emit()
		check(chapter.chart.step == 3 and chapter.chart.question.text == "Sobral 4 吋那一點：細線（兩倍誤差）裡容得下哪一個？",
			"reunion reaches the exact first Sobral question after three copy clicks")
		check(count + 1 == 8, "longest reunion includes Sobral question in eight entries (got %d)" % (count + 1))
		for line in ["你瘦了。", "說吧。你決定好要先跟我說的那一句。", "工作簿給我看看。……最後一頁。",
			"這是你自己抬頭看到的。好。", "Trumpington 街的路燈又亮了。那張空桌子，坐了一個什麼都要加糖的一年級生。",
			"那顆變星，我量到分鐘了。它一次也沒有遲到。遲到的是我。", "桌角那個信封，上面寫著你的名字。",
			"那是給你的。船要走六個星期，你會比它先到家。所以我沒寄。", "Greenwich 來信了。Dyson 寫的，在桌上。你先看。"]:
			check(text.contains(line), "longest reunion preserves: " + line)
		for entry in seq:
			if str(entry.s) == "Kit":
				check(not str(entry.t).begins_with("（"), "Kit reunion has no parenthetical narrator text under Kit")
		chapter.free()
		await process_frame


func _finish_tableau(chapter, conceded: bool) -> void:
	check(chapter.beat != chapter.Beat.ENDING and chapter._busy, "close locks input before the tableau")
	var deadline := create_timer(8.0, false)
	while chapter._pending != "tableau" and deadline.time_left > 0.0:
		await process_frame
	check(chapter._pending == "tableau" and chapter.beat != chapter.Beat.ENDING, "tableau plays before ENDING")
	var text := _text(chapter)
	check(text.contains("放著吧。總會有人想看，你是怎麼得到這個數字的。" if conceded else "放著吧。總會有人想來爭。"), "tableau reflects the ledger outcome")
	check(text.contains("走吧，到外面去。你說過要指給我看的。"), "Kit closes the tableau")
	_finish(chapter)


## A restart inside the epilogue starts the room over: the answer keys it writes go,
## including the October line and the Sobral reading, so a replay shows neither.
func _test_restart_clears_run(story: Node) -> void:
	var chapter = await _new_epilogue()
	var run := _make_run({"n": 3, "value": 1.90, "sigma": 0.09}, {"lo": 1.20, "hi": 2.10})
	run["astro_weight"] = 1
	run["click"] = 1
	run["final_reason"] = 2
	run["bet_oct"] = 2
	run["sobral_read"] = 1
	story.runs.clear()
	story.runs.append(run)
	# The test scene has no current_scene; the reload at the end is a no-op here.
	current_scene = null
	chapter._restart(false)
	check(not run.has("bet_oct") and not run.has("sobral_read"),
		"a restart clears the October line and the Sobral reading from the run")
	check(not run.has("astro_weight") and not run.has("click") and not run.has("final_reason"),
		"a restart still clears the earlier epilogue answers")
	chapter.free()
	await process_frame


## A run shaped like `main._record_run()`; the fields Ending.build reads are all here.
func _make_run(combined: Dictionary, bounds: Dictionary, clean := true) -> Dictionary:
	return {"seed": 4242, "exposures": [], "combined": combined,
		"rule_id": "brightest", "bet": {}, "bet_pick": 0, "telegram_id": "hopeful",
		"reason_id": "sharp", "reason_text": "星像清楚，底片可用。",
		"score": 80, "clean": clean,
		"grade": {"title": "看得清楚", "fit": 2, "clean": clean, "lines": ["你的底片說得清楚。"]},
		"first_result": null, "reselected_after_seeing": false,
		"drive_rate_checked": true, "drive_wound": true,
		"plate_total": 16, "plates_available": 14,
		"plate_counts": {"good": 10, "poor": 3, "unusable": 1},
		"bounds": bounds, "departure_kit": false, "kit_line": ""}


func _plate() -> ImageTexture:
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.1, 0.12))
	return ImageTexture.create_from_image(image)


func _new_epilogue() -> Node:
	var chapter = load(SCENE).instantiate()
	root.add_child(chapter)
	# The opening's fades and caption advance on the scene clock.
	var deadline := create_timer(15.0, false)
	while chapter._pending != "opening" and deadline.time_left > 0.0:
		await process_frame
	check(chapter._pending == "opening", "the epilogue reaches its opening dialogue within 15 s")
	return chapter


## Advances every open page; choices use the caller's pick or the first option.
func _finish(chapter, picks := {}) -> void:
	var guard := 100
	while chapter.ui.dialog_active() and guard > 0:
		guard -= 1
		var entry: Dictionary = chapter.ui._seq[chapter.ui._seq_i]
		if entry.has("choices"):
			chapter.ui._choose(int(picks.get(str(entry.get("key", "")), 0)))
		else:
			chapter.ui._advance()
	check(guard > 0, "test dialogue terminates")


func _text(chapter) -> String:
	var out := ""
	for line in chapter.ui._seq:
		out += str(line.get("s", "")) + "：" + str(line.get("t", "")) + "\n"
	return out


func _test_final_replies(story: Node) -> void:
	var cases := [
		{"choice": 0, "case": "zero_only", "combined": {"n": 2, "value": 0.0, "sigma": 0.13}, "bounds": {"lo": -0.26, "hi": 0.26}, "pick": 1,
			"reply": "你的底片只容得下零。你要是憑它們改了想法，先寫清楚：儀器查過了沒有。"},
		{"choice": 0, "case": "inconclusive", "combined": {"n": 2, "value": 0.45, "sigma": 0.18}, "bounds": {"lo": 0.09, "hi": 0.81}, "pick": 1,
			"reply": "你的底片還分不出 0.87 和 1.75，剛才我們都看見了。讓你改變想法的，也許不是那個數字，是你親手量過它。那就照這樣寫。"},
		{"choice": 0, "case": "own_low", "combined": {"n": 2, "value": 0.70, "sigma": 0.12}, "bounds": {"lo": 0.40, "hi": 1.50}, "pick": 1,
			"reply": "你的底片站在我這邊。你要是憑它們改了想法，改的方向，和 Sobral 的小鏡頭相反。寫清楚，別讓後人替你猜。"},
		{"choice": 0, "case": "inconclusive", "combined": {"n": 2, "value": 1.30, "sigma": 0.30}, "bounds": {"lo": 0.60, "hi": 1.90}, "pick": 1,
			"reply": "你的底片還分不出 0.87 和 1.75，剛才我們都看見了。讓你改變想法的，也許不是那個數字，是你親手量過它。那就照這樣寫。"},
		{"choice": 0, "case": "no_value", "combined": {"n": 0, "value": 0.0, "sigma": 0.0}, "bounds": {}, "pick": 1,
			"reply": "你沒有帶回數值。你要寫底片，就寫明白：改變你的是拍它們的那幾分鐘，不是數字。"},
		{"choice": 0, "case": "conceded", "combined": {"n": 3, "value": 1.90, "sigma": 0.09}, "bounds": {"lo": 1.20, "hi": 2.10}, "pick": 2,
			"reply": "你在 1917 年就寫了 1.75。那你改變的不是數字——是你憑什麼相信它。"},
		{"choice": 0, "case": "conceded", "combined": {"n": 3, "value": 1.90, "sigma": 0.09}, "bounds": {"lo": 1.20, "hi": 2.10}, "pick": 1,
			"reply": "那就這麼寫。"},
		{"choice": 1, "case": "no_value", "combined": {"n": 0, "value": 0.0, "sigma": 0.0}, "bounds": {}, "pick": 2,
			"reply": "你在 1917 年就寫了 1.75。那你改變的不是數字——是你憑什麼相信它。"},
		{"choice": 1, "case": "changed_prediction", "combined": {"n": 0, "value": 0.0, "sigma": 0.0}, "bounds": {}, "pick": 2, "current_pick": 1,
			"reply": "你在 1917 年寫了 1.75，量之前又改了。所以你改變想法，不只這一次。"},
		{"choice": 4, "case": "conceded", "combined": {"n": 3, "value": 1.90, "sigma": 0.09}, "bounds": {"lo": 1.20, "hi": 2.10}, "pick": 2,
			"reply": "那就寫下來。沒有改變，也是一筆紀錄。"},
	]
	for case in cases:
		story.reset()
		var run := _make_run(case.combined, case.bounds)
		story.runs.append(run)
		story.bet_1917 = {"pick": case.pick, "sure": 1}
		story.bet = {"pick": int(case.get("current_pick", case.pick)), "sure": 1}
		# A fresh room each time: an ended epilogue would pass the ENDING check by itself.
		var chapter = await _new_epilogue()
		chapter._pending = "final_reason"
		chapter._dialogue_done({"final_reason": case.choice})
		var seq: Array = chapter.ui._seq
		var expected: String = case.reply
		check(seq.size() == (1 if expected == "" else 2), "%s has its reply before the close lines" % case.case)
		if expected != "":
			check(str(seq[0].get("t", "")) == expected, "%s final answer receives its intended Ashby line" % case.case)
		else:
			check(seq.size() > 0 and str(seq[0].get("t", "")) == "11 月 6 日，倫敦開會。", "conceded with pick 1 has no Ashby reply")
		check(str(seq[seq.size() - 1].get("t", "")) == "11 月 6 日，倫敦開會。", "%s includes the epilogue close" % case.case)
		_finish(chapter)
		await _finish_tableau(chapter, case.case == "conceded")
		check(str(story.runs.back().get("final_reason_text", "")) == str(CONTENT.final_reason()[0].choices[case.choice]), "%s stores final_reason_text" % case.case)
		var deadline := create_timer(8.0, false)
		while chapter.beat != chapter.Beat.ENDING and deadline.time_left > 0.0:
			await process_frame
		check(chapter.beat == chapter.Beat.ENDING, "%s ends the epilogue" % case.case)
		while chapter._busy:
			await process_frame
		chapter.free()
		await process_frame


## Cases 8–10 of the fact check are the five shapes the ledger can take; each one is
## played in the real weight dialogue, together with its astrographic reply.
func _test_verdict_ledger() -> void:
	var run := _make_run({"n": 1}, {})
	var baseline := CONTENT.ledger(run, {}, {})
	check(baseline.size() == 1, "old run has no ledger recall")
	run.merge({"verdict": 2, "verdict_truth": 3, "verdict_class": "overclaim"}, true)
	var over := CONTENT.ledger(run, {}, {})
	check(over.size() == 2 and over[0].t.contains("支持 1.75"), "overclaim recalls verdict before case")
	run.merge({"verdict": 3, "verdict_truth": 1, "verdict_class": "underclaim"}, true)
	var under := CONTENT.ledger(run, {}, {})
	check(under.size() == 2 and under[0].t.contains("只容得下 0.87") and under[0].t.contains("排除"), "underclaim recalls truth before case")
	run.erase("verdict_truth")
	check(CONTENT.ledger(run, {}, {}) == baseline, "old underclaim run without truth keeps ledger playable")
	run["verdict_class"] = "consistent"
	check(CONTENT.ledger(run, {}, {}) == baseline, "consistent verdict leaves ledger unchanged")


func _test_ledger_cases(story: Node) -> void:
	var chapter = await _new_epilogue()
	_finish(chapter)
	check(chapter.beat == chapter.Beat.LETTER, "the opening hands the room to the player")
	var cases := [
		{"run": _make_run({"n": 3, "value": 1.90, "sigma": 0.09}, {"lo": 1.20, "hi": 2.10}), "case": "conceded"},
		{"run": _make_run({"n": 2, "value": 0.70, "sigma": 0.12}, {"lo": 0.40, "hi": 1.50}), "case": "own_low"},
		{"run": _make_run({"n": 2, "value": 1.30, "sigma": 0.30}, {"lo": 0.60, "hi": 1.90}), "case": "inconclusive"},
		{"run": _make_run({"n": 0, "value": 0.0, "sigma": 0.0}, {}), "case": "no_value"},
		{"run": _make_run({"n": 2, "value": 0.0, "sigma": 0.13}, {"lo": -0.26, "hi": 0.26}), "case": "zero_only"},
		{"run": _make_run({"n": 2, "value": 0.45, "sigma": 0.18}, {"lo": 0.09, "hi": 0.81}), "case": "inconclusive"},
	]
	check(CONTENT.ledger_case(_make_run({"n": 2}, {"lo": 0.0, "hi": 0.86})) == "zero_only", "0.86 excludes 0.87")
	check(CONTENT.ledger_case(_make_run({"n": 2}, {"lo": 0.0, "hi": 0.87})) == "own_low", "0.87 includes 0.87")
	check(CONTENT.ledger_case(_make_run({"n": 2}, {"lo": -0.5, "hi": -0.1})) == "inconclusive", "an interval below zero excludes zero")
	for i in cases.size():
		var run: Dictionary = cases[i].run
		check(CONTENT.ledger_case(run) == cases[i].case, "ledger_case names the %s shape" % cases[i].case)
		story.runs.clear()
		story.runs.append(run)
		story.bet_1917 = {"pick": 0, "sure": 2}
		story.bet = {"pick": 2, "sure": 1}
		chapter._pending = "weight"
		var weight_choice := i % 4
		chapter._dialogue_done({"astro_weight": weight_choice})
		check(chapter.ui.dialog_active(), "%s plays Ashby's reply in the real dialogue" % cases[i].case)
		var text := _text(chapter)
		if i == 0:
			check(not text.contains("搆不上") and text.contains("平均只是把分歧藏起來"), "equal weight explains the disagreement")
		check(text.contains(CONTENT.weight_reply(weight_choice)[0].t), "astro_weight %d gets its authored reply" % weight_choice)
		check(text.contains(CONTENT._case_line(run)), "%s shows Ashby's ledger line" % cases[i].case)
		if cases[i].case == "zero_only":
			check(text.contains("你的底片連我的 0.87 都容不下，只剩下零。光一點都不彎？我不信——我寧可先懷疑儀器。何況 Sobral 的小鏡頭也不站在零那邊。") and not text.contains("你的底片站在我的 0.87 這邊"), "zero-only dialogue uses its own ledger line")
		check(text.contains("1917 年的帳本") and text.contains("Ashby 先生寫的：0.87")
			and text.contains("1919 年你改成"), "the 1917 ledger page carries the changed pick")
		_finish(chapter)
	chapter.free()
	await process_frame


func _test_full_flow(story: Node) -> void:
	var run := _make_run({"n": 3, "value": 1.90, "sigma": 0.09}, {"lo": 1.20, "hi": 2.10})
	story.runs.append(run)
	story.bet_1917 = {"pick": 1, "sure": 0}
	story.bet = {"pick": 1, "sure": 0}
	story.mercury_suspect = 3
	story.ending_plate = _plate()
	story.ending_plate_caption = "第 7 號底片"
	# main.gd sets this before the scene change; the epilogue is the first run only.
	story.epilogue_done = true
	var chapter = await _new_epilogue()
	_finish(chapter)
	check(chapter.beat == chapter.Beat.LETTER, "the opening releases the letter beat")
	check(chapter.ui.pause_objectives.text.contains("劍橋・1919 年 10 月")
		and chapter.ui.objectives.text == "讀桌上 Dyson 的信。", "the paper HUD names the letter and the pause panel keeps the chapter heading")
	var letter_prop: MeshInstance3D = chapter.world.letter_prop
	var letter_bounds: AABB = letter_prop.global_transform * letter_prop.get_aabb()
	check(letter_bounds.position.y >= 0.83 - 0.00001, "letter rests above the tabletop")
	# The normal southern approach must reach the letter, not the 1917 copyist's desk volume.
	chapter.player.velocity = Vector3.ZERO
	chapter.player.global_position = chapter.world.targets.letter + Vector3(0, -0.86, 0.85)
	chapter.player.look_at_point(chapter.world.targets.letter)
	for i in 5:
		await process_frame
	var aimed = chapter.player.aimed_interactable()
	check(aimed != null and str(aimed.get_meta("interact_id", "")) == "letter",
		"the letter is aimable from the southern approach")
	chapter._interact("letter")
	check(chapter.ui.dialog_active(), "the letter opens as real dialogue")
	var letter := _text(chapter)
	check(letter.contains("Dyson 的信（推測重建，非原文）") and letter.contains("1.98″") and letter.contains("0.93″"),
		"the letter states its reconstruction and the recorded numbers")
	_finish(chapter)
	check(chapter.chart.visible, "the letter hands to the chart overlay")
	check(chapter.chart.rows.size() == 1 and str(chapter.chart.rows[0].label) == "你的底片（示意模擬）",
		"the chart starts with the player's own row")
	var pages := chapter.chart.find_child("SobralInstruments", true, false) as TabContainer
	check(pages != null and not pages.visible, "Sobral tabs are hidden before either record is copied")
	chapter.chart.button.pressed.emit()
	check(chapter.chart.step == 1 and chapter.chart.rows.size() == 2, "press 1 copies the 4-inch row")
	var four: Dictionary = chapter.chart.rows[1]
	check(str(four.label) == "Sobral 4 吋" and is_equal_approx(float(four.value), 1.98) and is_equal_approx(float(four.sigma), 0.18),
		"the 4-inch row carries 1.98 with a 0.18 standard deviation")
	check(pages != null and pages.visible and pages.current_tab == 0 and pages.is_tab_hidden(1),
		"the first copy opens only the 4-inch record")
	check(chapter.chart.button.text == "抄上 Sobral 天體照相儀", "press 1 advances the button")
	chapter.chart.button.pressed.emit()
	check(chapter.chart.step == 2 and chapter.chart.rows.size() == 3, "press 2 copies the astrographic row")
	var astro: Dictionary = chapter.chart.rows[2]
	check(str(astro.label) == "Sobral 天體照相儀" and is_equal_approx(float(astro.value), 0.93)
		and bool(astro.get("weak", false)) and bool(astro.get("no_bar", false)),
		"the astrographic row keeps 0.93, marked weak with no bar")
	check(pages != null and pages.current_tab == 1 and not pages.is_tab_hidden(1)
		and pages.get_tab_title(0) == four.label and pages.get_tab_title(1) == astro.label,
		"the second copy opens the astrographic record and both tabs match their chart rows")
	if pages != null:
		pages.get_tab_bar().current_tab = 0
		check(pages.get_current_tab_control().visible and not pages.get_tab_control(1).visible,
			"returning to the 4-inch tab shows only its record")
	check(chapter.chart.button.text == "抄好了", "press 2 advances the button to 抄好了")
	await process_frame
	await process_frame
	var drawn: Dictionary = chapter.chart.chart.drawn()
	check(drawn.markers.size() == 3 and drawn.markers[2] == "hollow",
		"the chart paints the astrographic row as a hollow marker")
	check(drawn.bars == ["bar", "bar", "none"], "the chart paints no error bar for the astrographic row")
	chapter.chart.button.pressed.emit()
	check(chapter.chart.visible and chapter.chart.step == 3 and chapter.chart.question.visible,
		"press 3 asks the Sobral reading with the chart still open")
	check(pages != null and pages.current_tab == 0, "the interval question opens the 4-inch record")
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		_check_interval_pixels(chapter.chart.chart, root.get_texture().get_image(), "interval question")
	if pages != null:
		pages.get_tab_bar().current_tab = 1
		check(chapter.chart.step == 3 and chapter.chart.read_answer == -1,
			"browsing during the reading does not submit an answer")
		pages.get_tab_bar().current_tab = 0
	chapter.chart.choices[1].pressed.emit()
	check(pages != null and pages.current_tab == 1, "reading feedback opens the record named in the weighting question")
	check(chapter.chart.button.text == "好" and chapter.chart.button.visible,
		"the reading answer offers the 好 press")
	chapter.chart.button.pressed.emit()
	check(not chapter.chart.visible and chapter.ui.dialog_active(), "好 closes the chart into the weight question")
	check(chapter._pending == "weight", "the weight question is the authored beat after the chart")
	check(int(story.runs.back().get("sobral_read", -1)) == 1, "the Sobral reading is stored on the run")
	check(chapter.player.camera.global_position.distance_to(chapter.world.lamp.global_position) > 1.5, "weight dialogue is clear of the lamp")
	_finish(chapter, {"astro_weight": 1})
	check(chapter.beat == chapter.Beat.ORRERY, "the ledger hands the room to the orrery")
	check(chapter.ui.objectives.text.contains("太陽系儀還在架上"), "the objective names the orrery")
	chapter._interact("orrery")
	check(root.get_camera_3d().name == "OrreryCloseup", "orrery dialogue uses the close-up")
	var orrery := _text(chapter)
	check(orrery.contains("你在 1917 年最懷疑的是") and orrery.contains("引力隨距離減弱的規則"),
		"the orrery repeats the 1917 suspect")
	check(orrery.contains("1915 年 11 月") and orrery.contains("43 角秒"), "the orrery pays off Mercury")
	var prior := orrery.find("1915 年 11 月")
	var alternatives := orrery.find("我們找過的那些說法")
	var light := orrery.find("可是光彎多少")
	check(prior >= 0 and alternatives > prior and light > alternatives, "alternatives connect Mercury to the light prediction")
	while chapter._pending in ["orrery_talk", "click_reply"]:
		check(root.get_camera_3d().name == "OrreryCloseup", "orrery and click reply keep the close-up")
		if chapter.ui._seq[chapter.ui._seq_i].has("choices"):
			chapter.ui._choose(1)
		else:
			chapter.ui._advance()
	check(root.get_camera_3d() == chapter.player.camera and chapter.find_child("OrreryCloseup", true, false) == null, "final reason restores the player camera")
	_finish(chapter, {"final_reason": 2})
	await _finish_tableau(chapter, true)
	var back: Dictionary = story.runs.back()
	check(int(back.get("astro_weight", -1)) == 1, "the astrographic weighting is stored on the run")
	check(int(back.get("click", -1)) == 1, "the orrery answer is stored on the run")
	check(int(back.get("final_reason", -1)) == 2, "the notebook answer is stored on the run")
	check(str(back.get("final_reason_text", "")) == "兩地一起", "the notebook answer keeps its text")
	check(int(back.get("bet_oct", -1)) == 0, "the October ledger pick is stored on the run")
	var deadline := create_timer(8.0, false)
	while not chapter.ui.ending_panel.visible and deadline.time_left > 0.0:
		await process_frame
	check(chapter.beat == chapter.Beat.ENDING and chapter.ui.ending_panel.visible,
		"the close fades to the ending inside the epilogue")
	var review_text: String = chapter.ui.ending_review.text
	check(review_text.contains("筆記本最後一句：兩地一起。"), "the ending shows the notebook answer")
	check(review_text.contains("1919 年 10 月你寫的：零。"), "the ending shows the October ledger line")
	check(review_text.contains("Sobral 天體照相儀那組：先放一邊，寫明了原因"), "the ending shows the astrographic weighting")
	check(chapter.ui.ending_history.text.contains("1979 年，有人重新量了 Sobral 的底片"),
		"the history carries the 1979 remeasurement in this route too")
	check(chapter.ui.ending_plate.texture != null and chapter.ui.ending_plate_caption.text == "第 7 號底片",
		"the ending shows the plate carried across the scene change")
	_check_second_run(story)
	await _check_replay(chapter, story, 4242)
	chapter.free()
	await process_frame


## A replay keeps epilogue_done, so the lamp-out in 1919 goes straight to _show_ending,
## and the ending compares the two runs.
## Read the outer wings, away from the thicker inner bar and the end ticks.
func _check_interval_pixels(plot: Control, image: Image, state: String) -> void:
	var pixel_scale := Vector2(image.get_size()) / root.get_visible_rect().size
	var bounds: Array = plot.drawn().row_bounds
	for i in plot.rows.size():
		var row: Dictionary = plot.rows[i]
		if row.get("no_bar", false):
			continue
		var y: float = bounds[i].marker.get_center().y
		var outer: Vector2 = plot.two_sigma_span(row.value, row.sigma)
		var wings := Vector2(
			lerpf(outer.x, row.value - row.sigma, 0.5),
			lerpf(outer.y, row.value + row.sigma, 0.5))
		for value in [wings.x, wings.y]:
			var local := Vector2(plot._x(value, plot.size.x), y)
			var pixel := Vector2i((plot.get_global_rect().position + local) * pixel_scale)
			# A vertical prediction line can cross the sampled wing.
			var painted := 0
			for dx in [-4, 4]:
				for dy in range(-1, 2):
					var red := image.get_pixel(pixel.x + dx, pixel.y + dy).r
					if red > 0.24 and red < 0.53:
						painted += 1
						break
			check(painted > 0, "%s: %s thin interval at %.3f″" % [state, row.label, value])


func _check_second_run(story: Node) -> void:
	story.departure_done = true
	story.epilogue_done = false
	var probe = load("res://scripts/main.gd").new()
	probe._came_from_departure = true
	check(probe._epilogue_due(), "a first completed run is epilogue-due")
	story.epilogue_done = true
	check(not probe._epilogue_due(), "a replay is not epilogue-due")
	probe.free()
	var second := _make_run({"n": 2, "value": 1.70, "sigma": 0.20}, {"lo": 1.10, "hi": 2.30})
	story.runs.append(second)
	var ending: Dictionary = ENDING.build(second, ENDING.story_view(story))
	check(str(ending.body).contains("本子上的兩次試驗"), "the second run's ending compares it with the first")


## The same-sky replay button on that ending loads main.tscn with the run's seed.
func _check_replay(chapter, story: Node, seed_value: int) -> void:
	chapter.ui.ending_replay.pressed.emit()
	var existing = load("res://scripts/main.gd")
	check(existing.replay_pending and existing.next_seed == seed_value and existing.replay_same_sky,
		"the same-sky replay hands the seed and the sky to main")
	var deadline := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var scene: Node = current_scene
		if is_instance_valid(scene) and scene.get_script() != null and scene.get_script().resource_path == "res://scripts/main.gd":
			break
	if is_instance_valid(current_scene) and current_scene.get_script() != null and current_scene.get_script().resource_path == "res://scripts/main.gd":
		current_scene.set_process(false)
		check(current_scene._is_replay and current_scene.sim.run_seed == seed_value,
			"the replay lands in 1919 with the same seed")
		check(not load("res://scripts/main.gd").replay_pending, "main consumes the replay hand-off")
	else:
		failures += 1
		print("FAIL: same-sky replay did not load main.tscn")
	# Leave the replayed scene without running its start.
	if is_instance_valid(current_scene):
		current_scene.set_process(false)


## The plain reply rules, away from any scene: the empty path and both pages of the
## notebook against the ledger.
func _test_final_reply_rules() -> void:
	var run := _make_run({"n": 3, "value": 1.90, "sigma": 0.09}, {"lo": 1.20, "hi": 2.10})
	run["bet_oct"] = 1
	var changed := CONTENT.final_reply(4, run, {"pick": 2, "sure": 1}, {"pick": 2, "sure": 1})
	check(changed.size() == 1 and str(changed[0].t) == "帳上你改了，這裡寫沒有。兩句都留著，讓後人來問你。",
		"a changed ledger against an unchanged notebook keeps both pages")
	var unchanged := CONTENT.final_reply(4, run, {"pick": 2, "sure": 1}, {"pick": 1, "sure": 1})
	check(unchanged.size() == 1 and str(unchanged[0].t) == "那就寫下來。沒有改變，也是一筆紀錄。",
		"an unchanged ledger keeps the old line")
	var left := CONTENT.final_reply(1, run, {"pick": 2, "sure": 1}, {"pick": 2, "sure": 1})
	check(left.size() == 1 and str(left[0].t).contains("今天這一行不是"),
		"1.75 in 1917 but not in October: Ashby does not say the number stayed")
	var kept_run := run.duplicate()
	kept_run["bet_oct"] = 2
	var kept := CONTENT.final_reply(1, kept_run, {"pick": 2, "sure": 1}, {"pick": 2, "sure": 1})
	check(kept.size() == 1 and str(kept[0].t).contains("你改變的不是數字"),
		"1.75 kept in October still gets the reason line")
	check(CONTENT.final_reply(-1, run, {}, {"pick": 2, "sure": 1}).is_empty(),
		"a cancelled notebook answer has no reply")
	var plain := CONTENT.final_reply(3, _make_run({}, {}), {"pick": 1, "sure": 1}, {"pick": 1, "sure": 1})
	check(plain.size() == 1 and str(plain[0].t) == "那就這麼寫。", "the empty path now gives one line")


## The Sobral reading: the chart asks it and every answer progresses; the truth is
## derived here from 1.98 and 0.18, not read from the overlay's constant.
func _test_sobral_reading(story: Node) -> void:
	var lo := 1.98 - 2.0 * 0.18
	var hi := 1.98 + 2.0 * 0.18
	var holds_087 := 0.87 >= lo and 0.87 <= hi
	var holds_175 := 1.75 >= lo and 1.75 <= hi
	var truth := 0 if holds_087 and holds_175 else (1 if holds_175 else (2 if holds_087 else 3))
	check(truth == 1 and is_equal_approx(lo, 1.62) and is_equal_approx(hi, 2.34),
		"1.98 ± 2×0.18″ spans 1.62–2.34″ and holds 1.75 only")
	var concluded := _make_run({"n": 3, "value": 1.90, "sigma": 0.09}, {"lo": 1.20, "hi": 2.10})
	check(CONTENT.ledger_case(concluded) == "conceded", "the reading case starts from a conceded ledger")
	var chapter = await _new_epilogue()
	_finish(chapter)
	story.runs.clear()
	story.runs.append(concluded)
	chapter.chart.open(concluded)
	await process_frame
	chapter.chart.button.pressed.emit()
	chapter.chart.button.pressed.emit()
	check(chapter.chart.step == 2, "both Sobral rows are copied before the reading")
	chapter.chart.button.pressed.emit()
	check(chapter.chart.step == 3 and chapter.chart.visible, "抄好了 asks the reading instead of completing")
	check(chapter._pending != "weight", "抄好了 does not start the weight question")
	check(chapter.chart.question.visible and chapter.chart.choices.size() == 4,
		"the reading offers four answers on the open chart")
	chapter.chart.input_blocked = true
	chapter.chart.button.pressed.emit()
	chapter.chart.choices[0].pressed.emit()
	check(chapter.chart.step == 3 and chapter.chart.read_answer == -1,
		"input_blocked stops both the button and the answers")
	chapter.chart.input_blocked = false
	for answer in 4:
		story.runs.back().erase("sobral_read")
		chapter.chart.open(concluded)
		await process_frame
		chapter.chart.button.pressed.emit()
		chapter.chart.button.pressed.emit()
		chapter.chart.button.pressed.emit()
		check(chapter.chart.read_answer == -1, "a fresh chart has no reading yet")
		chapter.chart.choices[answer].pressed.emit()
		check(chapter.chart.read_answer == answer, "answer %d is kept on the chart" % answer)
		var expected := MainContent.interval_feedback(answer, truth)
		check(chapter.chart.question.text.begins_with(expected), "answer %d shows its feedback line" % answer)
		if answer != truth:
			check(chapter.chart.question.text.begins_with("再看一次"),
				"a wrong answer %d gets the corrected line" % answer)
		check(chapter.chart.question.text.contains("兩套儀器、隔一個大西洋"),
			"a conceded run pairs the reading with the player's plates")
		check(chapter.chart.button.text == "好" and chapter.chart.button.visible,
			"answer %d offers the 好 press" % answer)
		chapter.chart.button.pressed.emit()
		check(not chapter.chart.visible, "answer %d closes the chart through 好" % answer)
		check(int(story.runs.back().get("sobral_read", -1)) == answer,
			"answer %d is stored in sobral_read" % answer)
		# The weight and ledger dialogue that follows blocks the overlay; finish it so
		# the next answer opens the chart the way the letter does.
		_finish(chapter)
	var quiet := _make_run({"n": 2, "value": 0.70, "sigma": 0.12}, {"lo": 0.40, "hi": 1.50})
	story.runs.back().erase("sobral_read")
	chapter.chart.open(quiet)
	await process_frame
	chapter.chart.button.pressed.emit()
	chapter.chart.button.pressed.emit()
	chapter.chart.button.pressed.emit()
	chapter.chart.choices[truth].pressed.emit()
	check(not chapter.chart.question.text.contains("兩套儀器"),
		"the Atlantic line appears only for a conceded ledger")
	chapter.free()
	await process_frame


## The player's own October line: changed, unchanged and no earlier bet each get
## their reply, and the run carries the pick into the ending.
func _test_october_bet(story: Node) -> void:
	var chapter = await _new_epilogue()
	_finish(chapter)
	var run := _make_run({"n": 3, "value": 1.90, "sigma": 0.09}, {"lo": 1.20, "hi": 2.10})
	story.runs.clear()
	story.runs.append(run)
	story.bet = {"pick": 2, "sure": 1}
	chapter._pending = "click_reply"
	chapter._dialogue_done({})
	check(chapter._pending == "october_bet", "the orrery reply hands the player the ledger")
	var opening := _text(chapter)
	check(opening.contains("帳本翻到新的一行") and opening.contains("1919 年 10 月，你寫："),
		"the ledger opens on a new line for the player")
	check(str(chapter.ui._seq[0].get("key", "")) == "bet_oct", "the new ledger line carries bet_oct")
	chapter._dialogue_done({"bet_oct": 2})
	check(int(story.runs.back().get("bet_oct", -1)) == 2, "the October pick is stored on the run")
	check(_text(chapter).contains("沒改。那也寫下來——連日期一起。"), "an unchanged ledger gets its line")
	check(chapter._pending == "final_reason", "the October page hands on to the notebook question")
	check(str(chapter.ui._seq[chapter.ui._seq.size() - 1].get("key", "")) == "final_reason",
		"the notebook question still follows the October page")
	chapter._pending = "october_bet"
	chapter._dialogue_done({"bet_oct": 1})
	check(int(story.runs.back().get("bet_oct", -1)) == 1, "a changed October pick replaces the stored one")
	check(_text(chapter).contains("改了。寫下來，比記在心裡好。"), "a changed ledger gets its line")
	story.bet = {}
	chapter._pending = "october_bet"
	chapter._dialogue_done({"bet_oct": 3})
	check(int(story.runs.back().get("bet_oct", -1)) == 3, "the October pick is stored without an earlier bet")
	var empty_text := _text(chapter)
	check(empty_text.contains("寫下來，比記在心裡好。") and not empty_text.contains("改了。"),
		"no earlier bet gets the plain line")
	var ending: Dictionary = ENDING.build(run, ENDING.story_view(story))
	check(str(ending.review).contains("1919 年 10 月你寫的：說不準。"), "the ending shows the October line")
	run.erase("bet_oct")
	ending = ENDING.build(run, ENDING.story_view(story))
	check(not str(ending.review).contains("1919 年 10 月你寫的"), "a run without bet_oct has no ending line")
	chapter.free()
	await process_frame


## Mercury comes back in the almanac: the 1917 mark is repeated, both answers reach
## the orrery's click question, and the follow-up belongs to 對不上.
func _test_mercury(story: Node) -> void:
	var marked := _seq_text(CONTENT.orrery_talk("", 0))
	check(marked.contains("兩年前你在這一行旁邊寫的是：對得上。"), "mercury mark 0 repeats the 1917 note")
	check(_seq_text(CONTENT.orrery_talk("", 1)).contains("兩年前你在這一行旁邊寫的是：對不上。"),
		"mercury mark 1 repeats the 1917 note")
	check(not _seq_text(CONTENT.orrery_talk("", -1)).contains("兩年前你在這一行旁邊寫的是"),
		"mercury mark -1 adds no line")
	var talk := CONTENT.orrery_talk("", -1)
	check(str(talk[0].get("key", "")) == "mercury_1919", "the almanac note opens the orrery talk")
	check(str(talk[0].get("t", "")).contains("43 角秒") and str(talk[talk.size() - 1].get("key", "")) == "click",
		"both mercury answers lead to the click question")
	var chapter = await _new_epilogue()
	_finish(chapter)
	var run := _make_run({"n": 3, "value": 1.90, "sigma": 0.09}, {"lo": 1.20, "hi": 2.10})
	story.runs.clear()
	story.runs.append(run)
	story.mercury_suspect = 3
	story.orrery = {"mercury": 1}
	chapter._interact("orrery")
	check(str(chapter.ui._seq[chapter.ui._seq_i].get("key", "")) == "mercury_1919",
		"the orrery opens on the almanac note")
	check(_text(chapter).contains("兩年前你在這一行旁邊寫的是：對不上。"), "the orrery repeats the stored mark")
	chapter.ui._choose(1)
	check(_text(chapter).contains("再看一眼：年鑑上剩下的是 43 角秒，他算出來的也是。"),
		"對不上 reaches its follow-up line")
	var guard := 20
	while chapter._pending in ["orrery_talk", "click_reply"] and guard > 0:
		guard -= 1
		if chapter.ui._seq[chapter.ui._seq_i].has("choices"):
			chapter.ui._choose(1)
		else:
			chapter.ui._advance()
	check(int(story.runs.back().get("click", -1)) == 1, "the click answer is stored after the almanac note")
	chapter.free()
	await process_frame


func _seq_text(seq: Array) -> String:
	var out := ""
	for line in seq:
		out += str(line.get("s", "")) + "：" + str(line.get("t", "")) + "\n"
	return out


## The overlay's one button is focusable and answers the gamepad's accept.
func _test_gamepad(story: Node) -> void:
	story.runs.append(_make_run({"n": 3, "value": 1.90, "sigma": 0.09}, {"lo": 1.20, "hi": 2.10}))
	var chapter = await _new_epilogue()
	_finish(chapter)
	chapter.chart.open(story.runs.back())
	await process_frame
	check(chapter.chart.button.has_focus(), "the overlay lands focus on its button")
	var old_scale := Settings.text_scale
	Settings.text_scale = 1.2
	Settings.refresh_fonts(self)
	chapter.chart.refresh_fonts()
	await process_frame
	await process_frame
	check(chapter.chart.chart.drawn().label_px == Settings.fs(14),
		"the overlay chart follows the UI text scale")
	Settings.text_scale = old_scale
	Settings.refresh_fonts(self)
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	root.push_input(event)
	await process_frame
	event.pressed = false
	root.push_input(event)
	await process_frame
	await process_frame
	check(chapter.chart.step == 1, "the gamepad's accept copies the first Sobral row")
	chapter.free()
	await process_frame
