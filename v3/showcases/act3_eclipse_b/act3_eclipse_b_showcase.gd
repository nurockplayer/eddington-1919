extends SceneTree

const Stage := preload("stage.gd")
const CAPTURE_SIZE := Vector2i(1920, 1080)
const CAPTURE_NAMES := ["storm-front", "bailys-beads", "totality", "glass-plate", "third-contact"]

var _stage: Stage
var _readout: Label


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		if args.size() != 2 or args[0] != "--capture-dir" or args[1].is_empty():
			push_error("Usage: play.sh [--capture-dir <path>]")
			quit(2)
			return
		await _capture(args[1])
		return

	root.title = "Príncipe · The Storm Eye"
	root.content_scale_size = CAPTURE_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.msaa_3d = Viewport.MSAA_4X
	_stage = Stage.new()
	root.add_child(_stage)
	if _stage.load_error != OK:
		quit(1)
		return
	_build_hud()
	process_frame.connect(_update_readout)


func _build_hud() -> void:
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	var labels := VBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	labels.offset_left = 50
	labels.offset_top = -123
	labels.add_theme_constant_override("separation", 5)
	overlay.add_child(labels)
	var location := _caption("ROÇA SUNDY  /  PRÍNCIPE  /  29 MAY 1919", 20, Color("#f0d5b1"))
	labels.add_child(location)
	_readout = _caption("", 26, Color("#f5f1ea"))
	labels.add_child(_readout)
	labels.add_child(_caption("SPACE  Eclipse     1–5  Cameras     E  Plate     C  Shutter     G  Light bending", 18, Color("#c9d0df")))
	_update_readout()


func _caption(value: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_outline_color", Color("#101118"))
	label.add_theme_constant_override("outline_size", 6)
	return label


func _update_readout() -> void:
	var frame: String = Stage.SHOTS[_stage.preset][4]
	if _stage.playing:
		frame = "ECLIPSE  %02d / 60 s" % int(_stage.elapsed)
	var plate_status := "PLATE OUT"
	if _stage.plate_loaded:
		plate_status = "EXPOSED" if _stage.exposure_made else "PLATE IN"
	var grid := "   ·   1.75″ AT THE SOLAR LIMB" if _stage.grid_visible else ""
	_readout.text = "%s   ·   %s%s" % [frame, plate_status, grid]


func _capture(destination: String) -> void:
	var output := ProjectSettings.globalize_path(destination)
	if not output.is_absolute_path():
		output = DirAccess.open(".").get_current_dir().path_join(output)
	var paths := PackedStringArray()
	for i in CAPTURE_NAMES.size():
		var path := output.path_join("%02d-%s.png" % [i + 1, CAPTURE_NAMES[i]])
		if FileAccess.file_exists(path):
			push_error("Capture would overwrite %s. Choose a different --capture-dir." % path)
			quit(1)
			return
		paths.append(path)

	if DisplayServer.get_name() == "headless":
		push_error("PNG capture requires a Forward+ window.")
		quit(2)
		return

	var result := DirAccess.make_dir_recursive_absolute(output)
	if result != OK:
		push_error("Cannot create %s (%s)" % [output, error_string(result)])
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = CAPTURE_SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)
	_stage = Stage.new()
	viewport.add_child(_stage)
	if _stage.load_error != OK:
		quit(1)
		return

	var preview := TextureRect.new()
	preview.texture = viewport.get_texture()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	for i in paths.size():
		_stage.select_shot(i)
		# Let the sky radiance and screen-space buffers settle for the shot.
		for frame in 3:
			await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		var path := paths[i]
		result = image.save_png(path)
		if result != OK:
			push_error("Cannot save %s (%s)" % [path, error_string(result)])
			quit(1)
			return
		print("Saved ", path)
	quit()
