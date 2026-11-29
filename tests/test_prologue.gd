extends SceneTree
## Headless checks for the Cambridge prologue's matching, decisions, and persistence.
## Run: godot --headless --path . --script res://tests/test_prologue.gd

const Overlay = preload("res://scripts/cambridge/overlay_viewer.gd")
const MathModel = preload("res://scripts/cambridge/overlay_math.gd")
const ReportSheet = preload("res://scripts/cambridge/report_sheet.gd")
const PlanBoard = preload("res://scripts/cambridge/plan_board.gd")
const C17 = preload("res://scripts/cambridge/content_1917.gd")
const OriginalTeaching = preload("res://tests/fixtures/cambridge_teaching_original.gd")
const UI = preload("res://scripts/ui.gd")
const Judgment = preload("res://scripts/judgment.gd")
const Room = preload("res://scripts/cambridge/room_builder.gd")

var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", message)


func option_ids(options: Array) -> Array[String]:
	var ids: Array[String] = []
	for option in options:
		ids.append(str(option.get("id", "")))
	return ids


func contains_all(values: Array, expected: Array) -> bool:
	for value in expected:
		if not values.has(value):
			return false
	return true


func _labels_with(node: Node, text: String) -> int:
	var found := 0
	for label in node.find_children("*", "Label", true, false):
		if str(label.text).contains(text):
			found += 1
	return found


func _test_overlay_math() -> void:
	var unflipped := MathModel.transformed_copy(false, 0.0, Vector2.ZERO)
	var flipped_partial := MathModel.transformed_copy(true, 0.0, Vector2.ZERO)
	var aligned := MathModel.transformed_copy(true, MathModel.SOURCE_TILT_DEG, Vector2.ZERO)
	check(MathModel.match_count(unflipped) == 0, "unflipped tracing has no star matches")
	var partial_count := MathModel.match_count(flipped_partial)
	check(partial_count > 0 and partial_count < 17, "flipped but unrotated tracing only partially matches (%d)" % partial_count)
	check(MathModel.match_count(aligned) == 17, "flipped and rotated tracing matches exactly 17 of 18 dots")
	check(MathModel.match_count(MathModel.transformed_copy(true, 17.0, Vector2.ZERO)) < 17, "wrong rotation prevents full matching")
	check(MathModel.match_count(MathModel.transformed_copy(true, MathModel.SOURCE_TILT_DEG, Vector2(0.10, -0.04))) < 17, "wrong translation prevents full matching")
	var stars := MathModel.star_points()
	check(MathModel.match_count([stars[0], stars[0]]) == 1, "matching is one-to-one when an input point is duplicated")
	check(MathModel.alignment(true, MathModel.SOURCE_TILT_DEG, Vector2.ZERO), "exact flip and rotation align")
	check(MathModel.alignment(true, MathModel.SOURCE_TILT_DEG + 0.59, Vector2.ZERO), "rotation error below 0.6 degrees remains eligible")
	check(not MathModel.alignment(true, MathModel.SOURCE_TILT_DEG + 0.6, Vector2.ZERO), "rotation error at the 0.6 degree boundary is rejected")
	check(not MathModel.alignment(true, MathModel.SOURCE_TILT_DEG - 0.6, Vector2.ZERO), "negative rotation error at the 0.6 degree boundary is rejected")
	check(MathModel.alignment(true, MathModel.SOURCE_TILT_DEG, Vector2(0.001, 0.0)), "small translation remains within alignment tolerance")
	check(not MathModel.alignment(true, MathModel.SOURCE_TILT_DEG, Vector2(0.026, 0.0)), "translation beyond 0.025 is rejected")
	check(not MathModel.alignment(false, MathModel.SOURCE_TILT_DEG, Vector2.ZERO), "alignment requires the tracing to be flipped")


func _test_report_gating() -> void:
	var rows := C17.report_rows()
	check(rows.size() == 4, "report contract provides four rows")
	var cause_row: Dictionary = rows[0]
	var original_row: Dictionary = rows[1]
	var residual_row: Dictionary = rows[2]
	var kit_row: Dictionary = rows[3]
	for mirrored in [false, true]:
		for tilted in [false, true]:
			for residual in [false, true]:
				for kit_checked in [false, true]:
					var state := {
						"label_mirrored": mirrored,
						"arrow_tilted": tilted,
						"residual": residual,
						"kit_checked": kit_checked,
					}
					var cause := option_ids(ReportSheet.available_options(cause_row, state))
					var expected_cause := ["unknown", "accuse"]
					if mirrored:
						expected_cause.append("mirror")
					if tilted:
						expected_cause.append("tilt")
					if mirrored and tilted:
						expected_cause.append("both")
					check(cause.size() == expected_cause.size() and contains_all(cause, expected_cause), "cause choices match clue combination m=%s t=%s" % [mirrored, tilted])
					check(option_ids(ReportSheet.available_options(original_row, state)) == ["keep", "redraw"], "original-image choices are always available")
					var residual_options := ReportSheet.available_options(residual_row, state)
					check(residual_options.size() == (3 if residual else 0), "residual choices are gated by residual clue=%s" % residual)
					var kit_options := ReportSheet.available_options(kit_row, state)
					check(kit_options.size() == (1 if kit_checked else 0), "Kit credit is gated by independent check=%s" % kit_checked)
	check(ReportSheet.available_options(residual_row, {"residual_found": true}).size() == 3, "residual_found state alias unlocks residual choices")


func _test_plan_rules() -> void:
	var cards := C17.plan_cards()
	var non_bias := ["comparison", "far_stars", "rules_first", "two_sites", "conditions", "go_anyway"]
	var valid_three := 0
	var valid_four := 0
	for mask in range(1 << non_bias.size()):
		var ids: Array = []
		for bit in non_bias.size():
			if mask & (1 << bit):
				ids.append(non_bias[bit])
		if ids.size() == 3:
			valid_three += 1
			check(PlanBoard.can_finish(ids, cards), "all three-card non-bias plan combinations are valid")
		elif ids.size() == 4:
			valid_four += 1
			check(PlanBoard.can_finish(ids, cards), "all four-card non-bias plan combinations are valid")
	check(valid_three == 20 and valid_four == 15, "enumerated all 20 three-card and 15 four-card non-bias plans")
	check(not PlanBoard.can_finish(["comparison", "far_stars", "keep_agreeing"], cards), "discard bias card blocks finishing")
	check(not PlanBoard.can_finish(["comparison", "far_stars", "nearest_only"], cards), "prove bias card blocks finishing")
	check(not PlanBoard.can_finish(["comparison", "far_stars", "missing"], cards), "unknown card IDs are rejected")
	check(not PlanBoard.can_finish(["comparison", "comparison", "far_stars"], cards), "duplicate card IDs are rejected")
	check(not PlanBoard.can_finish(["comparison", "far_stars"], cards), "plans with fewer than three cards are rejected")
	check(not PlanBoard.can_finish(["comparison", "far_stars", "two_sites", "conditions", "go_anyway"], cards), "plans with more than four cards are rejected")


func _packed_dummy(name: String) -> PackedScene:
	var node := Node.new()
	node.name = name
	var packed := PackedScene.new()
	var error := packed.pack(node)
	node.free()
	check(error == OK, "packed dummy scene %s" % name)
	return packed


