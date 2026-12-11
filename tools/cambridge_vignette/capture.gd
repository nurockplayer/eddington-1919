extends "res://tests/test_v2_e2e.gd"

var _out := OS.get_environment("EDD_CAPTURE_DIR")
var _stamp: String


func _run() -> void:
	print("CAPTURE staging")
	root.get_node("TestGuard").require_script_error_checks()
	var args := OS.get_cmdline_user_args()
	var mode := args[0]
	var benchmark := mode == "perf"
	var pixels := Vector2i(1280, 720) if mode == "ja" else Vector2i(1920, 1080)
	assert(RenderingServer.get_current_rendering_method() == "forward_plus", "Forward+ is required")
	Engine.time_scale = 8.0
	assert(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK)
	await scene_changed
	_stages = current_scene.get_node("StageContainer")
	_dialogue = current_scene.get_node("DialogueBar")
	_curtain = current_scene.get_node("FadeCurtain")
	if not await _press(_stages, L.t("v2.title.start_journey")) \
		or not await _arrive("Title → Cambridge", "act1_cambridge") \
		or not await _finish_dialogue("Cambridge opening"):
		quit(1)
		return
	Engine.time_scale = 1.0
	var act = current_scene._stage
	var hotspot: Button = act._lightbox_hotspot
	var desk: Control = act._desk
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(45, 60)
	root.push_input(motion, true)
	for frame in 15:
		await process_frame
	assert(root.get_texture().get_image().get_size() == pixels, "Capture must use the requested backing resolution")
	_stamp = Time.get_datetime_string_from_system(false, true) + " JST"
	print("CAPTURE draw expected")

	if benchmark:
		if args[1] == "baseline":
			await _still("main-idle.png")
		await _measure(act, args[1] == "lamp-off")
		print("CAPTURE first frame saved")
	elif mode == "clip":
		hotspot.release_focus()
		var frames := FileAccess.open(args[2], FileAccess.WRITE)
		assert(frames != null, "Could not open the RGB capture stream")
		for frame in 630:
			if frame == 150:
				hotspot.grab_focus()
			elif frame == 294:
				_joy(JOY_BUTTON_A)
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			assert(frames.store_buffer(image.get_data()), "Could not write the RGB capture frame")
			if frame == 0:
				assert(image.save_png(_out.path_join("clip-start.png")) == OK)
				print("CAPTURE first frame saved")
			await process_frame
		frames.close()
		assert(desk._actions.get_child(0).has_focus(), "Desk control must receive focus in the clip")
	elif mode == "ja":
		assert(L.current() == "ja" and is_equal_approx(GameSettings.text_scale, 1.2))
		await _still("ja-focus.png")
		print("CAPTURE first frame saved")
		_joy(JOY_BUTTON_A)
		if not await _expect("Desk receives focus", desk._actions.get_child(0).has_focus):
			quit(1)
			return
		await _still("ja-close.png")
	else:
		assert(GameSettings.reduced_motion)
		_joy(JOY_BUTTON_A)
		assert(desk._actions.get_child(0).has_focus(), "Reduced motion should land immediately")
		await _still("reduced-close.png")
		print("CAPTURE first frame saved")

	FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE).store_string(JSON.stringify({
		"locale": L.current(), "text_scale": GameSettings.text_scale,
		"reduced_motion": GameSettings.reduced_motion, "time": _stamp,
		"pixels": [pixels.x, pixels.y],
	}))
	await current_scene._audio.stop_and_drain()
	print("CAPTURE done")
	quit()


func _still(file: String) -> void:
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(_out.path_join(file)) == OK)


func _measure(act: Control, lamp_off: bool) -> void:
	if lamp_off:
		act._lamp.enabled = false
		act._lamp.get_parent().get_child(-2).hide()
	var results := {"idle": _p95()}
	_joy(JOY_BUTTON_A)
	var desk: Control = act._desk
	if act.has_method("_set_approach"):
		# Sample the same camera path for every pair independently of host pacing.
		act._approach.kill()
		results["dolly"] = _p95(act._set_approach)
		act._set_approach(1.0)
	else:
		# Main cuts directly to the desk. That destination is its transition cost.
		results["dolly"] = _p95()
	_key(KEY_L)
	var pane: Rect2 = desk._glass()
	desk._loupe.position = pane.get_center() - desk._loupe.size * 0.5
	for frame in 3:
		await process_frame
	desk._loupe.position = pane.get_center() - desk._loupe.size * 0.5
	results["loupe"] = _p95()
	FileAccess.open(_out.path_join("p95.json"), FileAccess.WRITE).store_string(JSON.stringify(results))


func _p95(pose := Callable()) -> float:
	for i in 24:
		RenderingServer.force_draw(false)
	var samples := PackedFloat64Array()
	for i in 180:
		if pose.is_valid():
			pose.call(0.5 - 0.5 * cos(PI * float(i % 52) / 51.0))
		var start := Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		samples.append((Time.get_ticks_usec() - start) / 1000.0)
	samples.sort()
	return samples[170]
