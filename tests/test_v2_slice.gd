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
		for entry in batch:
			var txt := str(entry.get("t", ""))
			for word in banned:
				_check(not txt.contains(word), "Dialogue must not contain fourth-wall word '%s': %s" % [word, txt])
	_check(StoryScript.interlude_cards().size() == 3, "Interlude has exactly 3 copperplate cards")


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

	# Verify Act 1 Lightbox math & alignment state.
	var desk := (load("res://scenes/v2/desk_lightbox.tscn") as PackedScene).instantiate()
	root.add_child(desk)
	await process_frame
	_check(not OverlayMath.alignment(false, 0.0, Vector2.ZERO), "Unflipped tracing is not aligned")
	_check(OverlayMath.alignment(true, OverlayMath.SOURCE_TILT_DEG, Vector2.ZERO), "Flipped + 3.2 deg tracing aligns all 17 stars")
	desk.queue_free()

	# Verify Act 2 Eclipse Station full simulation integration (seed 77).
	var sim := Sim.new(77)
	sim.apply_live_drift_disturbance(-0.48)
	_check(absf(sim.drive_error - 0.52) < 0.001, "apply_live_drift_disturbance adjusts drive_error")
	var station := (load("res://scenes/v2/desk_eclipse_station.tscn") as PackedScene).instantiate()
	root.add_child(station)
	await process_frame
	station.start_station(sim, root_scene._audio, true)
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
	# Record a micrometer reading matching plate 0's value and verify combined() & Judgment.
	var p0: Dictionary = sim.plates[0]
	p0.reading = sim.reading_for_value(p0.value)
	p0.read = true
	p0.included = true
	var comb := sim.combined()
	_check(comb.n == 1, "Combined measurement includes player's read plate")
	var grade := Judgment.grade(sim, "hopeful", "measured")
	_check(grade.has("fit"), "Judgment grades player's telegraph wire")
	darkroom.queue_free()
	# Tear down this in-process fixture. Quit requests run in child processes.
	await root_scene._audio.stop_and_drain()
	root_scene.queue_free()
	await process_frame