func _test_story_scene_persistence() -> void:
	await process_frame
	var story := root.get_node_or_null("Story")
	check(is_instance_valid(story), "Story autoload is ready before deferred tests")
	if not is_instance_valid(story):
		return
	story.from_prologue = true
	story.prologue_done = true
	story.clues = {"label_mirrored": true, "residual": true}
	story.report = {"cause": "mirror", "original": "keep", "residual": "unresolved", "kit_credited": false}
	story.plan = ["comparison", "far_stars", "rules_first"]
	story.kit_choice = 1
	story.trial_note = 2
	var first := _packed_dummy("PrologueDummyOne")
	var second := _packed_dummy("PrologueDummyTwo")
	check(change_scene_to_packed(first) == OK, "replace current scene with first dummy scene")
	await process_frame
	check(change_scene_to_packed(second) == OK, "replace first dummy scene with second dummy scene")
	await process_frame
	check(story.from_prologue and story.prologue_done, "Story flags survive scene replacement")
	check(story.clues.label_mirrored and story.clues.residual, "Story clues survive scene replacement")
	check(story.report.cause == "mirror" and story.report.residual == "unresolved", "Story report survives scene replacement")
	check(story.plan == ["comparison", "far_stars", "rules_first"] and story.kit_choice == 1 and story.trial_note == 2, "Story plan and choice survive scene replacement")


func _test_report_ui() -> void:
	var sheet = ReportSheet.new()
	var modal_layer := CanvasLayer.new()
	root.add_child(modal_layer)
	modal_layer.add_child(sheet)
	await process_frame
	check(not sheet.visible, "report sheet starts hidden")
	sheet.open({"label_mirrored": true, "arrow_tilted": true, "kit_checked": false})
	await process_frame
	check(sheet.selected.get("residual", "") == "not_found", "report defaults absent residual to not_found")
	check(not sheet.option_buttons.has("kit_credited/credited"), "Kit credit checkbox is unavailable before independent check")
	check(_labels_with(sheet, "還沒有人獨立複核") == 1, "unchecked Kit review says nobody has checked yet")
	var viewport_rect := Rect2(Vector2.ZERO, sheet.get_viewport_rect().size)
	for key in sheet.option_buttons:
		var option_button: Button = sheet.option_buttons[key]
		check(option_button.is_visible_in_tree() and viewport_rect.encloses(option_button.get_global_rect()), "visible report option %s is inside viewport (%s)" % [key, option_button.get_global_rect()])
	for button in [sheet.close_btn, sheet.submit_btn]:
		check(button.is_visible_in_tree() and viewport_rect.encloses(button.get_global_rect()), "report action button is inside viewport (%s)" % button.get_global_rect())
	var accuse: Button = sheet.option_buttons["cause/accuse"]
	accuse.button_pressed = true
	accuse.pressed.emit()
	check(accuse.text.begins_with("✓"), "selected report option has a visible check mark")
	var accuse_style := accuse.get_theme_stylebox("pressed") as StyleBoxFlat
	check(accuse_style != null and accuse_style.border_width_left >= 2, "selected report option has a strong paper border")
	var unknown: Button = sheet.option_buttons["cause/unknown"]
	unknown.button_pressed = true
	unknown.pressed.emit()
	check(unknown.text.begins_with("✓") and not accuse.text.begins_with("✓"), "report mark follows the active choice when selection changes")
	accuse.button_pressed = true
	accuse.pressed.emit()
	var emissions: Array = []
	sheet.submitted.connect(func(report: Dictionary): emissions.append({"report": report, "hidden": not sheet.visible}))
	sheet.submit_btn.pressed.emit()
	check(emissions.size() == 1, "report submission signal emitted")
	if not emissions.is_empty():
		var emission: Dictionary = emissions[0]
		check(emission.hidden, "report sheet hides before emitting submission")
		check(emission.report.cause == "accuse" and emission.report.original == "keep", "report controls update the selected dictionary")
		check(emission.report.residual == "not_found" and emission.report.kit_credited == false, "report submit records missing residual and unchecked Kit credit")
	sheet.open({"label_mirrored": false, "arrow_tilted": false, "kit_checked": true})
	check(sheet.option_buttons.has("kit_credited/credited"), "Kit checkbox appears after independent check")
	check(sheet.option_buttons["kit_credited/credited"] is CheckBox, "independent credit uses a real checkbox control")
	check((sheet.option_buttons["kit_credited/credited"] as Button).button_pressed, "Kit checkbox reflects completed independent check")
	check(_labels_with(sheet, "還沒有人獨立複核") == 0, "an independent check replaces the empty-review note")
	sheet.queue_free()
	modal_layer.queue_free()
	await process_frame
	check(not is_instance_valid(sheet), "report sheet queue_free releases the control tree")
	check(not is_instance_valid(modal_layer), "report modal layer queue_free releases its children")


func _test_plan_ui() -> void:
	var board = PlanBoard.new()
	root.add_child(board)
	await process_frame
	check(not board.visible, "plan board starts hidden")
	board.open()
	check(board.card_buttons.size() == 8, "plan board presents all eight cards")
	var blocked_events: Array = []
	var finished_events: Array = []
	var reactions: Array = []
	board.blocked.connect(func(card: Dictionary): blocked_events.append(card))
	board.finished.connect(func(ids: Array): finished_events.append(ids))
	board.reaction.connect(func(seq: Array): reactions.append(seq))
	for id in ["comparison", "far_stars", "keep_agreeing"]:
		var button: Button = board.card_buttons[id]
		button.button_pressed = true
		button.pressed.emit()
	check(board.selected.size() == 3 and reactions.size() == 3, "selecting plan cards fills slots and emits reactions (selected=%d reactions=%d)" % [board.selected.size(), reactions.size()])
	var discard: Button = board.card_buttons["keep_agreeing"]
	var selected_style := discard.get_theme_stylebox("pressed") as StyleBoxFlat
	check(discard.text.begins_with("✓") and selected_style != null and selected_style.border_width_left >= 3, "selected plan card has a visible check mark and heavy border")
	var slot_one := board.find_child("PlanSlot1", true, false) as Label
	var slot_three := board.find_child("PlanSlot3", true, false) as Label
	check(slot_one != null and slot_one.text.contains("比對片") and slot_three != null and slot_three.text.contains("只留下"), "plan slots show selected card text in order")
	board.finish_btn.pressed.emit()
	check(blocked_events.size() == 1 and finished_events.is_empty(), "biased plan emits blocked and does not finish")
	check(board.selected.size() == 2 and not board.selected.has("keep_agreeing"), "blocked bias card leaves the plan")
	check(not discard.text.begins_with("✓") and not discard.button_pressed, "blocked bias card loses its selection mark and stays unticked when the board reopens")
	check(slot_three.text == "3. ——", "the slot freed by the bias card is cleared")
	check(board.finish_btn.disabled, "finish disables when the taken-back bias card leaves fewer than three cards")
	var helpful: Button = board.card_buttons["conditions"]
	helpful.button_pressed = true
	helpful.pressed.emit()
	check(helpful.text.begins_with("✓") and slot_three.text.contains("狀況"), "replacement plan card gains its mark and replaces the numbered slot text")
	board.finish_btn.pressed.emit()
	check(finished_events.size() == 1 and finished_events[0].size() == 3 and not finished_events[0].has("keep_agreeing"), "the same finish press after the block accepts the three remaining cards")
	board.queue_free()
	await process_frame
	check(not is_instance_valid(board), "plan board queue_free releases the control tree")
	# Both bias cards can be ticked at once; finishing takes both back and reports the first.
	var both = PlanBoard.new()
	root.add_child(both)
	await process_frame
	both.open()
	var both_blocked: Array = []
	both.blocked.connect(func(card: Dictionary): both_blocked.append(card))
	for id in ["comparison", "far_stars", "keep_agreeing", "nearest_only"]:
		var button: Button = both.card_buttons[id]
		button.button_pressed = true
		button.pressed.emit()
	both.finish_btn.pressed.emit()
	check(both_blocked.size() == 1 and both_blocked[0].get("id", "") == "keep_agreeing", "two ticked bias cards report the first one as blocked")
	check(both.selected == ["comparison", "far_stars"], "both ticked bias cards leave the plan (selected=%s)" % str(both.selected))
	check(both.finish_btn.disabled, "finish disables when two taken-back bias cards leave fewer than three cards")
	both.queue_free()
	await process_frame


