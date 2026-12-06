extends SceneTree

const DOME := preload("act1_dome.tscn")
const Settings := preload("res://scripts/settings.gd")
const SIZE := Vector2i(1920, 1080)

var viewport := SubViewport.new()
var output := OS.get_environment("EDD_CAPTURE_DIR")
var receipt: FileAccess
var failed := false


static func receipt_path_for_attempt(attempt_dir: String) -> String:
	return attempt_dir.path_join("index.md")


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	print("CAPTURE staging")
	var receipt_path := receipt_path_for_attempt(output)
	DirAccess.make_dir_recursive_absolute(receipt_path.get_base_dir())
	receipt = FileAccess.open(receipt_path, FileAccess.WRITE)
	if receipt == null:
		printerr("Cannot write capture receipt: ", receipt_path)
		quit(1)
		return
	Settings.load_settings()
	TranslationServer.set_locale(Settings.language)
	receipt.store_line("# Act 1 Cambridge dome")
	receipt.store_line("")
	receipt.store_line("Command: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.store_line("")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	root.add_child(container)
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)

	var dome = DOME.instantiate()
	viewport.add_child(dome)
	var animator := dome.get_node("ShutterAnimation") as AnimationPlayer
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.seek(dome.OPEN_SECONDS, true)
	print("CAPTURE draw expected")
	await _save("wide-a-moonless-on", "1918-01-12 20:45 GMT, open, desk lamp on")
	if not failed:
		print("CAPTURE first frame saved")
	dome.show_pose("ArmLength")
	await _save("b-orrery-slot", "January, empty orrery slot")
	dome.show_pose("Slit")
	await _save("c-hyades-slit", "January, open")
	dome.show_pose("Opening")
	for second in dome.OPEN_SECONDS + 1:
		animator.seek(second, true)
		await _save("d-opening-%02ds" % second, "January, opening at %d s" % second)
	dome.show_pose("Desk")
	dome.dim_lamp()
	await _save("wide-b-moonless-down", "1918-01-12 20:45 GMT, open, desk lamp turned down")
	dome.free()

	var moonlit = DOME.instantiate()
	moonlit.moonlit = true
	viewport.add_child(moonlit)
	animator = moonlit.get_node("ShutterAnimation") as AnimationPlayer
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.seek(moonlit.OPEN_SECONDS, true)
	await _save("wide-c-moonlit-on", "1918-02-18 19:15 GMT, open, desk lamp on")
	receipt.close()
	if not failed:
		print("CAPTURE done")
	quit(int(failed))


func _save(label: String, state: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var path := output.path_join(label + ".png")
	if image.get_size() != SIZE or image.save_png(path) != OK:
		failed = true
		printerr("Could not save native 1920x1080 still: ", path)
		return
	var time := Time.get_datetime_string_from_system(false, true)
	receipt.store_line("- [%s](<%s>) — %s, 1920×1080, locale %s, text_scale %s, reduced_motion %s, %s JST" %
		[label, path, state, TranslationServer.get_locale(), Settings.text_scale, Settings.reduced_motion, time])
