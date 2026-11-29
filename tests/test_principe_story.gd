extends SceneTree

const Content := preload("res://scripts/content.gd")
const Settings := preload("res://scripts/settings.gd")

var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)

func _initialize() -> void:
	_run.call_deferred()

func finish_dialogue(game: Node) -> void:
	while game.ui.dialog_active():
		if game.ui._choice_buttons.is_empty():
			game.ui._advance()
		else:
			game.ui._choose(0)

func make_game(from_cambridge := false) -> Node:
	var story := root.get_node("Story")
	story.reset()
	story.prologue_done = from_cambridge
	story.from_prologue = from_cambridge
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	if not from_cambridge:
		game._start_game()
	return game

func walk_briefing(from_cambridge: bool) -> String:
	var game := make_game(from_cambridge)
	game._interact("eddington")
	var thoughts: Array[String] = []
	print("BRIEFING ", "CAMBRIDGE" if from_cambridge else "DIRECT", " ", L.current())
	while game.ui.dialog_active():
		var entry: Dictionary = game.ui._seq[game.ui._seq_i]
		print(game.ui.speaker_label.text, " | ", game.ui.text_label.get_parsed_text())
		if entry.s == Content.YOU and game.ui._choice_buttons.is_empty():
			thoughts.append(game.ui.text_label.get_parsed_text())
		if game.ui._choice_buttons.is_empty():
			game.ui._advance()
		else:
			check(thoughts.size() == 1, "assistant's thought appears before the optional briefing question")
			for button in game.ui._choice_buttons:
				print(button.text)
			game.ui._choice_buttons[0].pressed.emit()
	check(game.sim.briefed, "finishing the briefing unlocks preparation")
	game.sim.drive_rate_checked = true
	game._interact("cottingham")
	check(game.ui._choice_buttons.is_empty() and game.ui._seq.size() == 1 and game.ui._seq[0].s == Content.C,
		"calibrated drive opens only Cottingham's handoff")
	finish_dialogue(game)
	game.stop_all_audio()
	game.queue_free()
	await process_frame
	return "\n".join(thoughts)

func drive_objective_is(game: Node, row: int) -> bool:
	return game.ui.objectives.text == game.ui._paper_text(game.ui._objectives_bb).split("\n")[row]

func aim_at(game: Node, point: Vector3) -> void:
	game.player.look_at_point(point)
	await physics_frame
	await process_frame

func walk_drive_lesson(from_cambridge: bool) -> void:
	var game := make_game(from_cambridge)
	Settings.hold_toggle = from_cambridge
	game._interact("eddington")
	finish_dialogue(game)
	game.player.global_position = Vector3(0.85, 0.05, -5.65)
	await physics_frame
	await aim_at(game, Vector3(0.62, 0.92, -6.6))
	game._process_interaction(0.0)
	check(game.player.aimed_interactable().get_meta("interact_id") == "drive", "the drive box is under the crosshair")
	check(drive_objective_is(game, 4), "aiming at the unwound drive shows the winding objective")

	Input.action_press("interact")
	game._process_interaction(0.5)
	Input.action_release("interact")
	check(game.ui.hold_bar.visible and not game.sim.drive_wound, "partial winding shows progress without completing")
	await aim_at(game, Vector3(0.85, 1.5, 0))
	game._process_interaction(3.0)
	check(not game.ui.hold_bar.visible and not game.sim.drive_wound and game.hold_t == 0.0,
		"looking away interrupts winding without completing it")
	check(drive_objective_is(game, 3), "looking away restores the prep objective")

	await aim_at(game, Vector3(0.62, 0.92, -6.6))
	Input.action_press("interact")
	game._process_interaction(0.5)
	if from_cambridge:
		Input.action_release("interact")
		await process_frame
	game._process_interaction(2.5)
	check(game.sim.drive_wound and not game.calibration.visible and not game.ui.hold_bar.visible,
		"winding completes without opening calibration or leaving the hold bar visible")
	check(drive_objective_is(game, 5), "winding advances the aimed objective to rate-check")
	Input.action_release("interact")
	game._process_interaction(0.0)

	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = InputEventKey.new()
	event.physical_keycode = KEY_E
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	check(game.calibration.visible and not game.sim.drive_rate_checked, "a fresh press at the same drive opens the rate-check")
	game.calibration.advance(1.0)
	Input.action_press("ui_left")
	for step in 170:
		game.calibration.advance(0.1)
	Input.action_release("ui_left")
	game.calibration.advance(3.0)
	check(game.sim.drive_rate_checked, "trimming and observing verifies the drive rate")
	event = InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	check(not game.calibration.visible and drive_objective_is(game, 5) and game.ui.objectives.text.begins_with("✓"),
		"recording the rate shows a completed objective at the drive")
	game.stop_all_audio()
	game.queue_free()
	await process_frame