func _send_tab(ui: CanvasLayer) -> void:
	await _send_key(KEY_TAB)


func _press_focused_plan_button() -> void:
	# Deliver the complete key stroke before advancing the shake.
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.physical_keycode = KEY_ENTER
		event.pressed = pressed
		root.push_input(event)


func _test_plan_limit(chapter) -> void:
	var saved_motion: bool = PlanBoard.Settings.reduced_motion
	for reduced in [false, true]:
		PlanBoard.Settings.reduced_motion = reduced
		chapter.plan_board.open()
		await process_frame
		for id in ["comparison", "far_stars", "rules_first", "two_sites"]:
			chapter.plan_board.card_buttons[id].grab_focus()
			await _send_key(KEY_ENTER)
			while chapter.ui.dialog_active():
				chapter.ui._advance()
		var selected: Array = chapter.plan_board.selected.duplicate()
		var fifth: Button = chapter.plan_board.card_buttons["conditions"]
		fifth.grab_focus()
		_press_focused_plan_button()
		var shook := not is_zero_approx(fifth.rotation)
		var settle := create_timer(0.35)
		while settle.time_left > 0.0:
			shook = shook or not is_zero_approx(fifth.rotation)
			await process_frame
		check(shook != reduced, "fifth card shakes only when reduced motion is off")
		check(is_zero_approx(fifth.rotation) and not fifth.disabled, "fifth card settles and remains usable")
		check(chapter.plan_board.selected == selected and not fifth.button_pressed, "fifth pick preserves the four selections and stays unpressed")
		check(chapter.ui.dialog_active() and chapter.ui.text_label.text.contains("板上只寫得下四件事——先拿掉一張。"), "fifth pick explains the limit through the real reaction dialogue")
		while chapter.ui.dialog_active():
			chapter.ui._advance()
		check(chapter.plan_board.visible, "dismissing the limit reaction returns to the board")
		chapter.plan_board.card_buttons["two_sites"].grab_focus()
		await _send_key(KEY_ENTER)
		fifth.grab_focus()
		await _send_key(KEY_ENTER)
		check(chapter.plan_board.selected.has("conditions") and chapter.plan_board.selected.size() == 4, "removing a card allows the rejected card to be selected")
		while chapter.ui.dialog_active():
			chapter.ui._advance()
	PlanBoard.Settings.reduced_motion = saved_motion


func _test_plan_limit_blocked_reopen(chapter) -> void:
	var saved_motion: bool = PlanBoard.Settings.reduced_motion
	PlanBoard.Settings.reduced_motion = false
	chapter.plan_board.open()
	await process_frame
	for id in ["comparison", "far_stars", "rules_first", "keep_agreeing"]:
		chapter.plan_board.card_buttons[id].grab_focus()
		await _send_key(KEY_ENTER)
		while chapter.ui.dialog_active():
			chapter.ui._advance()
	var fifth: Button = chapter.plan_board.card_buttons["conditions"]
	fifth.grab_focus()
	_press_focused_plan_button()
	check(fifth.disabled and not chapter.ui.dialog_active(), "blocked reopen race begins during the fifth-card shake")
	chapter.plan_board.finish_btn.grab_focus()
	_press_focused_plan_button()
	check(chapter.ui.dialog_active() and chapter._pending == "board_reaction" and not chapter.plan_board.visible, "biased Finish opens the blocked dialogue and hides the board during the shake")
	while chapter.ui.dialog_active():
		chapter.ui._advance()
	check(chapter.plan_board.visible and chapter.plan_board.selected.size() == 3 and fifth.disabled, "blocked dialogue reopens the three-card board before the fifth-card shake ends")
	await create_timer(0.35).timeout
	check(not chapter.ui.dialog_active() and not chapter.ui.text_label.text.contains("板上只寫得下四件事——先拿掉一張。"), "blocked reopen does not receive a stale fifth-card rejection")
	check(chapter.plan_board.visible and chapter.plan_board.selected.size() == 3 and not chapter.plan_board.selected.has("keep_agreeing"), "blocked reopen keeps the board visible with three unbiased cards")
	check(not fifth.disabled, "blocked reopen re-enables the fifth card after its shake")
	PlanBoard.Settings.reduced_motion = saved_motion


func _test_plan_limit_finish(chapter) -> void:
	var saved_motion: bool = PlanBoard.Settings.reduced_motion
	PlanBoard.Settings.reduced_motion = false
	var ids := ["comparison", "far_stars", "rules_first", "two_sites"]
	chapter.plan_board.open()
	await process_frame
	for id in ids:
		chapter.plan_board.card_buttons[id].grab_focus()
		await _send_key(KEY_ENTER)
		while chapter.ui.dialog_active():
			chapter.ui._advance()
	var fifth: Button = chapter.plan_board.card_buttons["conditions"]
	fifth.grab_focus()
	_press_focused_plan_button()
	check(fifth.disabled and not chapter.ui.dialog_active(), "finish race begins while the fifth-card shake is still running")
	chapter.plan_board.finish_btn.grab_focus()
	_press_focused_plan_button()
	check(chapter._pending == "plan_finish" and not chapter.plan_board.visible, "Finish closes the board during the fifth-card shake")
	await create_timer(0.35).timeout
	check(chapter.ui.dialog_active() and chapter._pending == "plan_finish" and chapter.ui._seq == C17.plan_finish(ids), "late fifth-card rejection preserves the active plan-finish dialogue")
	check(not chapter.ui.text_label.text.contains("板上只寫得下四件事——先拿掉一張。"), "late fifth-card rejection does not replace plan-finish text")
	# Advance the authored plan/trial dialogue; UI emits the real dialogue_done signal.
	var guard := 100
	while chapter._pending in ["plan_finish", "trial"] and guard > 0:
		guard -= 1
		if not chapter.ui._choice_buttons.is_empty():
			chapter.ui._choose(1)
		else:
			chapter.ui._advance()
	check(guard > 0, "the plan and trial dialogue finish")
	check(chapter.beat == chapter.Beat.TRIAL_TASK and chapter.player.can_move and chapter._free(), "trial dialogue releases movement for the cabinet task")
	check(chapter._trial_marker.visible and chapter.ui.objectives.text.contains("到櫃子取出畢宿星團"), "trial highlights the cabinet and shows its objective")
	check(root.get_node("Story").plan == ids, "finishing during the shake persists the four valid plan cards")
	check(not chapter.plan_board.visible, "the board stays hidden after plan-finish and trial dialogue")
	PlanBoard.Settings.reduced_motion = saved_motion


func _send_key(code: Key) -> void:
	var pressed := InputEventKey.new()
	pressed.keycode = code
	pressed.physical_keycode = code
	pressed.pressed = true
	Input.parse_input_event(pressed)
	await process_frame
	var released := InputEventKey.new()
	released.keycode = code
	released.physical_keycode = code
	released.pressed = false
	Input.parse_input_event(released)
	await process_frame



func _contains_in_order(hay: Array, needle: Array) -> bool:
	var i := 0
	for item in hay:
		if i < needle.size() and item == needle[i]:
			i += 1
	return i == needle.size()


