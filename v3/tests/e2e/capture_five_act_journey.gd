extends SceneTree

const TITLE := preload("res://v3/director/scenes/title_cosmos.tscn")
# Keep the Act III scene cached so its deferred cloud volumes generate before the director instantiates it.
const PRINCIPE := preload("res://v3/acts/act3_principe/act3.tscn")
const SIZE := Vector2i(1920, 1080)
const FPS := 60
const HOLD_SECONDS := 0.5
const ECLIPSE_CENTER := 15
const ACTS := ["I", "II", "III", "IV", "V"]

var _output := OS.get_environment("EDD_CAPTURE_DIR")
var _movie := Engine.get_write_movie_path()
var _director: Node
var _receipt: FileAccess
var _frame := -1
var _eyepiece_reached := false


func _init() -> void:
	# Movie Maker reads these before SceneTree._initialize(), regardless of --resolution.
	ProjectSettings.set_setting("display/window/size/window_width_override", SIZE.x)
	ProjectSettings.set_setting("display/window/size/window_height_override", SIZE.y)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args.size() > 3 or (args.size() == 3 and args[2] not in ["en", "zh_TW"]):
		push_error("Usage: capture_five_act_journey.gd -- <commit> <receipt file> [<en|zh_TW>]")
		quit(1)
		return
	var locale := "en" if args.size() == 2 else args[2]
	print("CAPTURE staging")
	root.size = SIZE
	GameSettings.load_settings()
	_director = TITLE.instantiate()
	_director.save_path = GameSettings.settings_path()
	root.add_child(_director)
	_director.set_locale(locale)
	_receipt = FileAccess.open(_output.path_join("index.md"), FileAccess.WRITE)
	_receipt.store_line("# Five-act journey\n")
	_receipt.store_line("Commit `%s`\n" % args[0])
	_receipt.store_line("Launcher `%s`\n" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	_receipt.store_line("Godot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	_receipt.store_line("1920×1080 at 60 fps, locale %s, text scale %s, reduced motion %s.\n" % [
		TranslationServer.get_locale(), GameSettings.text_scale, "on" if GameSettings.reduced_motion else "off"])
	_receipt.store_line("Shipped fades (%.2f s) and cards (%.2f s). Act III runs at up to 120× through third contact, landing on the requested eclipse times. Receipt time is measured from the first captured title frame.\n" % [
		_director.fade_seconds, _director.card_seconds])
	if _movie.is_empty():
		_receipt.store_line("Movie omitted for disk budget. Each hand-off has a contiguous PNG sequence.\n")
	else:
		_receipt.store_line("[Whole journey movie](<%s>)\n" % _movie)

	RenderingServer.frame_post_draw.connect(func() -> void: _frame += 1)
	print("CAPTURE draw expected")
	await RenderingServer.frame_post_draw
	_save("title-start", "Title", "Fresh expedition")
	print("CAPTURE first frame saved")
	await create_timer(HOLD_SECONDS).timeout
	_director.get_node("%Begin").pressed.emit()
	await _capture_opening_card("act1-card", "I")
	while _director.phase == _director.Phase.INTERLUDE:
		await RenderingServer.frame_post_draw

	# Follow test_five_act_journey.gd's route. In the dome, let the shutter finish
	# before leaving Establishing so the open, lamp-on frame is in the journey.
	var dome: Node = _director.active_scene
	await dome.get_node("ShutterAnimation").animation_finished
	await RenderingServer.frame_post_draw
	_save("act1-lamp-on", "I", "Shutter fully open, lamp on; eye end, hour circle, cradle bearing and probe")
	await create_timer(HOLD_SECONDS).timeout
	_press_action(&"ui_accept")
	await create_timer(HOLD_SECONDS).timeout
	_save("act1-observation", "I", "First observation recorded")
	await create_timer(HOLD_SECONDS).timeout
	_press_action(&"ui_accept")
	await create_timer(HOLD_SECONDS).timeout
	_save("act1-complete", "I", "Dome observation complete")
	if not await _handoff(0):
		return

	# Voyage: tab to the chart, set the dividers, then finish the comparison.
	_press_action(&"ui_focus_next")
	_press_action(&"ui_focus_next")
	_press_action(&"ui_accept")
	await create_timer(HOLD_SECONDS).timeout
	_save("act2-chart", "II", "Chart open for the comparison")
	_press_action(&"ui_accept")
	await create_timer(HOLD_SECONDS).timeout
	_save("act2-complete", "II", "Chart comparison complete")
	if not await _handoff(1):
		return

	var eclipse: Node = _director.active_scene
	var cloud_state: String = ["Thinnest", "Thin", "Thick"][eclipse.cloud_state]
	_receipt.store_line("\nAct III uses one cloud preset throughout the title-driven journey, **%s**.\n" % cloud_state)
	for shot: Array in [
		["act3-c2-minus-1", "C2 − 1 s", eclipse.C2 - 1.0],
		["act3-mid-totality", "Mid-totality", (eclipse.C2 + eclipse.c3) * 0.5],
		["act3-c3", "C3", eclipse.c3],
	]:
		while eclipse._clock < shot[2]:
			# Land just past the target so the real _process crossing still completes the act at C3.
			Engine.time_scale = minf(120.0, (shot[2] - eclipse._clock + 0.00001) * FPS)
			await RenderingServer.frame_post_draw
		_save(shot[0], "III", "%s, %s cloud preset, C2 %+.3f s" % [shot[1], cloud_state, eclipse._clock])
	Engine.time_scale = 120.0
	await create_timer(2.0).timeout
	Engine.time_scale = 1.0
	# Let a frame at normal speed pass so the fade tween never sees the 120x delta.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not await _handoff(2):
		return

	var bench: Node = _director.active_scene.get_node("BenchMount/Bench")
	var rig: Node = bench.get_node("Rig")
	var instrument: Node = bench.get_node("Attachments/ComparatorBase/Comparator")
	await create_timer(HOLD_SECONDS).timeout
	await RenderingServer.frame_post_draw
	_save("act4-bench-entry", "IV", "Bench, hand and forearm, Plate W untouched", "Bench")
	_use_prop()
	await create_timer(0.6).timeout
	await _capture_eyepiece_move(rig)
	_turn_to(instrument, ECLIPSE_CENTER)
	_use_prop()
	await create_timer(0.0).timeout
	_turn_to(instrument, 0)
	await create_timer(HOLD_SECONDS + rig.DOLLY_SECONDS).timeout
	if not await _handoff(3):
		return

	_press_action(&"ui_accept")
	while _director._act_next.disabled or root.gui_get_focus_owner() != _director._act_next:
		await process_frame
	await RenderingServer.frame_post_draw
	_save("act5-seat-lit", "V", "Slide seated, screen lit, saved deflection on the board")
	await create_timer(HOLD_SECONDS).timeout
	_press_action(&"ui_accept")
	while _director.phase == _director.Phase.INTERLUDE:
		await process_frame
	await create_timer(HOLD_SECONDS).timeout
	if _director.phase != _director.Phase.TITLE or not _director.state.journey_completed \
			or _director.state.deflection_arcsec == null \
			or not is_equal_approx(_director.state.deflection_arcsec, 1.57):
		push_error("Journey capture did not return to title with the 1.57 arcsecond result")
		quit(1)
		return
	_receipt.close()
	var error := DirAccess.copy_absolute(_output.path_join("index.md"), args[1])
	if error != OK:
		push_error("Could not publish the journey receipt: %s" % error_string(error))
		quit(1)
		return
	print("CAPTURE done")
	quit()


