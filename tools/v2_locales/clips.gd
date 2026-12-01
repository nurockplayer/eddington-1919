extends "res://tools/v2_locales/capture.gd"
## Capture and check the three LOC-02 defect states on the usable-plate route.

var _layout_passed := true


func _run() -> void:
	print("CAPTURE staging")
	Engine.time_scale = 8.0
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var catalog := load("res://locale/%s.po" % L.current()) as Translation
	var passed := await _play_route(catalog, true)
	await current_scene._audio.stop_and_drain()
	if passed and _layout_passed and _frames == 3:
		print("CAPTURE done")
		quit()
	else:
		printerr("LOC-02 failed after %d of 3 states" % _frames)
		quit(1)


func _observe(state := "") -> void:
	if state not in ["cambridge-hotspots", "principe-debrief", "measurement"]:
		return
	await process_frame
	match state:
		"cambridge-hotspots":
			var hotspots := _stages.find_children("Hotspot_*", "Button", true, false)
			var stage: Control = hotspots[0].get_parent()
			var safe := stage.get_global_rect().grow(-7.0)
			var fits := true
			for hotspot: Button in hotspots:
				fits = safe.encloses(hotspot.get_global_rect()) and fits
			_layout_passed = _check(fits, "D2: all Cambridge chips fit with a margin") and _layout_passed
		"principe-debrief":
			var safe := _dialogue.get_global_rect().grow(-8.0)
			var choices: Array[Button] = _dialogue._choice_buttons
			var fits := choices.size() == 3 and safe.encloses(_dialogue._dock.get_global_rect())
			for choice in choices:
				fits = safe.encloses(choice.get_global_rect()) and fits
			_layout_passed = _check(fits, "D1: dialogue and all three choices fit with a margin") and _layout_passed
		"measurement":
			var fits := true
			for status: Label in current_scene._stage._statuses:
				var card: Control = status.get_parent().get_parent().get_parent()
				var scroll: Control = card.get_parent().get_parent()
				var card_rect := card.get_global_rect()
				var panel_rect := scroll.get_global_rect()
				fits = fits and status.get_line_count() == 1 and status.get_minimum_size().x <= status.size.x
				fits = fits and card_rect.position.x >= panel_rect.position.x and card_rect.end.x <= panel_rect.end.x
			_layout_passed = _check(fits, "D3: plate statuses fit on one line and cards fit the panel width") and _layout_passed
	if DisplayServer.get_name() != "headless":
		if _frames == 0:
			print("CAPTURE draw expected")
		await RenderingServer.frame_post_draw
		var path := _out.path_join(state + ".png")
		assert(root.get_texture().get_image().save_png(path) == OK, "Could not write " + path)
		if _frames == 0:
			print("CAPTURE first frame saved")
	_frames += 1