func _teaching_route(ui, seq: Array, details: int, answers: Dictionary) -> Dictionary:
	var result := {"lines": [], "results": {}, "advances": 0, "done": false}
	var done := func(values):
		result.results = values.duplicate(true)
		result.done = true
	ui.dialogue_done.connect(done)
	ui.play(seq)
	while ui.dialog_active() and result.advances < 100:
		var entry: Dictionary = ui._seq[ui._seq_i]
		var optional: bool = entry.get("choices", []) == ["（點頭，記下重點）", "（聽他說完細節）"]
		if not optional:
			result.lines.append([entry.get("s", ""), entry.get("t", "")])
		result.advances += 1
		if entry.has("choices"):
			ui._choose(details if optional else int(answers.get(entry.get("key", ""), 0)))
		else:
			ui._advance()
	ui.dialogue_done.disconnect(done)
	return result


func _test_teaching_paths() -> void:
	var ui = UI.new()
	root.add_child(ui)
	await process_frame
	for name_ in ["dyson", "exam"]:
		var old: Array = OriginalTeaching.mentor_dyson({}, {}) if name_ == "dyson" else OriginalTeaching.eddington_exam({}, {})
		var current: Array = C17.mentor_dyson({}, {}) if name_ == "dyson" else C17.eddington_exam({}, {}) + C17.eddington_box()
		for answer in [0, 1, 2]:
			var answers := {"size": mini(answer, 1), "bridge": answer, "q1": answer, "q2": answer, "box": answer}
			var baseline := _teaching_route(ui, old, 0, answers)
			var short := _teaching_route(ui, current, 0, answers)
			var detail := _teaching_route(ui, current, 1, answers)
			var reverted := _teaching_route(ui, current, 0, answers)
			check(baseline.done and short.done and detail.done, name_ + " paths complete the dialogue")
			var unchanged: Array = baseline.lines.filter(func(line): return not (str(line[1]).contains("可是箱子要是在太空裡被一直往上拉") or str(line[1]).contains("在一個往上加速的箱子裡") or str(line[1]).contains("箱子裡分不出加速和引力") or str(line[1]).contains("想像你在一個關緊的箱子裡")))
			check(_contains_in_order(detail.lines, unchanged), name_ + " details preserve unchanged original lines in order")
			if name_ == "exam":
				var opening := [C17.E, "%s大概跟你說過 Dyson 的那篇短文了。" % C17.A]
				var start: int = short.lines.find(opening)
				check(start >= 0 and short.lines.slice(start, start + 3) == [opening, [C17.A, "說了。也說了我不信。"], [C17.E, "我也不信。可是不信以前，得先弄懂他在說什麼。陪我想一件事。"]], "exam short path keeps the stated disbelief in order")
			var keeps_results := true
			for k in baseline.results:
				if short.results.get(k) != baseline.results[k] or detail.results.get(k) != baseline.results[k]:
					keeps_results = false
			check(keeps_results, name_ + " choices preserve the original results")
			check(short.advances < detail.advances and reverted == short, name_ + " short path saves advances and revert restores it")
			if answer == 0:
				# Conversion arc move B adds the Mercury answer (2 lines) and the
				# 1911 humility line to every Dyson path.
				var expected := [17, 22, 25] if name_ == "dyson" else [19, 21, 24]
				check([baseline.advances, short.advances, detail.advances] == expected, name_ + " exact baseline, short, detail advances: %s" % [[baseline.advances, short.advances, detail.advances]])
	ui.queue_free()
	await process_frame


func _test_dialogue_history() -> void:
	var added_actions: Array[String] = []
	for action in ["pause", "interact", "shutter"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			added_actions.append(action)
	load("res://scripts/main.gd")._ensure_inputs()
	var ui = UI.new()
	ui.history.clear()
	root.add_child(ui)
	await process_frame
	var version_label := ui.title_panel.get_node("Version") as Label
	check(version_label.text == "v" + str(ProjectSettings.get_setting("application/config/version")), "title displays project version")
	var title_rect: Rect2 = ui.title_panel.get_global_rect()
	check(title_rect.encloses(version_label.get_global_rect()) and version_label.get_global_rect().get_center().x > title_rect.get_center().x and version_label.get_global_rect().get_center().y > title_rect.get_center().y, "title version fits in bottom-right corner")
	var sequence: Array = []
	for i in 61:
		sequence.append({"s": "Speaker", "t": "line_%d" % i})
	ui.play(sequence)
	check(ui.history.size() == 1 and ui._seq_i == 0, "first dialogue line enters history")
	await _send_tab(ui)
	check(ui.log_open() and ui._seq_i == 0, "Tab opens log without advancing active dialogue")
	await _send_tab(ui)
	check(not ui.log_open() and ui._seq_i == 0, "Tab closes log without advancing active dialogue")
	for _i in 60:
		ui._advance()
	check(ui.history.size() == 60, "dialogue history retains only the last 60 lines")
	if ui.history.size() == 60:
		check(ui.history[0] == "Speaker：line_1" and ui.history[59] == "Speaker：line_60", "history window contains the newest 60 lines in order")
	await _send_tab(ui)
	check(ui.log_open() and ui._seq_i == 60, "Tab opens populated history without advancing the final dialogue line")
	await _send_tab(ui)
	check(not ui.log_open() and ui._seq_i == 60, "Tab closes populated history without advancing the final dialogue line")
	ui.history.clear()
	var speakers: Array[String] = []
	ui.dialogue_entry.connect(func(speaker: String): speakers.append(speaker))
	ui.play([
		{"s": "Ashby", "t": "Opening line."},
		{"s": "Kit", "t": "A question.", "choices": ["First", "Second"], "then": [[{"s": "Kit", "t": "First branch."}], [{"s": "Eddington", "t": "Second branch."}]]},
	])
	ui._advance()
	ui._choose(1)
	check(speakers == ["Ashby", "Kit", "Eddington"], "dialogue_entry reports each displayed speaker across a selected choice branch")
	for _i in 4:
		await process_frame
	check(is_equal_approx(ui.dialog_panel.offset_bottom, -18.0) and is_equal_approx(ui.dialog_panel.size.y, ui.dialog_panel.get_combined_minimum_size().y), "dialogue fits its text above the shared bottom margin")
	ui._advance()
	# The authored three-choice trial must grow upward from the Cambridge bottom edge.
	ui.dialog_panel.offset_top = -214
	ui.dialog_panel.offset_bottom = -18
	ui.dialog_panel.custom_minimum_size.y = 196
	ui.play([C17.trial_task()[3]])
	for _i in 4:
		await process_frame
	var within_view: bool = ui.dialog_panel.get_global_rect().end.y <= root.get_visible_rect().end.y
	for button in ui._choice_buttons:
		within_view = within_view and button.get_global_rect().end.y <= root.get_visible_rect().end.y
	check(within_view, "authored three-choice dialogue and all buttons stay above the viewport bottom")
	ui._advance()
	# The 1919 telegram prompt is the longest choice list (four cables) in the default placement.
	ui.play([{"s": "Eddington", "t": "我們得發電報給倫敦的 Dyson。只有幾個字的空間——你會寫什麼？", "key": "telegram",
		"choices": Judgment.telegram_choices()}])
	for _i in 4:
		await process_frame
	var tele_rect: Rect2 = ui.dialog_panel.get_global_rect()
	var tele_ok: bool = tele_rect.position.y >= 0.0 and tele_rect.end.y <= root.get_visible_rect().end.y
	for button in ui._choice_buttons:
		tele_ok = tele_ok and root.get_visible_rect().encloses(button.get_global_rect())
	check(tele_ok, "four-choice telegram prompt stays fully on screen (%s)" % tele_rect)
	ui.toggle_log()
	check(not ui.hint_label.visible, "dialogue input hint hides while the Tab log is open")
	ui.toggle_log()
	check(ui.hint_label.visible, "dialogue input hint returns when the Tab log closes")
	ui.queue_free()
	await process_frame
	check(not is_instance_valid(ui), "dialogue UI queue_free releases its controls")
	for action in added_actions:
		InputMap.erase_action(action)


func _test_device_prompts() -> void:
	var Prompts = preload("res://scripts/prompts.gd")
	var Content = preload("res://scripts/content.gd")
	Prompts.joypad = true
	var pad_line: String = Content.cottingham_first()[2]["t"]
	check(pad_line.contains("按住 A 鍵 上發條"), "pad dialogue names the pad button")
	check(not pad_line.contains("按住 E"), "pad dialogue drops the keyboard key")
	check(C17.viewer_hint({"aligned": false, "label_mirrored": true}).contains("LB／RB"), "pad viewer hint names the shoulder buttons")
	Prompts.joypad = false
	var key_line: String = Content.cottingham_first()[2]["t"]
	check(key_line.contains("按住 E 上發條"), "keyboard dialogue keeps its key")
	check(not key_line.contains("A 鍵"), "keyboard dialogue has no pad button")
	check(C17.viewer_hint({"aligned": false, "label_mirrored": true}).contains("Q／E"), "keyboard viewer hint keeps its keys")
	Prompts.joypad = false


func _test_viewer_hint_progress() -> void:
	var viewer = Overlay.new()
	root.add_child(viewer)
	await process_frame
	var hints: Array = []
	viewer.hint_requested.connect(func(): hints.append(true))
	viewer.open()
	viewer._process(89.0)
	check(hints.is_empty(), "no viewer hint before inactivity threshold")
	viewer._process(1.1)
	check(hints.size() == 1, "viewer gives a gentle hint after 90 seconds without progress")
	viewer._process(180.0)
	check(hints.size() == 1, "hint is not repeated before new progress")
	viewer._found_clue("label_mirrored")
	viewer._process(90.1)
	check(hints.size() == 2, "new clue permits the next hint ladder step")
	viewer.hide()
	viewer._process(180.0)
	check(hints.size() == 2, "closed viewer does not accrue inactivity")
	viewer.queue_free()
	await process_frame


func _test_room_north_boundary() -> void:
	var room := Node3D.new()
	root.add_child(room)
	Room.build(room)
	await physics_frame
	await physics_frame
	# Standing-height rays must hit the wall beside the sash and curtain.
	# The original left pier ended at x=-2.5 while the sill began at -1.45.
	for x in [-2.4, -2.0, -1.6]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(x, 0.9, -2.65), Vector3(x, 0.9, -3.3))
		var hit := room.get_world_3d().direct_space_state.intersect_ray(query)
		check(not hit.is_empty(), "north wall stops a player at x=%.1f beside the window" % x)
	room.free()


