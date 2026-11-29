extends SceneTree


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var result := change_scene_to_file(scene)
	if result != OK:
		push_error("Cannot start the project scene: " + error_string(result))
		quit(1)
		return
	await scene_changed
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var output := OS.get_cmdline_user_args()[0]
	result = image.save_png(output.path_join("title.png"))
	if result != OK:
		push_error("Cannot save the title frame: " + error_string(result))
		quit(1)
		return
	var summary := FileAccess.open(output.path_join("benchmark.json"), FileAccess.WRITE)
	summary.store_string(JSON.stringify({
		"godot": Engine.get_version_info().string,
		"renderer": RenderingServer.get_video_adapter_name(),
		"viewport": [image.get_width(), image.get_height()],
		"bookmarks": [{"bookmark": "title"}],
	}))
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