func _capture_opening_card(label: String, act: String) -> void:
	while _director.phase == _director.Phase.INTERLUDE:
		await RenderingServer.frame_post_draw
		if _director._card.visible and _director._veil.color.a == 0.0:
			_save(label, act, "Opening card at full visibility")
			return


func _handoff(from: int) -> bool:
	var path := "handoff-%d" % (from + 1)
	var destination := from + 1
	var acts := "%s → %s" % [ACTS[from], ACTS[destination]]
	if _director._act_next.disabled:
		push_error("Continue is still locked at hand-off %s" % acts)
		quit(1)
		return false
	_director._act_next.pressed.emit()
	await RenderingServer.frame_post_draw
	if from == 3:
		var ledger: Node = _director.active_scene.get_node("BenchMount/Bench")._ledger
		var limb_reading := "換算至太陽邊緣 1.57″" if _director.state.locale == "zh_TW" else "At the Sun’s limb 1.57″"
		var pre_fade: Image
		var pre_fade_frame := -1
		while _director.phase == _director.Phase.INTERLUDE and _director._veil.color.a == 0.0:
			if float(ledger.page_faces.get_shader_parameter("ink_reveal")) == 1.0 \
					and ledger.layout.entry[2] == limb_reading:
				pre_fade = root.get_texture().get_image()
				pre_fade_frame = _frame
			await RenderingServer.frame_post_draw
		if pre_fade_frame != _frame - 1:
			push_error("The last frame before the Act IV fade must show the full limb reading")
			quit(1)
			return false
		_write_frame(pre_fade, pre_fade_frame, "act4-ledger-pre-fade", "IV",
			"Final frame before the outgoing fade", "Ledger")
		_save_ledger_crops(pre_fade, pre_fade_frame)
	_save(path + "-first", acts, "First frame of outgoing fade")
	while _director.phase == _director.Phase.INTERLUDE:
		await RenderingServer.frame_post_draw
		if _director.phase == _director.Phase.INTERLUDE and _movie.is_empty():
			_save(path + "-sequence", acts, "Outgoing scene and veil")
	if _director.phase != _director.Phase.JOURNAL:
		push_error("Continue did not open the journal at hand-off %s" % acts)
		quit(1)
		return false
	if _movie.is_empty():
		_save(path + "-sequence", ACTS[from], "Journal opens", "Journal")
	# Give the journal's page viewports a draw before taking the spread still.
	await RenderingServer.frame_post_draw
	_save(path + "-journal", ACTS[from], "Completed act's journal spread", "Journal")
	_director.get_node("ExpeditionJournal/BookAction").pressed.emit()

	var card_saved := false
	while _director.phase == _director.Phase.INTERLUDE:
		await RenderingServer.frame_post_draw
		if _director.phase == _director.Phase.ACT:
			break
		var card: bool = _director._card.visible
		if card and not card_saved and _director._veil.color.a == 0.0:
			_save(path + "-card", ACTS[destination], "Destination intertitle at full visibility")
			card_saved = true
		elif _movie.is_empty():
			_save(path + "-sequence", acts, "Card and veil" if card else "Scene and veil")
	if not card_saved or _director.phase != _director.Phase.ACT or _director.current_act != destination:
		push_error("Hand-off %s did not capture the intertitle and reach the destination act" % acts)
		quit(1)
		return false
	_save(path + "-last", ACTS[destination], "Last frame of incoming fade, destination ready")
	return true