func _send_pad_button(index: JoyButton) -> void:
	var pressed := InputEventJoypadButton.new()
	pressed.button_index = index
	pressed.pressed = true
	root.push_input(pressed)
	await process_frame
	var released := InputEventJoypadButton.new()
	released.button_index = index
	released.pressed = false
	root.push_input(released)
	await process_frame


func _pause_round_trip(chapter, label: String, use_escape := true) -> void:
	if use_escape:
		await _send_key(KEY_ESCAPE)
	else:
		chapter.ui.toggle_pause()
	check(paused and chapter.ui.pause_panel.visible, "%s: pause is reachable" % label)
	check(not chapter.player.can_move and not chapter.player.can_look, "%s: pause locks chapter input" % label)
	if use_escape:
		await _send_key(KEY_ESCAPE)
	else:
		chapter.ui.toggle_pause()
	check(not paused and not chapter.ui.pause_panel.visible, "%s: resume is reachable" % label)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not chapter.player.can_look, "%s: resume preserves modal cursor and input lock" % label)


func _test_cambridge_pause_restore() -> void:
	var chapter = load("res://scripts/cambridge/director.gd").new()
	root.add_child(chapter)
	# Exercise production signal connections after the ordinary opening finishes.
	var deadline := Time.get_ticks_msec() + 12000
	while not chapter.ui.dialog_active() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(chapter.ui.dialog_active(), "Cambridge opening reaches dialogue before pause regressions")
	if not chapter.ui.dialog_active():
		chapter.free()
		return
	while chapter.ui.dialog_active():
		chapter.ui._advance()
	chapter.report_sheet.open(chapter.state())
	chapter._sync_player()
	await _pause_round_trip(chapter, "Cambridge report: Esc twice")
	check(chapter.report_sheet.visible, "report stays visible after Esc twice")
	# Closing a log layered over a report must retain the form's input lock too.
	await _send_key(KEY_TAB)
	await _pause_round_trip(chapter, "Cambridge log over report: Esc twice")
	await _send_key(KEY_TAB)
	check(chapter.report_sheet.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "closing report log restores form input state")
	chapter.report_sheet.close_btn.pressed.emit()
	chapter.plan_board.open()
	chapter._sync_player()
	await _pause_round_trip(chapter, "Cambridge plan board: Esc twice")
	check(chapter.plan_board.visible, "plan board stays visible after Esc twice")
	await _test_plan_limit(chapter)
	chapter.plan_board.hide()
	chapter._interact("lightbox")
	chapter._sync_player()
	chapter.overlay._try_detail_click(chapter.overlay._detail_local_position("label_mirrored"))
	await process_frame
	check(root.get_node("Story").clues.get("label_mirrored", false), "light-box clue found through overlay")
	check(chapter.ui.toast.is_visible_in_tree(), "light-box feedback remains visible with HUD hidden")
	check(not chapter.ui.toast.get_global_rect().intersects(chapter.overlay._status_label.get_global_rect()), "light-box feedback clears status")
	chapter.sfx_log.clear()
	chapter.overlay._rotate(0.5)
	chapter.overlay._rotate(-0.5)
	check(chapter.sfx_log == ["nudge", "nudge"] and chapter._foley.nudge.stream is AudioStreamWAV, "the director plays the light-box foley: %s" % str(chapter.sfx_log))
	# The overlay owns Esc to close; pause/resume via the UI exercises its lock.
	await _pause_round_trip(chapter, "Cambridge overlay", false)
	check(chapter.overlay.visible, "pause/resume retains overlay")
	check(chapter._should_offer_kit_guess(), "closing this first light-box visit would start Kit's guess dialogue")
	await _send_key(KEY_TAB)
	await _pause_round_trip(chapter, "Cambridge log over light-box: Esc twice")
	check(chapter.overlay.visible and chapter.ui.log_open() and not chapter.ui.dialog_active() and not chapter.guess_offered,
		"log Escape preserves light-box and log without starting Kit close dialogue")
	await _send_key(KEY_TAB)
	chapter.overlay.hide()
	chapter._say([{"s": "Kit", "t": "Input-state regression."}], "")
	await _pause_round_trip(chapter, "Cambridge dialogue: Esc twice")
	check(chapter.ui.dialog_active() and chapter.ui._seq_i == 0, "Esc twice leaves dialogue on the same line")
	chapter.ui._advance()
	await _send_key(KEY_TAB)
	await _pause_round_trip(chapter, "Cambridge log: Esc twice")
	check(chapter.ui.log_open(), "Esc twice preserves open log")
	await _send_key(KEY_TAB)
	check(chapter._free() and chapter.player.can_move and chapter.player.can_look, "closing log restores Cambridge investigation input")
	await _test_cambridge_report_and_kit(chapter)
	await _drain_chapter_audio(chapter)
	chapter.free()
	await process_frame


