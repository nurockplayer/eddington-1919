extends "res://tests/test_v2_e2e.gd"
## Windowed launcher entry point for the twelve LOC-02 capture states.

var _out := OS.get_environment("EDD_CAPTURE_DIR")
var _frames := 0


func _run() -> void:
	print("CAPTURE staging")
	Engine.time_scale = 8.0
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var catalog := load("res://locale/%s.po" % L.current()) as Translation
	var passed := await _play_route(catalog, true)
	await current_scene._audio.stop_and_drain()
	if passed and _frames == 12:
		print("CAPTURE done")
		quit()
	else:
		printerr("Capture route failed after %d of 12 states" % _frames)
		quit(1)


func _observe(state := "") -> void:
	if state.is_empty() or state in ["cambridge-hotspots", "voyage-deflection", "principe-debrief"]:
		return
	await process_frame
	if _frames == 0:
		print("CAPTURE draw expected")
	await RenderingServer.frame_post_draw
	_frames += 1
	var path := _out.path_join("%02d-%s.png" % [_frames, state])
	assert(root.get_texture().get_image().save_png(path) == OK, "Could not write " + path)
	if _frames == 1:
		print("CAPTURE first frame saved")


func _press(scope: Node, caption: String) -> bool:
	# Capture the screen even if 720p layout places a control outside the viewport.
	var button := _button(scope, caption)
	if not _check(button != null, "Available button: " + caption):
		return false
	button.pressed.emit()
	return true