func _capture_eyepiece_move(rig: Node) -> void:
	rig.pose_reached.connect(func(pose: StringName) -> void:
		if pose == &"Eyepiece":
			_eyepiece_reached = true)
	await RenderingServer.frame_post_draw
	_save("act4-pull-start", "IV", "Before reseating Plate W and moving", "Bench")
	_use_prop()
	var reseat_wait := create_timer(1.4)
	while reseat_wait.time_left > 0.0:
		await RenderingServer.frame_post_draw
		var view := "Bench"
		if rig._dolly != null:
			view = "Drum" if rig._settled else "Bench → Drum"
		_save("act4-pull", "IV", "Reseat and Bench → Drum", view)
	_use_prop()
	var pull_wait := create_timer(0.9)
	while not _eyepiece_reached:
		await RenderingServer.frame_post_draw
		if not _eyepiece_reached:
			_save("act4-pull", "IV", "Optical pull", "Drum → Eyepiece")
	_save("act4-pull-arrival", "IV", "Eyepiece arrival", "Eyepiece")
	for i in range(1, 3):
		await RenderingServer.frame_post_draw
		_save("act4-pull-settled-%d" % i, "IV", "Settled eyepiece frame %d of 2" % i, "Eyepiece")
	if pull_wait.time_left > 0.0:
		await pull_wait.timeout


func _save(label: String, act: String, state: String, view := "") -> void:
	var camera := root.get_camera_3d()
	if view.is_empty():
		view = str(camera.name) if camera else "Card (2D)"
	_write_frame(root.get_texture().get_image(), _frame, label, act, state, view)


func _write_frame(image: Image, frame: int, label: String, act: String, state: String, view: String) -> void:
	var path := _output.path_join("%06d-%s.png" % [frame, label])
	if image.get_size() != SIZE or image.save_png(path) != OK:
		push_error("Could not write native 1920×1080 frame %s (got %s)" % [path, image.get_size()])
		quit(1)
		return
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600, true)
	_receipt.store_line("- [%s](<%s>) · %s · %s · %s · frame %d (%.3f s) · %s JST" % [
		path.get_file(), path, act, state, view, frame, float(frame) / FPS, jst])


func _save_ledger_crops(image: Image, frame: int) -> void:
	for page in ["left", "right"]:
		var region := Rect2i(520, 338, 410, 355) if page == "left" else Rect2i(992, 410, 520, 255)
		var crop := image.get_region(region)
		crop.resize(region.size.x * 2, region.size.y * 2, Image.INTERPOLATE_NEAREST)
		var path := _output.path_join("act4-ledger-%s-2x.png" % page)
		if crop.save_png(path) != OK:
			push_error("Could not write ledger crop %s" % path)
			quit(1)
			return
		var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600, true)
		_receipt.store_line("- [%s](<%s>) · IV, %s page before fade · %s · frame %d · %s JST" % [
			path.get_file(), path, page, crop.get_size(), frame, jst])


func _use_prop() -> void:
	_press_key(KEY_TAB)
	_press_key(KEY_ENTER)


func _turn_to(instrument: Node, steps: int) -> void:
	var delta: int = steps - instrument.setting_steps
	var key := KEY_RIGHT if delta > 0 else KEY_LEFT
	for i in absi(delta):
		_press_key(key)


func _press_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)
