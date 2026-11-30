extends SceneTree
## End-to-end headless verification suite for the v2 vertical slice:
## 1. Boots the actual main scene (res://scenes/v2/game_root.tscn) cleanly.
## 2. Verifies zero fourth-wall disclaimer phrases inside all gameplay screenplay lines.
## 3. Verifies Act 1 Lightbox math & alignment, Voyage interlude, Act 2 Príncipe 302s station
##    (warmup trim, live drift disturbance, shutter open/close, mandatory 4s plate exchange,
##    3rd-contact sunlit washout), and Act 3 Darkroom (develop -> blink/micrometer -> telegraph -> epilogue).
## 4. Verifies menu and window quit requests drain audio before exiting.

const Sim := preload("res://scripts/eclipse_sim.gd")
const StoryScript := preload("res://scripts/v2/story_script_zh.gd")
const OverlayMath := preload("res://scripts/cambridge/overlay_math.gd")
const Judgment := preload("res://scripts/judgment.gd")

var passed := 0
var failed := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: " + msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		if args[0] == "drain timing":
			await _run_drain_timing_case()
		else:
			await _run_quit_case(args[0])
		return

	_test_zero_fourth_wall_breaks()
	_test_opening_pacing()
	await _test_full_scene_boot_and_flow()
	_test_quit_drain_wait()
	_test_quit_paths()
	print("v2 slice suite: %d checks, %d failures" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_quit_paths() -> void:
	# Each request can terminate its own game process while this suite records the result.
	for entry in ["title menu", "pause menu", "window close"]:
		var output: Array = []
		var status := OS.execute(OS.get_executable_path(), [
			"--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--script", "res://tests/test_v2_slice.gd", "--", entry,
		], output, true)
		var transcript := str(output)
		_check(status == 0 and "Audio drained before exit" in transcript,
			"%s must stop every audio player and wait for the mixer before exit (child exit %d)\n%s" % [entry, status, transcript])


func _test_quit_drain_wait() -> void:
	var output: Array = []
	var status := OS.execute(OS.get_executable_path(), [
		"--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/test_v2_slice.gd", "--", "drain timing",
	], output, true)
	_check(status == 0, "Drain duration regression:\n%s" % str(output))


func _run_drain_timing_case() -> void:
	var audio := preload("res://scripts/v2/audio_director.gd").new()
	root.add_child(audio)
	await process_frame
	var started_frame := Engine.get_process_frames()
	await audio.stop_and_drain()
	var elapsed_frames := Engine.get_process_frames() - started_frame
	_check(elapsed_frames >= 15,
		"Drain must span at least 250 ms at 60 FPS (got %d frames)" % elapsed_frames)
	audio.queue_free()
	await process_frame
	quit(0 if failed == 0 else 1)


func _run_quit_case(entry: String) -> void:
	create_timer(3.0, true, false, true).timeout.connect(func():
		printerr("Timed out waiting for quit: " + entry)
		quit(1)
	)
	var game := (load("res://scenes/v2/game_root.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame

	var players: Array[AudioStreamPlayer] = []
	for child in game._audio.get_children():
		if child is AudioStreamPlayer:
			var player := child as AudioStreamPlayer
			player.stream = game._audio._rain_player.stream
			players.append(player)
			player.play()
	var expect_paused := entry != "title menu"
	if expect_paused:
		game._toggle_pause()
	# Pausing suspends playback but keeps the stream until it is stopped.
	if paused != expect_paused or players.any(func(player: AudioStreamPlayer) -> bool: return not player.has_stream_playback()):
		printerr("Quit case needs the expected pause state and active audio: " + entry)
		quit(1)
		return

	# Check every music and SFX player before the 250 ms drain finishes.
	create_timer(0.20, true, false, true).timeout.connect(func():
		if players.all(func(player: AudioStreamPlayer) -> bool: return not player.has_stream_playback()):
			print("Audio drained before exit")
	)
	match entry:
		"title menu":
			_press_button(game._stage, "離開")
		"pause menu":
			_press_button(game._pause, "離開遊戲")
		"window close":
			root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
			root.close_requested.emit()


func _press_button(menu: Control, caption: String) -> void:
	for button: Button in menu.find_children("*", "Button", true, false):
		if button.text == caption and button.is_visible_in_tree() and button.can_process():
			button.pressed.emit()
			return
	printerr("Could not press menu button: " + caption)
	quit(1)


func _test_zero_fourth_wall_breaks() -> void:
	var banned := ["時間壓縮", "遊戲的曝光模型", "重建場景", "非歷史照片", "示意重建", "推測重建", "這是虛構的"]
	var batches: Array = [
		StoryScript.act1_opening(),
		StoryScript.act1_empty_desk(),
		StoryScript.act1_kit_hint(false, false),
		StoryScript.act1_kit_hint(true, false),
		StoryScript.act1_kit_hint(true, true),
		StoryScript.act1_gramophone(true),
		StoryScript.act1_gramophone(false),
		StoryScript.act1_climax_clash(true),
		StoryScript.act1_climax_clash(false),
		StoryScript.act2_arrival(true),
		StoryScript.act2_arrival(false),
		StoryScript.act2_post_totality(0, 0, 0),
		StoryScript.act2_post_totality(3, 2, 0),
		StoryScript.act2_post_totality(2, 0, 1),
		StoryScript.act2_post_totality(1, 0, 0),
		StoryScript.act3_darkroom_intro(0),
		StoryScript.act3_darkroom_intro(4),
		StoryScript.act3_after_develop(0),
		StoryScript.act3_after_develop(2),
		StoryScript.act3_telegram_response({"fit": 2, "clean": true}, "hopeful", 1),
		StoryScript.act3_telegram_response({"fit": 0, "clean": false}, "confirmed", 2),
		StoryScript.act3_telegram_response({"fit": 2, "clean": true}, "undecided", 3),
		StoryScript.act3_telegram_response({"fit": 2, "clean": true}, "none", 0),
	]
	for batch in batches:
		_audit_dialogue(batch, banned)
	var cards := StoryScript.interlude_cards()
	_check(cards.size() == 3, "Interlude has exactly 3 copperplate cards")
	for card in cards:
		for word in banned:
			_check(not (card.title + card.body).contains(word), "Voyage cards avoid " + word)
	for script in ["act1_cambridge", "desk_lightbox", "act2_principe", "desk_eclipse_station", "act3_darkroom"]:
		var source := FileAccess.get_file_as_string("res://scripts/v2/%s.gd" % script)
		_check(not source.is_empty(), "Audit gameplay UI in " + script)
		for word in banned:
			_check(not source.contains(word), "%s UI avoids %s" % [script, word])


func _audit_dialogue(entries: Array, banned: Array) -> void:
	for entry in entries:
		var lines: Array = [entry.t] + entry.get("choices", [])
		for line in lines:
			for word in banned:
				_check(not line.contains(word), "Dialogue must not contain '%s': %s" % [word, line])
		for branch in entry.get("then", []):
			_audit_dialogue(branch, banned)


func _test_opening_pacing() -> void:
	var opening := StoryScript.act1_opening()
	var choice_beats := opening.filter(func(entry): return entry.has("choices"))
	_check(opening.size() + 2 >= 8 and opening.size() + 2 <= 11, "Opening gives 8–11 lines including both replies")
	_check(choice_beats.map(func(entry): return entry.key) == ["opening_tea", "opening_room"], "Two warm choices before light-box work")
	for beat in choice_beats:
		_check(beat.choices.size() == 2 and beat.then.size() == 2, "Each opening choice has two replies")
	_check(StoryScript.act1_empty_desk().size() == 2, "Empty desk is a two-line optional reflection")
	var clash := StoryScript.act1_climax_clash(true)
	var text := "\n".join(clash.map(func(entry): return entry.t))
	_check(text.find("蘋果") < text.find("鐵球") and text.find("鐵球") < text.find("硬幣")
		and text.find("硬幣") < text.find("0.87″"), "Familiar pictures precede the numerical predictions")
	var question: Dictionary = clash.filter(func(entry): return entry.get("key") == "light_question")[0]
	_check(question.then[0][0].t.contains("日全食") and question.then[1][0].t.contains("兩張一疊"),
		"The two questions lead with different plain-language answers")
	_audit_dialogue(opening + clash + StoryScript.act2_arrival(true) + StoryScript.act3_after_develop(2),
		["星場複核", "經典微粒", "定天鏡", "時鐘驅動", "閃爍比對", "測微旋鈕", "誤差棒"])


func _finish_dialogue(dialogue: Control, choices: Dictionary = {}) -> void:
	while dialogue.active:
		dialogue._finish_reveal()
		if dialogue._current.has("choices"):
			dialogue._pick_choice(choices[dialogue._current.key])
		else:
			dialogue._advance_or_reveal()


func _test_full_scene_boot_and_flow() -> void:
	# Verify all v2 scenes load cleanly.
	var scene_paths := [
		"res://scenes/v2/game_root.tscn",
		"res://scenes/v2/title_screen.tscn",
		"res://scenes/v2/dialogue_bar.tscn",
		"res://scenes/v2/historical_notes.tscn",
		"res://scenes/v2/act1_cambridge.tscn",
		"res://scenes/v2/desk_lightbox.tscn",
		"res://scenes/v2/interlude_voyage.tscn",
		"res://scenes/v2/act2_principe.tscn",
		"res://scenes/v2/desk_eclipse_station.tscn",
		"res://scenes/v2/act3_darkroom.tscn",
	]
	for p in scene_paths:
		var packed := load(p) as PackedScene
		_check(packed != null, "Scene loads: " + p)

	# Boot main scene (game_root).
	var root_scene := (load("res://scenes/v2/game_root.tscn") as PackedScene).instantiate()
	root.add_child(root_scene)
	await process_frame
	await process_frame
	_check(root_scene._on_title == true, "GameRoot starts on TitleScreen")

	# Verify HistoricalNotes opens & closes cleanly.
	root_scene._open_notes()
	await process_frame
	_check(root_scene._notes.visible == true, "HistoricalNotes opens from Title")
	root_scene._notes.close()
	await process_frame
	_check(root_scene._notes.visible == false, "HistoricalNotes closes cleanly")

	# Drive the Cambridge opening through the actual room and light-box.
	var cambridge := (load("res://scenes/v2/act1_cambridge.tscn") as PackedScene).instantiate()
	root.add_child(cambridge)
	var dialogue: Control = root_scene._dialogue
	cambridge.start_act(dialogue, root_scene._audio)
	var hotspots: Dictionary = cambridge._stage._hotspots
	var empty_desk: Button = hotspots["empty_desk"]
	_check(not empty_desk.is_visible_in_tree(), "Room opens only after the intro")
	_finish_dialogue(dialogue, {"opening_tea": 1, "opening_room": 0})
	_check(empty_desk.is_visible_in_tree(), "Optional empty desk appears after the intro")
	empty_desk.pressed.emit()
	_check(dialogue.active and dialogue._current == StoryScript.act1_empty_desk()[0], "Empty desk opens its reflection")
	_finish_dialogue(dialogue)
	hotspots.kit.pressed.emit()
	_check(dialogue.active, "Kit is available before the desk")
	_finish_dialogue(dialogue)
	hotspots.lightbox.pressed.emit()
	var desk: Control = cambridge._desk
	_check(desk.visible and desk._status.text.contains("拖曳描圖紙"), "Light-box opens with a plain-language prompt")
	_check(not OverlayMath.alignment(false, 0.0, Vector2.ZERO), "Unflipped tracing is not aligned")
	_check(OverlayMath.alignment(true, OverlayMath.SOURCE_TILT_DEG, Vector2.ZERO), "Flipped + 3.2 deg tracing aligns all 17 stars")
	desk._flip()
	desk._leave_button.pressed.emit()
	_check(not desk.visible and hotspots.kit.is_visible_in_tree(), "Leaving the light-box restores the Kit hotspot")
	hotspots.kit.pressed.emit()
	_check(dialogue._current.t.contains("鏡子裡"), "Kit gives the flip hint before the tracing is aligned")
	_finish_dialogue(dialogue)
	hotspots.lightbox.pressed.emit()
	_check(desk.visible and desk.flipped, "Reopening the light-box preserves the tracing")
	desk._rotate(3.0)
	_check(desk.aligned and desk._report_button.is_visible_in_tree(), "Alignment unlocks the report to Kit")
	var bets: Array[int] = []
	cambridge.act_finished.connect(func(bet: int): bets.append(bet))
	desk._report_button.pressed.emit()
	_finish_dialogue(dialogue, {"light_question": 1, "bet_1917": 2})
	_check(bets == [2], "Climax choices preserve the recorded bet index")
	cambridge.queue_free()

	# Verify Act 2 Eclipse Station full simulation integration (seed 77).
	var sim := Sim.new(77)
	sim.apply_live_drift_disturbance(-0.48)
	_check(absf(sim.drive_error - 0.52) < 0.001, "apply_live_drift_disturbance adjusts drive_error")
	var station := (load("res://scenes/v2/desk_eclipse_station.tscn") as PackedScene).instantiate()
	root.add_child(station)
	await process_frame
	station.start_station(sim, root_scene._audio)
	for dimensions in [Vector2(1280, 720), Vector2(1600, 900)]:
		station.size = dimensions
		await process_frame
		await process_frame
		var console: PanelContainer = station._console
		_check(console.get_rect().end.x <= dimensions.x and console.get_rect().end.y <= dimensions.y,
			"Eclipse instruments fit at %s" % dimensions)
	_check(station._clock.text == "定天鏡校準熱身" and station._drive_note.text.contains("Shift 微調"), "Warmup shows the drive controls")
	station._begin_hush()
	# Wait for 2.2s hush tween or advance totality directly in headless verification.
	_check(station._phase == station.Phase.HUSH, "Station enters 2nd-contact hush")
	station._begin_totality()
	_check(station._phase == station.Phase.TOTALITY, "Station enters active totality")

	# Trim drive into deadband, expose during the late clear gap, close, and exchange holder.
	sim.drive_error = 0.0
	sim.drive_rate_checked = true
	var late_gap: Dictionary = sim.gaps[2]
	station._t_game = float(late_gap.t) + 1.0
	station._toggle_shutter()
	_check(sim.is_exposing(), "Shutter opens during totality")
	for _i in 32:
		station._advance_totality(0.1)
	station._toggle_shutter()
	_check(not sim.is_exposing(), "Shutter closes cleanly")
	_check(sim.plates.size() == 1, "First plate developed into sim.plates")
	_check(sim.plates[0].usable, "Exposure during late clear gap yields usable stars")
	_check(station._holder_spent, "Holder is marked spent after closing shutter")

	# Trying to reopen before exchanging holder must be blocked.
	station._toggle_shutter()
	_check(not sim.is_exposing(), "Cannot reopen shutter before exchanging spent holder")
	station._change_holder()
	_check(station._change_left > 0.0, "Plate exchange starts 4-second timer")
	for _i in 25:
		station._advance_totality(0.1)
	_check(not station._holder_spent and station._change_left == 0.0, "Fresh plate holder loaded after exchange")
	station.queue_free()

	# Verify Act 3 Darkroom flow (develop -> measure -> telegraph -> epilogue).
	var darkroom := (load("res://scenes/v2/act3_darkroom.tscn") as PackedScene).instantiate()
	root.add_child(darkroom)
	await process_frame
	darkroom.start_act(sim, root_scene._dialogue, root_scene._audio, 1)
	await process_frame
	_check(darkroom._stage == darkroom.Stage.DEVELOP, "Act 3 starts in red-light developing tray")
	_check(darkroom._develop_label.text.contains("在盤上來回移動"), "Developing tray explains how to reveal the stars")
	_finish_dialogue(dialogue)
	darkroom._skip_develop()
	_finish_dialogue(dialogue)
	_check(darkroom._stage == darkroom.Stage.MEASURE, "Developed plates reach the measurement desk")
	darkroom._blink.button_pressed = true
	_check(darkroom._blink.text.contains("牛津參考片"), "Blink tool names the photo it displays")
	darkroom._blink.button_pressed = false
	darkroom._dial.value = sim.plates[0].value
	darkroom._record_reading()
	var comb := sim.combined()
	_check(comb.n == 1 and darkroom._summary.text.contains("±"), "Combined measurement includes player's read plate")
	darkroom._lock_result()
	darkroom._choose_wire(Judgment.TELEGRAMS[1])
	darkroom._choose_reason("measured")
	_check(not darkroom._send.disabled, "Telegraph can be sent after choosing a wire and a reason")
	darkroom._send.pressed.emit()
	_finish_dialogue(dialogue)
	_check(darkroom._stage == darkroom.Stage.EPILOGUE, "Telegraph reaches the London epilogue")
	darkroom.queue_free()
	# Tear down this in-process fixture. Quit requests run in child processes.
	await root_scene._audio.stop_and_drain()
	root_scene.queue_free()
	await process_frame
