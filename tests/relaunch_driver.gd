class_name V2RelaunchDriver
extends SceneTree
## --main-loop lets Godot boot the configured main scene with normal player saves and locale.

const GameRoot := preload("res://scripts/v2/game_root.gd")
const Sim := preload("res://scripts/eclipse_sim.gd")
const FULL_BEND := 2
const RESOLUTION := Vector2i(1280, 720)

var _game: GameRoot
var _window: Window


func _init() -> void:
	if OS.get_cmdline_user_args()[0] in ["video-fullscreen", "video-windowed"]:
		# Headless cannot display fullscreen. Send the game's normal startup calls
		# to a hidden Godot Window and read its mode and size back from Godot.
		_window = Window.new()
		_window.hide()
		_window.mode = Window.MODE_MINIMIZED
		GameSettings.video_call = func(method: StringName, values: Array) -> void:
			_window.callv(String(method).trim_prefix("window_"), values)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_game = current_scene as GameRoot
	if not _require(_game != null and _at("title_screen"), "Configured main scene starts at the title"):
		return
	var save_root := OS.get_environment("EDD_SETTINGS_PATH").get_base_dir()
	if not _require(OS.get_user_data_dir().begins_with(save_root + "/"), "user:// is isolated for this case"):
		return
	var args := OS.get_cmdline_user_args()
	match args[0]:
		"journey-save":
			if not await _save_journey():
				return
			_game._toggle_pause()
			_press(_game._pause, L.t("v2.pause.quit"))
			return
		"journey-continue":
			if not await _reach_archive(args[1]):
				return
			_game._toggle_pause()
			_press(_game._pause, L.t("v2.pause.quit"))
			return
		"journey-archive-continue":
			if not await _finish_journey(args[1]):
				return
			_game._toggle_pause()
			_press(_game._pause, L.t("v2.pause.quit"))
			return
		"journey-complete":
			if not _require(_button(_game._stage, L.t("v2.title.start_journey")) != null
					and _button(_game._stage, L.t("v2.title.continue_principe")) == null
					and _button(_game._stage, L.t("v2.title.continue_darkroom")) == null
					and _button(_game._stage, L.t("v2.title.continue_sobral")) == null,
					"Completed journey no longer offers Continue after relaunch"):
				return
			print("UX-03 PASS: resumed the Príncipe checkpoint and cleared Continue after London")
		"video-save":
			if not await _open_pause_settings():
				return
			_select(_game._resolution_option, GameSettings.RESOLUTIONS.find(RESOLUTION))
			_select(_game._display_mode_option, 1)
			_game._settings_done.pressed.emit()
			_press(_game._pause, L.t("v2.pause.quit"))
			return
		"video-fullscreen", "video-windowed":
			if not _verify_video(args[0] == "video-fullscreen"):
				return
		"live-video-save":
			await _save_live_video()
			return
		"live-video-relaunch":
			if not await _expect_live_window("Relaunch", DisplayServer.WINDOW_MODE_WINDOWED, RESOLUTION):
				return
			print("UX-04 PASS: the relaunched game window is windowed at 1280 × 720")
		_:
			_require(false, "Unknown relaunch phase: " + args[0])
			return
	_press(_game._stage, L.t("v2.title.quit"))


func _save_journey() -> bool:
	if not _press(_game._stage, L.t("v2.title.start_journey")) or not await _arrive("act1_cambridge"):
		return false
	_finish_dialogue()
	if not _press(_game._stage, "◆ " + L.t("v2.cambridge.hotspot.lightbox")):
		return false
	var desk = _game._stage._desk
	desk._flip()
	for step in 6:
		desk._rotate(0.5)
	if not _press(desk, L.t("v2.cambridge.lightbox.report")):
		return false
	_finish_dialogue()
	if not _press(desk, L.t("v2.cambridge.deflection.continue")):
		return false
	_finish_dialogue()
	if not await _arrive("interlude_voyage"):
		return false
	for card in 5:
		if not _press(_game._stage, L.t("v2.voyage.continue")):
			return false
		while _game._stage._turning and not _game._transitioning:
			await process_frame
	if not await _arrive("act2_principe"):
		return false
	if not _require(_game._bet_1917 == FULL_BEND and _game._from_cambridge, "Cambridge records the full-bend prediction and journey route"):
		return false
	print("RELAUNCH_CHECKPOINT " + _checkpoint_state())
	_finish_dialogue()
	return true