func _test_device_switch_refreshes_1917() -> void:
	var Prompts = preload("res://scripts/prompts.gd")
	Prompts.joypad = false
	var chapter = load("res://scripts/cambridge/director.gd").new()
	root.add_child(chapter)
	var deadline := Time.get_ticks_msec() + 12000
	while not chapter.ui.dialog_active() and Time.get_ticks_msec() < deadline:
		await process_frame
	while chapter.ui.dialog_active():
		chapter.ui._advance()
	chapter._interact("lightbox")
	await process_frame
	check(chapter.overlay.visible, "the 1917 light-box opens for the device-switch check")
	check(chapter.overlay._subtitle.text.contains("Q／E"), "keyboard subtitle names Q／E")
	check(chapter.ui.pause_objectives.text.contains("Tab 對話紀錄"), "keyboard pause objectives name Tab")
	await _send_pad_button(JOY_BUTTON_MISC1)
	check(Prompts.joypad, "a pad button switches the prompt set")
	check(chapter.overlay._subtitle.text.contains("LB／RB"), "pad subtitle names LB／RB after the switch")
	check(chapter.ui.pause_objectives.text.contains("Back 對話紀錄"), "pad pause objectives name Back after the switch")
	await _send_key(KEY_F13)
	check(not Prompts.joypad, "a key switches the prompt set back")
	check(chapter.overlay._subtitle.text.contains("Q／E"), "subtitle returns to Q／E")
	check(chapter.ui.pause_objectives.text.contains("Tab 對話紀錄"), "pause objectives return to Tab")
	Prompts.joypad = false
	await _drain_chapter_audio(chapter)
	chapter.free()
	await process_frame


func _test_cambridge_rain() -> void:
	var chapter = load("res://scripts/cambridge/director.gd").new()
	root.add_child(chapter)
	# Every wait is bounded: on a timeout the case fails and stops here.
	# _ready() fades in and shows the caption (~3.5 s) before the opening dialogue.
	if not await _rain_wait(chapter, func(): return chapter._pending == "opening", "Cambridge reaches the opening dialogue"):
		return
	check(chapter.rain.playing, "Cambridge rain plays before the daylight interlude")
	_finish_test_dialogue(chapter)
	chapter._say(C17.mentor_dyson({}, chapter.state()), "dyson")
	_finish_test_dialogue(chapter)
	if not await _rain_wait(chapter, func(): return chapter.beat != chapter.Beat.INTERLUDE, "the daylight interlude ends"):
		return
	check(is_equal_approx(chapter.rain.volume_db, -30.0), "Cambridge daylight rain settles at -30 dB")
	_finish_test_dialogue(chapter)
	# Conversion arc move E: the exam half now leaves the box sketch open, so play it
	# through its real buttons before the exam's second half is finished.
	if not await _rain_wait(chapter, func(): return chapter.box_sketch.visible, "the exam opens the box sketch"):
		return
	await _drive_box(chapter)
	_finish_test_dialogue(chapter)
	await _test_plan_limit_blocked_reopen(chapter)
	await _test_plan_limit_finish(chapter)
	chapter._interact("notebook")
	check(chapter.beat == chapter.Beat.TRIAL_TASK and not chapter.report_sheet.visible and chapter._free(), "trial cannot reopen report submission or rewind the story")
	var story := root.get_node("Story")
	var acknowledgments := ["我看到你寫了『對不上』。", "跳過也是一種選擇——但要寫下你跳過了。", "星表也是人量的。"]
	for choice in [1, 2, 0]:
		chapter.beat = chapter.Beat.TRIAL_TASK
		chapter._interact("cabinet")
		check(chapter._pending == "trial_check" and chapter.ui.dialog_active() and not chapter.player.can_move, "cabinet interaction opens trial_check")
		chapter.ui._advance()
		chapter.ui._choose(choice)
		check(story.trial_note == choice and chapter._pending == "mentor_after", "trial choice %d is stored before mentor_after" % choice)
		check(str(chapter.ui._seq[2].t).begins_with(acknowledgments[choice]) and str(chapter.ui._seq[2].t).contains("哪顆星對不上，就寫它對不上。"), "Ashby acknowledges trial choice %d and keeps his advice" % choice)
		if choice != 0:
			chapter._rain_fade.kill()
	await create_timer(0.5).timeout
	check(chapter.rain.playing and chapter.rain.volume_db < -22.0, "Cambridge rain fades after the trial result")
	# A quick reader leaves mentor_after before the 3 s fade has finished.
	_finish_test_dialogue(chapter)
	if not await _rain_wait(chapter, func(): return chapter.beat == chapter.Beat.CODA and not chapter._busy, "Kit's night coda opens"):
		return
	check(not chapter.rain.playing and chapter.rain_stopped, "Kit's night coda starts with the rain stopped")
	await create_timer(3.0).timeout
	check(not chapter.rain.playing, "the killed fade does not bring the rain back")
	await _drain_chapter_audio(chapter)
	chapter.free()
	await process_frame

	# A reader who stays in mentor_after: the fade's own callback stops the rain.
	var slow = load("res://scripts/cambridge/director.gd").new()
	root.add_child(slow)
	if not await _rain_wait(slow, func(): return slow._pending == "opening", "Cambridge reaches the opening dialogue (slow reader)"):
		return
	_finish_test_dialogue(slow)
	slow._say(C17.trial_task(), "trial")
	_finish_test_dialogue(slow)
	slow._interact("cabinet")
	slow.ui._advance()
	slow.ui._choose(0)
	check(slow._pending == "mentor_after", "the trial result opens mentor_after")
	await create_timer(3.3).timeout
	check(slow._pending == "mentor_after" and slow.beat != slow.Beat.CODA, "the slow reader is still in mentor_after")
	check(not slow.rain.playing and slow.rain_stopped, "the 3 s fade stops the rain by itself")
	await _drain_chapter_audio(slow)
	slow.free()
	await process_frame


func _caption_a() -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = pressed
		root.push_input(event)
		await process_frame


func _test_cambridge_captions() -> void:
	var chapter = load("res://scripts/cambridge/director.gd").new()
	root.add_child(chapter)
	if not await _rain_wait(chapter, func(): return chapter._pending == "opening", "caption test reaches opening"):
		return
	check(root.get_node("Story").trial_note == -1, "new Cambridge run resets trial note")
	_finish_test_dialogue(chapter)
	chapter._montage()
	if not await _rain_wait(chapter, func(): return chapter._caption_elapsed >= 0.0, "montage displays its first caption"):
		return
	var first: String = chapter.ui.caption.text
	await _caption_a()
	await create_timer(1.0).timeout
	check(chapter.ui.caption.text == first and chapter._caption_elapsed >= 0.0 and not chapter._caption_advance, "caption ignores gamepad A before 1.2 seconds")
	await create_timer(0.25).timeout
	check(chapter.ui.caption.text == first and chapter._caption_elapsed >= 1.2, "caption remains after its minimum until input")
	check(chapter._caption_prompt.text == "［A 鍵］繼續" and chapter._caption_prompt.modulate.a == 0.5, "caption uses a dim device-aware prompt")
	await _send_key(KEY_ESCAPE)
	var frozen: float = chapter._caption_elapsed
	var alpha: float = chapter.ui.caption.modulate.a
	await create_timer(0.3).timeout
	check(paused and chapter._caption_elapsed == frozen and chapter.ui.caption.modulate.a == alpha and not chapter._caption_advance, "pause freezes caption timing and fade")
	await _send_key(KEY_ESCAPE)
	await _caption_a()
	if not await _rain_wait(chapter, func(): return chapter.ui.caption.text != first, "gamepad A advances montage caption after minimum"):
		return
	var second: String = chapter.ui.caption.text
	# Drive the real director clock at its boundary; host scheduling varies under load.
	chapter.set_process(false)
	await create_timer(0.7).timeout
	chapter._process(7.99 - chapter._caption_elapsed)
	await process_frame
	check(chapter._caption_elapsed >= 0.0 and chapter.ui.caption.text == second, "caption stays until eight seconds without input")
	chapter._process(8.0 - chapter._caption_elapsed)
	await process_frame
	await process_frame
	check(chapter._caption_elapsed < 0.0, "caption auto-advances at eight seconds without input")
	chapter.set_process(true)
	if not await _rain_wait(chapter, func(): return chapter.ui.caption.text != second, "automatic advance displays next caption"):
		return
	await _drain_chapter_audio(chapter)
	chapter.free()
	await process_frame


