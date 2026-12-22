extends SceneTree

var _out := OS.get_environment("EDD_CAPTURE_DIR")
var _first := true
var _rows: PackedStringArray


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	root.gui_embed_subwindows = true
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var game := current_scene
	game._open_settings()
	var overlay: Control = game._settings
	var slider: HSlider = overlay.find_children("*", "HSlider", true, false)[0]
	var checked: CheckBox = overlay.find_children("*", "CheckBox", true, false)[0]
	var option: OptionButton = game._language_option
	checked.button_pressed = true
	print("CAPTURE draw expected")
	for locale in ["en", "ja"]:
		game._set_language(L.LOCALES.find(locale))
		for dimensions in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
			var scale := 1.2 if dimensions.y == 720 else 1.0
			game._set_text_scale(GameSettings.TEXT_SCALES.find(scale))
			root.size = dimensions
			DisplayServer.window_set_position(Vector2i(0, 0))
			await process_frame
			await process_frame
			slider.grab_focus()
			await _save("slider-focus", locale, dimensions, scale)
			checked.grab_focus()
			await _save("checked-box", locale, dimensions, scale)
			option.grab_focus()
			option.show_popup()
			var popup := option.get_popup()
			popup.set_focused_item(option.selected)
			await _save("option-popup", locale, dimensions, scale)
			popup.hide()
	var receipt := FileAccess.open(_out.path_join("frames.tsv"), FileAccess.WRITE)
	receipt.store_string("\n".join(_rows) + "\n")
	receipt.close()
	await game._audio.stop_and_drain()
	print("CAPTURE done")
	quit()


func _save(state: String, locale: String, dimensions: Vector2i, scale: float) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_size() == dimensions, "Unexpected window capture dimensions %s" % [image.get_size()])
	var filename := "%s-%dp-%s.png" % [locale, dimensions.y, state]
	assert(image.save_png(_out.path_join(filename)) == OK)
	_rows.append("%s\t%s\t%s\t%dx%d\t%.1f\t%s\t%s JST" % [
		filename, state, locale, dimensions.x, dimensions.y, scale, GameSettings.reduced_motion,
		Time.get_datetime_string_from_system(false, true)])
	if _first:
		_first = false
		print("CAPTURE first frame saved")