func _reach_archive(expected: String) -> bool:
	if not _press(_game._stage, L.t("v2.title.continue_principe")) or not await _arrive("act2_principe"):
		return false
	var restored := _checkpoint_state()
	if not _require(restored == expected, "Continue restores %s (got %s)" % [expected, restored]):
		return false
	print("RELAUNCH_RESTORED " + restored)
	_finish_dialogue()
	if not _press(_game._stage, "◆ " + L.t("v2.principe.hotspot.coelostat")):
		return false
	# Fast-forward the observation without exposing a plate, then send the no-results wire.
	var station: Control = _game._stage._station
	if not _press(station, L.t("v2.station.warmup.skip")):
		return false
	while station._phase != station.Phase.TOTALITY:
		await process_frame
	var duration := Sim.TOTALITY_S / Sim.TIME_SCALE
	station._process(duration * (2.0 if GameSettings.slower_totality else 1.0))
	while not _game._dialogue.active:
		await process_frame
	_finish_dialogue()
	if not await _arrive("act3_darkroom"):
		return false
	_finish_dialogue()
	if not (_press(_game._stage, "CLOUD. NO RESULTS.")
			and _press(_game._stage, L.t("v2.telegram.reason.no_plate"))
			and _press(_game._stage, L.t("v2.telegram.form.send"))):
		return false
	while not _game._dialogue.active:
		await process_frame
	_finish_dialogue()
	return _require(_button(_game._stage, L.t("v2.sobral.continue")) != null, "The telegram opens Sobral before London")


func _finish_journey(expected: String) -> bool:
	if not _press(_game._stage, L.t("v2.title.continue_sobral")) or not await _arrive("act3_darkroom"):
		return false
	if not _require(_checkpoint_state() == expected and _game._stage._telegram.id == "none"
			and _game._stage._reason_id == "uncertain", "Archive relaunch restores the journey and cable choices"):
		return false
	if not _press(_game._stage, L.t("v2.sobral.continue")):
		return false
	_finish_dialogue()
	if not _press(_game._stage, L.t("v2.london.newspaper_control")):
		return false
	var newspaper: Control = _game._stage._page.get_node("Newspaper")
	var captions := newspaper.find_children("*", "Label", true, false).map(func(label): return label.text)
	var result := L.t("v2.london.own") % L.t("v2.london.no_reading")
	var cable := "CLOUD. NO RESULTS." if L.current() == "en" else L.t("v2.telegram.gloss.none")
	return _require(newspaper.visible and result in captions and (L.t("v2.london.cable") % cable) in captions,
		"London preserves the result and cable after the Sobral relaunch")


func _open_pause_settings() -> bool:
	if not _press(_game._stage, L.t("v2.title.start_journey")) or not await _arrive("act1_cambridge"):
		return false
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await process_frame
	if not _press(_game._pause, L.t("v2.menu.settings")):
		return false
	return _require(_game._settings.is_visible_in_tree(), "Pause-menu Settings opens the Settings panel")


func _save_live_video() -> void:
	if not _require(DisplayServer.get_name() != "headless", "UX-04 needs a real game window"):
		return
	if not await _open_pause_settings():
		return
	_select(_game._display_mode_option, 1)
	if not await _expect_live_window("Settings: fullscreen", DisplayServer.WINDOW_MODE_FULLSCREEN):
		return
	_select(_game._display_mode_option, 0)
	if not await _expect_live_window("Settings: windowed", DisplayServer.WINDOW_MODE_WINDOWED):
		return
	_select(_game._resolution_option, GameSettings.RESOLUTIONS.find(RESOLUTION))
	if not await _expect_live_window("Settings: resize", DisplayServer.WINDOW_MODE_WINDOWED, RESOLUTION):
		return
	_game._settings_done.pressed.emit()
	_press(_game._pause, L.t("v2.pause.quit"))