## Waits up to 12 s for cond. On a timeout it records the failure, frees the
## chapter and returns false so the caller stops instead of hanging.
func _rain_wait(chapter, cond: Callable, what: String) -> bool:
	var deadline := Time.get_ticks_msec() + 12000
	while not cond.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	var ok: bool = cond.call()
	check(ok, "%s within 12 s" % what)
	if not ok:
		chapter.free()
		await process_frame
	return ok


## Conversion arc move E: three presses of 鬆手 and two of 換一格, each waiting for
## the sketch's own animation to end before the next button enables.
func _drive_box(chapter) -> void:
	var sketch = chapter.box_sketch
	for stage in 3:
		sketch.release_btn.pressed.emit()
		var deadline := Time.get_ticks_msec() + 5000
		while sketch.next_btn.disabled and Time.get_ticks_msec() < deadline:
			await process_frame
		check(not sketch.next_btn.disabled, "box stage %d fall finishes and enables the next cell" % stage)
		sketch.next_btn.pressed.emit()
		await process_frame
	check(not sketch.visible, "the third 回到桌邊 closes the box sketch")


func _finish_test_dialogue(chapter) -> void:
	var guard := 50
	while chapter.ui.dialog_active() and guard > 0:
		guard -= 1
		if not chapter.ui._choice_buttons.is_empty():
			chapter.ui._choose(1)
		else:
			chapter.ui._advance()
	check(guard > 0, "test dialogue terminates")


func _test_cambridge_report_and_kit(chapter) -> void:
	var story := root.get_node("Story")
	for flags in [[true, false], [false, true], [false, false]]:
		chapter.aligned = flags[0]
		story.clues["log"] = flags[1]
		chapter.kit_checked = flags[0]
		chapter.viewer_opens = 1
		chapter.guess_offered = false
		var expected_guess: bool = not flags[0] and not flags[1]
		chapter._viewer_closed()
		check(chapter.guess_offered == expected_guess and chapter.ui.dialog_active() == expected_guess, "first-close Kit guess respects aligned=%s log=%s" % flags)
		_finish_test_dialogue(chapter)
		chapter.guess_offered = false
		chapter._interact("kit")
		check(chapter.guess_offered == expected_guess, "Kit interaction guess respects aligned=%s log=%s" % flags)
		_finish_test_dialogue(chapter)
	chapter.aligned = true
	chapter.kit_checked = false
	chapter.guess_offered = false
	# The objective follows the overlay's alignment signal, and changes again when
	# Kit's independent check completes.
	var objective_beat: int = chapter.beat
	chapter.beat = chapter.Beat.INVESTIGATE
	chapter.aligned = false
	chapter.kit_checked = false
	chapter.overlay.aligned_changed.emit(true)
	check(chapter.aligned and chapter.ui.objectives.text.contains("自己再對一次"), "alignment asks the player to have Kit re-check before writing")
	chapter._interact("kit")
	check(chapter._pending == "double_check" and not chapter.guess_offered, "aligned copy still offers Kit independent check")
	_finish_test_dialogue(chapter)
	check(chapter.kit_checked, "Kit independent check completes after suppressing old guess")
	check(not chapter.ui.objectives.text.contains("自己再對一次"), "the completed independent check clears that instruction")
	chapter.beat = objective_beat
	chapter._sync_player()
	# Conversion arc move B: the first orrery visit is the check; the mentor's
	# Mercury lines are unconditional and answer the player's suspect.
	check(not chapter.state().orrery_seen and story.orrery.is_empty(), "orrery unseen and unchecked at first")
	chapter._interact("orrery")
	check(chapter.state().orrery_seen and chapter.ui.dialog_active(), "examining the orrery opens the check")
	check(chapter._pending == "orrery_check", "the first visit is the check, not the old pages")
	_finish_test_dialogue(chapter)
	check(story.orrery.size() == 3 and story.mercury_suspect >= 0, "the check stores the three marks and the suspect")
	var plain: Array = C17.mentor_dyson({}, {})
	var answered: Array = C17.mentor_dyson({}, {"mercury_suspect": 4})
	check(answered.size() > plain.size() and answered.any(func(line): return str(line.get("t", "")).contains("拆掉整棟房子")), "the mentor answers the suspected theory")
	check(answered.any(func(line): return str(line.get("t", "")).contains("1911")), "the mentor adds Einstein's 1911 half value")
	check(answered.any(func(line): return line.get("key", "") == "bridge"), "the bridge question still follows")
	# Issue #37 loop 2: the closed box sits in Eddington's exam, before the clean-plate list.
	var exam: Array = C17.eddington_exam({}, {}) + C17.eddington_box()
	var box_i := exam.find(exam.filter(func(l): return l.get("key", "") == "box" and l.get("choices", []).size() == 3).front())
	check(box_i > 0 and exam[box_i].choices.size() == 3 and str(exam[box_i].then[2][0].t).contains("分不出來"), "the closed box asks where you are and accepts 'cannot tell'")
	check(str(exam[exam.size() - 1].t).contains("清單"), "the exam still ends on the clean-plate list")
	# Both exam paths use the real director and hand identical answers to the plan beat.
	var exam_results: Array = []
	for details in [0, 1]:
		chapter._say(C17.eddington_exam({}, {}), "exam")
		var exam_guard := 200
		var light_lines: Array = []
		while exam_guard > 0:
			exam_guard -= 1
			if chapter.box_sketch.visible:
				# Conversion arc move E: the box is played between the two halves.
				await _drive_box(chapter)
				continue
			if chapter._pending not in ["exam", "exam_box"]:
				break
			if not chapter.ui.dialog_active():
				await process_frame
				continue
			var line: Dictionary = chapter.ui._seq[chapter.ui._seq_i]
			light_lines.append(str(line.get("t", "")))
			if line.has("choices"):
				var optional: bool = line.choices == ["（點頭，記下重點）", "（聽他說完細節）"]
				chapter.ui._choose(details if optional or line.get("key", "") == "box_light" else 0)
			else:
				chapter.ui._advance()
		check(exam_guard > 0 and chapter._pending == "plan_intro" and chapter.beat == chapter.Beat.PLAN, "exam path reaches the plan through the director")
		var reply := "那你只要看光落在哪" if details == 0 else "對。要是不低"
		var ri := -1
		var gi := -1
		var hi := -1
		for i in light_lines.size():
			if light_lines[i].contains(reply): ri = i
			if light_lines[i].contains("箱子裡分不出加速和引力"): gi = i
			if light_lines[i].contains("箱子只說會彎"): hi = i
		check(ri >= 0 and gi == ri + 1 and hi == gi + 1, "box light option %d reaches its reply and both explanations" % details)
		exam_results.append(story.exam.duplicate(true))
	check(exam_results[0] == {"q1": 0, "q2": 0, "box": 0, "box_light": 0} and exam_results[1] == {"q1": 0, "q2": 0, "box": 0, "box_light": 1}, "exam paths record identical Story.exam")
	# The director itself hands the state on: finishing the mentor review plays Mercury's lines.
	var saved_beat = chapter.beat
	chapter._pending = "mentor_review"
	chapter._dialogue_done({"revise_report": 1})
	var shown: bool = chapter.ui._seq.any(func(line): return str(line.get("t", "")).contains("水星例外"))
	check(chapter._pending == "dyson" and shown, "the director's Dyson scene carries Mercury's lines after the orrery")
	_finish_test_dialogue(chapter)
	chapter.beat = saved_beat

	story.clues.merge({"label_mirrored": true, "arrow_tilted": true, "residual": true}, true)
	chapter.residual_found = true
	chapter.aligned = false
	chapter.report_sheet.open(chapter.state())
	for id in ["cause/accuse", "original/redraw", "residual/delete"]:
		var button: Button = chapter.report_sheet.option_buttons[id]
		button.button_pressed = true
		button.pressed.emit()
	var previous: Dictionary = chapter.report_sheet.selected.duplicate(true)
	chapter.report_sheet.submit_btn.pressed.emit()
	check(story.report.has("aligned") and not story.report.aligned and story.report.kit_checked, "director stamps false alignment and Kit check at submit")
	await _wait_for_mentor_review(chapter)
	check(chapter._pending == "mentor_review", "initial report submission starts mentor review")
	var guard := 50
	while chapter.ui.dialog_active() and chapter._pending == "mentor_review" and guard > 0:
		guard -= 1
		var entry: Dictionary = chapter.ui._seq[chapter.ui._seq_i]
		if entry.has("choices"):
			chapter.ui._choose(0 if entry.get("key", "") == "revise_report" else 1)
		else:
			chapter.ui._advance()
	check(guard > 0 and chapter.report_sheet.visible and not chapter.report_done, "mentor revise choice reopens actual sheet for resubmission")
	for id in ["cause", "original", "residual", "kit_credited"]:
		check(chapter.report_sheet.selected.get(id) == previous.get(id), "director revision preserves prior %s selection" % id)
	for id in ["cause/both", "original/keep", "residual/new_object"]:
		var button: Button = chapter.report_sheet.option_buttons[id]
		button.button_pressed = true
		button.pressed.emit()
	chapter.aligned = true
	chapter.report_sheet.submit_btn.pressed.emit()
	check(story.report.aligned and story.report.residual == "new_object", "resubmission stamps current alignment and revised selection")
	await _wait_for_mentor_review(chapter)
	check(chapter._pending == "mentor_review", "revised report replays actual mentor review")
	guard = 50
	var revision_prompt_seen := false
	while chapter.ui.dialog_active() and chapter._pending == "mentor_review" and guard > 0:
		guard -= 1
		var entry: Dictionary = chapter.ui._seq[chapter.ui._seq_i]
		if entry.has("choices"):
			revision_prompt_seen = revision_prompt_seen or entry.get("key", "") == "revise_report"
			chapter.ui._choose(1)
		else:
			chapter.ui._advance()
	check(guard > 0 and revision_prompt_seen and chapter._pending == "dyson", "accepting the second review advances to Dyson dialogue")