func _run() -> void:
	var source_thoughts := []
	for locale in L.LOCALES:
		L.apply(locale)
		var direct := await walk_briefing(false)
		var cambridge := await walk_briefing(true)
		check(direct != cambridge, "briefing thought follows the entry route")
		if locale == "zh_TW":
			source_thoughts = [direct, cambridge]
		else:
			check(direct != source_thoughts[0] and cambridge != source_thoughts[1], "both briefing thoughts are localized")
	L.apply("zh_TW")
	await walk_drive_lesson(false)
	await walk_drive_lesson(true)
	var game := make_game()
	game._interact("eddington")
	game.ui._advance()
	game.ui._advance()
	check(game.ui.text_label.text.contains("我從早上就盯著"), "briefing includes the cloud gap")
	finish_dialogue(game)
	var hotspot := game.get_node_or_null("SundyHotspot")
	check(hotspot != null and hotspot.get_meta("interact_id") == "sundy", "Sundy hotspot exists in PREP")
	var house := game.get_node_or_null("SundyHouse") as Node3D
	check(house != null and house.scene_file_path == "res://assets/models/sundy_house.glb",
		"the Sundy house in the camp is the imported model")
	var sign := game.get_node_or_null("SundyHouse/Nameboard/PaintedName") as Label3D
	check(sign != null and sign.text == "ROÇA SUNDY" and sign.shaded and not sign.fixed_size
		and not sign.no_depth_test, "the house name is painted in the lit, depth-tested world")
	if house != null:
		await physics_frame
		var space := house.get_world_3d().direct_space_state
		var wall := PhysicsRayQueryParameters3D.create(
			house.to_global(Vector3(0, 1.7, 5.5)), house.to_global(Vector3(0, 1.7, 3.5)), 1)
		var hit := space.intersect_ray(wall)
		check(not hit.is_empty() and is_equal_approx(house.to_local(hit.position).z, 4.0),
			"the masonry shell is solid behind the playable verandah")
		var stair := PhysicsRayQueryParameters3D.create(
			house.to_global(Vector3(0, 1.2, 7.22)), house.to_global(Vector3(0, 0.1, 7.22)), 1)
		hit = space.intersect_ray(stair)
		check(not hit.is_empty() and absf(hit.position.y - 0.45) < 0.02,
			"the central stair has a continuous walkable slope")
	game._interact("sundy")
	check(game.ui.text_label.text.contains("Jerónimo Carneiro"), "Sundy dialogue credits the plantation")
	finish_dialogue(game)
	game.stop_all_audio()
	game.queue_free()
	await process_frame
	for exposed in [0, 1]:
		game = make_game()
		game.phase = game.Phase.TOTALITY
		if exposed:
			game.sim.open_shutter(1.0)
			game.sim.accumulate(2.0, 0.5)
			game.sim.close_shutter()
		game._end_totality()
		await create_timer(5.0).timeout
		check(game.ui.dialog_active() and game.ui.text_label.text.contains("我沒看到日食"), "third contact starts the eclipse dialogue")
		if game.ui.dialog_active():
			game.ui._advance()
			check(game.ui.text_label.text.contains("沒有底片" if exposed == 0 else "雲變薄了"), "plate count selects the right line")
			finish_dialogue(game)
		await create_timer(1.5).timeout
		check(game.phase == game.Phase.NIGHT, "dialogue completion reaches NIGHT")
		var wet_plate := game.get_node_or_null("DevelopingPlate") as MeshInstance3D
		check(wet_plate != null and wet_plate.visible == bool(exposed),
			"the developing tray shows a plate only after an exposure")
		game.stop_all_audio()
		game.queue_free()
		await process_frame
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