func _expect_live_window(phase: String, mode: DisplayServer.WindowMode, size := Vector2i.ZERO) -> bool:
	# macOS reports the requested mode before its fullscreen animation finishes.
	var settle_until := Time.get_ticks_msec() + (1000 if size == Vector2i.ZERO else 0)
	while Time.get_ticks_msec() < settle_until:
		await process_frame
	var deadline := settle_until + 5000
	while Time.get_ticks_msec() < deadline:
		var actual_mode := DisplayServer.window_get_mode()
		var actual_size := DisplayServer.window_get_size()
		if actual_mode == mode and (size == Vector2i.ZERO or actual_size == size):
			print("%s: live game window mode=%s size=%s" % [phase, actual_mode, actual_size])
			return true
		await process_frame
	var expected_size := "" if size == Vector2i.ZERO else " at %s" % size
	return _require(false, "%s: expected live window mode %s%s (got mode %s at %s)" % [
		phase, mode, expected_size, DisplayServer.window_get_mode(), DisplayServer.window_get_size()])


func _verify_video(fullscreen: bool) -> bool:
	var applied_mode := _window.mode
	var applied_size := _window.size
	GameSettings.video_call = GameSettings._window_call
	_window.free()
	var mode := Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	if not _require(GameSettings.resolution == RESOLUTION and applied_mode == mode,
			"Startup restores %s and applies mode %d (got %s, mode %d)" % [RESOLUTION, mode, GameSettings.resolution, applied_mode]):
		return false
	# Fullscreen uses the display size. The saved size is applied on a windowed boot.
	if not fullscreen and not _require(applied_size == RESOLUTION, "Startup applies the saved window size (got %s)" % applied_size):
		return false
	print("RELAUNCH_VIDEO resolution=%dx%d mode=%d%s" % [GameSettings.resolution.x,
		GameSettings.resolution.y, applied_mode, "" if fullscreen else " window_size=%s" % applied_size])
	if not _press(_game._stage, L.t("v2.menu.settings")):
		return false
	if not _require(_game._settings.visible and _game._display_mode_option.selected == int(fullscreen)
			and _game._resolution_option.get_item_text(_game._resolution_option.selected) == "1280 × 720",
			"Settings shows the saved display mode and resolution"):
		return false
	if fullscreen:
		_select(_game._display_mode_option, 0)
	else:
		print("UX-04 PASS: fullscreen and windowed startup restore the saved Settings selections")
	_game._settings_done.pressed.emit()
	return true


func _checkpoint_state() -> String:
	return "prediction=%d cambridge=%s seed=%d" % [_game._bet_1917, _game._from_cambridge, _game._sim.run_seed]


func _arrive(stage: String) -> bool:
	while _game._transitioning:
		await process_frame
	return _require(_at(stage), "Reached " + stage)


func _at(stage: String) -> bool:
	return _game._stage.scene_file_path == "res://scenes/v2/%s.tscn" % stage


func _finish_dialogue() -> void:
	var dialogue = _game._dialogue
	while dialogue.active:
		dialogue._advance_or_reveal()
		if dialogue.active and not dialogue._revealing and not dialogue._choice_buttons.is_empty():
			var index := FULL_BEND if dialogue._current.get("key") == "bet_1917" else 0
			dialogue._choice_buttons[index].pressed.emit()


func _select(option: OptionButton, index: int) -> void:
	option.select(index)
	option.item_selected.emit(index)


func _button(scope: Node, caption: String) -> Button:
	for button: Button in scope.find_children("*", "Button", true, false):
		if button.text.begins_with(caption) and button.is_visible_in_tree() and not button.disabled and button.can_process():
			return button
	return null


func _press(scope: Node, caption: String) -> bool:
	var button := _button(scope, caption)
	if not _require(button != null, "Available button: " + caption):
		return false
	button.pressed.emit()
	return true


func _require(ok: bool, message: String) -> bool:
	if not ok:
		printerr("FAIL: " + message)
		quit(1)
	return ok
