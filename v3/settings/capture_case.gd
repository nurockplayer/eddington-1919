extends SceneTree

const CASE := preload("res://v3/settings/scenes/settings_case.tscn")
const SIZE := Vector2i(1920, 1080)

var output := OS.get_environment("EDD_CAPTURE_DIR")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	var args := OS.get_cmdline_user_args()
	var review_dir := args[1]
	var result := DirAccess.make_dir_recursive_absolute(review_dir)
	if result != OK:
		_fail(review_dir, result)
		return
	var receipt := FileAccess.open(output.path_join("index.md"), FileAccess.WRITE)
	if receipt == null:
		_fail("index.md", FileAccess.get_open_error())
		return
	receipt.store_line("# Settings case\n")
	receipt.store_line("Commit `%s`" % args[0])
	receipt.store_line("\nLauncher `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.store_line("\nGodot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))

	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	var viewport := SubViewport.new()
	root.add_child(container)
	container.add_child(viewport)
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	print("CAPTURE draw expected")
	var first := true
	for locale in ["en", "zh_TW"]:
		for scale in [1.0, 1.2]:
			GameSettings.language = locale
			GameSettings.text_scale = scale
			result = GameSettings.save_settings()
			if result != OK:
				_fail("isolated GameSettings", result)
				return
			var case := CASE.instantiate()
			viewport.add_child(case)
			for frame in 26:
				await RenderingServer.frame_post_draw
			var name := "settings-case-%s-%.1f.png" % [locale, scale]
			var path := output.path_join(name)
			result = viewport.get_texture().get_image().save_png(path)
			if result == OK:
				result = DirAccess.copy_absolute(path, review_dir.path_join(name))
			if result != OK:
				_fail(path, result)
				return
			if first:
				print("CAPTURE first frame saved")
				first = false
			receipt.store_line("- [%s](%s) — case open, locale %s, text_scale %.1f, reduced_motion %s, %d×%d, %s JST" %
				[name, name, locale, scale, GameSettings.reduced_motion, SIZE.x, SIZE.y,
				Time.get_datetime_string_from_system(false, true)])
			case.free()

	receipt.close()
	result = DirAccess.copy_absolute(output.path_join("index.md"), review_dir.path_join("index.md"))
	if result != OK:
		_fail("index.md", result)
		return
	print("CAPTURE done")
	quit()


func _fail(path: String, result: Error) -> void:
	printerr("CAPTURE ERROR: %s: %s" % [path, error_string(result)])
	quit(1)
