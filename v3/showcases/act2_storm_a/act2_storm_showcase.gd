extends SceneTree

const Cabin := preload("res://v3/showcases/act2_storm_a/cabin.gd")
const SIZE := Vector2i(1920, 1080)
const CAPTURE_LOCK := ".anselm-capture-in-progress"

class Keyboard extends Node:
	var key_handler: Callable

	func _unhandled_key_input(event: InputEvent) -> void:
		var key := event as InputEventKey
		if key != null and key.pressed and not key.echo:
			key_handler.call(key.keycode)


var cabin: Cabin
var render_view := SubViewport.new()
var overlay := CanvasLayer.new()
var state := Label.new()
var capture_dir := ""
var capturing := false


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	var option := args.find("--capture-dir")
	if option != -1:
		if option + 1 == args.size():
			push_error("--capture-dir requires a destination path")
			quit(2)
			return
		capture_dir = args[option + 1]
	if DisplayServer.get_name() == "headless":
		push_error("The Anselm showcase needs a Forward+ window. Run test_showcase.gd for headless checks.")
		quit(2)
		return
	root.title = "RMS Anselm · North Atlantic, March 1919"
	render_view.size = SIZE
	render_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	render_view.msaa_3d = Viewport.MSAA_2X
	root.add_child(render_view)
	cabin = Cabin.new()
	render_view.add_child(cabin)

	var display := TextureRect.new()
	display.texture = render_view.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	_build_controls()
	var keyboard := Keyboard.new()
	keyboard.key_handler = handle_key
	root.add_child(keyboard)
	if not capture_dir.is_empty():
		await _capture(capture_dir)


func _build_controls() -> void:
	var bar := PanelContainer.new()
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color(0.028, 0.040, 0.051, 0.85)
	shade.border_color = Color("#967852")
	shade.border_width_top = 1
	shade.content_margin_left = 22.0
	shade.content_margin_right = 22.0
	shade.content_margin_top = 9.0
	shade.content_margin_bottom = 12.0
	bar.add_theme_stylebox_override("panel", shade)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.position.y -= 22.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	bar.add_child(column)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state.add_theme_color_override("font_color", Color("#eed8b6"))
	state.add_theme_font_size_override("font_size", 19)
	column.add_child(state)
	var keys := Label.new()
	keys.text = "1–5  Cameras     G  Prism     T  Lightning     M  Reduced motion     F12  Capture"
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.add_theme_color_override("font_color", Color("#b9c4c9"))
	keys.add_theme_font_size_override("font_size", 13)
	column.add_child(keys)
	_update_controls()


func _update_controls() -> void:
	var motion := "    ·    Reduced motion" if cabin.reduced_motion else ""
	state.text = "%s    ·    %s%s" % [Cabin.PRESETS[cabin.preset_index][0], cabin.deflection_text(), motion]


func handle_key(key: Key) -> void:
	if capturing:
		return
	match key:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			cabin.select_preset(key - KEY_1)
		KEY_G:
			cabin.einstein = not cabin.einstein
		KEY_M:
			cabin.reduced_motion = not cabin.reduced_motion
		KEY_T:
			cabin.trigger_storm()
		KEY_F12:
			var stamp := Time.get_datetime_string_from_system(true).replace(":", "")
			await _capture("user://act2-storm-captures/%sZ-%d" % [stamp, OS.get_process_id()])
	_update_controls()


static func _prepare_capture_directory(absolute: String) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(absolute)
	if err != OK:
		return err
	var lock_path := absolute.path_join(CAPTURE_LOCK)
	err = DirAccess.make_dir_absolute(lock_path)
	if err != OK:
		return err
	for preset in Cabin.PRESETS:
		if FileAccess.file_exists(absolute.path_join(preset[1] + ".png")):
			var released := DirAccess.remove_absolute(lock_path)
			return ERR_ALREADY_EXISTS if released == OK else released
	return OK


func _capture(directory: String) -> void:
	capturing = true
	overlay.hide()
	cabin.set_process(false)
	var absolute := ProjectSettings.globalize_path(directory if directory.is_absolute_path() else "res://" + directory)
	var err := _prepare_capture_directory(absolute)
	if err != OK:
		if err == ERR_ALREADY_EXISTS:
			push_error("Capture directory %s already contains showcase PNGs or is in use. Choose a fresh directory." % absolute)
		else:
			push_error("Cannot prepare capture directory %s (%s)" % [absolute, error_string(err)])
		quit(1)
		return
	print("CAPTURE staging ", absolute)
	print("CAPTURE draw expected 5 PNG at 1920x1080")
	for i in Cabin.PRESETS.size():
		cabin.storm_time = float([5.10, 8.22, 8.83, 11.10, 12.10][i]) - 0.48
		cabin.lightning_age = float([0.31, 0.20, 8.0, 8.0, 8.0][i]) - 0.48
		cabin.einstein = i == 2
		for frame in 24:
			cabin.advance(0.02)
		cabin.select_preset(i)
		await process_frame
		await RenderingServer.frame_post_draw
		var filename: String = Cabin.PRESETS[i][1] + ".png"
		err = render_view.get_texture().get_image().save_png(absolute.path_join(filename))
		if err != OK:
			push_error("Cannot write %s (%s)" % [filename, error_string(err)])
			break
		if i == 0:
			print("CAPTURE first frame saved ", filename)
		print("CAPTURE preset ", filename)
	var released := DirAccess.remove_absolute(absolute.path_join(CAPTURE_LOCK))
	if released != OK:
		push_error("Cannot release capture directory %s (%s)" % [absolute, error_string(released)])
	if err == OK and released == OK:
		print("CAPTURE done ", absolute)
		quit()
	else:
		quit(1)