func _wait_for_mentor_review(chapter) -> void:
	var deadline := Time.get_ticks_msec() + 4000
	while chapter._pending != "mentor_review" and Time.get_ticks_msec() < deadline:
		await process_frame


func _drain_chapter_audio(chapter) -> void:
	chapter.set_process(false)
	for audio in chapter.find_children("*", "AudioStreamPlayer", true, false):
		audio.stop()
	# Headless frames can outrun the audio thread; let it release stopped voices.
	await create_timer(0.06, true, false, true).timeout


func _test_totality_log_suspension() -> void:
	var chapter = load("res://scripts/main.gd").new()
	root.add_child(chapter)
	chapter.set_process(false)
	chapter.ui.hide_title()
	chapter.ui.pause_enabled = true
	for phase in [chapter.Phase.PREP, chapter.Phase.NIGHT]:
		chapter.phase = phase
		chapter._say([{"s": "Eddington", "t": "Input-state regression."}], "")
		await _pause_round_trip(chapter, "1919 dialogue in phase %s" % phase)
		await _send_key(KEY_TAB)
		await _send_key(KEY_TAB)
		check(not chapter.player.can_look, "closing dialogue log retains the input lock")
		chapter.ui._advance()
		check(chapter.player.can_move and chapter.player.can_look, "ending paused/logged dialogue restores walking and looking")
	chapter._open_viewer()
	await _pause_round_trip(chapter, "1919 plate viewer")
	chapter._on_viewer_closed()
	check(chapter.player.can_move and chapter.player.can_look, "closing paused viewer restores walking and looking")
	chapter.phase = chapter.Phase.TOTALITY
	chapter.plates_left = 3
	chapter.t_game = 100.0
	chapter.sim.open_shutter(chapter.t_game)
	await _send_key(KEY_TAB)
	check(chapter.ui.log_open(), "Tab opens log during totality with shutter open")
	var exposure: Dictionary = chapter.sim._open.duplicate(true)
	chapter._process_totality(20.0)
	check(chapter.t_game == 100.0 and chapter.sim._open == exposure, "totality log freezes both clock and accumulated exposure")
	await _pause_round_trip(chapter, "1919 totality log: Esc twice")
	chapter._process_totality(20.0)
	check(chapter.t_game == 100.0 and chapter.sim._open == exposure, "unpausing with log open keeps totality suspended")
	await _send_key(KEY_TAB)
	chapter._process_totality(0.4)
	check(is_equal_approx(chapter.t_game, 101.0) and chapter.sim._open.duration > exposure.duration, "closing log resumes totality and exposure")
	check(not chapter.player.can_move and chapter.player.can_look, "closing totality log restores looking without walking")
	chapter.sim.close_shutter(false)
	chapter.change_left = chapter.sim.PLATE_CHANGE_S
	await _send_key(KEY_TAB)
	var before: float = chapter.t_game
	chapter._process_totality(20.0)
	check(chapter.t_game == before and chapter.change_left == chapter.sim.PLATE_CHANGE_S, "log also freezes plate-change countdown")
	await _send_key(KEY_TAB)
	chapter._process_totality(0.4)
	check(is_equal_approx(chapter.change_left, chapter.sim.PLATE_CHANGE_S - 1.0), "plate-change countdown resumes after closing log")
	await _drain_chapter_audio(chapter)
	chapter.free()
	await process_frame


func _run() -> void:
	await process_frame
	await _test_room_north_boundary()
	_test_overlay_math()
	_test_report_gating()
	_test_plan_rules()
	await _test_story_scene_persistence()
	await _test_report_ui()
	await _test_plan_ui()
	await _test_teaching_paths()
	await _test_dialogue_history()
	_test_device_prompts()
	await _test_viewer_hint_progress()
	await _test_cambridge_pause_restore()
	await _test_device_switch_refreshes_1917()
	await _test_cambridge_rain()
	await _test_cambridge_captions()
	await _test_totality_log_suspension()
	# Drain releases queued by the final chapter's teardown before AudioServer exits.
	await create_timer(0.1).timeout
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
