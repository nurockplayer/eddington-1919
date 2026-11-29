extends "res://tools/menus_page/capture.gd"
## Render both product trees through the same entry points and sampler.

var first := true


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = OS.get_environment("EDD_CAPTURE_DIR")
	build = args[0]
	root.size = Vector2i(1920, 1080) if args[1] == "1080" else Vector2i(1280, 720)
	print("CAPTURE staging")
	for locale in (["en"] if args[1] == "1080" else ["en", "ja", "zh_TW", "ko"]):
		for scale in [1.0, 1.2]:
			await capture_menus("%s-%s-%.1f" % [args[1], locale, scale], locale, scale)
	var file := FileAccess.open(out.path_join("frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(records))
	file.close()
	print("CAPTURE done")
	quit()


func capture_menus(prefix: String, locale: String, scale: float) -> void:
	L.apply(locale)
	Settings.language = locale
	Settings.text_scale = scale
	Settings.reduced_motion = false
	Settings.fullscreen = false
	assert(Settings.save_settings() == OK)
	load("res://scripts/main.gd").next_seed = 7
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.player.set_physics_process(false)
	var ui = game.ui
	ui.set_process(false)
	await settle(20)
	ui.open_settings()
	await menu_frame(prefix + "-settings", ui.pause_panel)
	ui.music_button.pressed.emit()
	await menu_frame(prefix + "-muted", ui.pause_panel)
	ui.music_button.pressed.emit()
	ui._open_help()
	await menu_frame(prefix + "-controls", ui.help_panel)
	ui._close_help()
	ui.close_settings()
	ui._open_credits()
	await menu_frame(prefix + "-credits", ui.credits_panel)
	ui._close_credits()
	game._start_game()
	game.player.can_move = false
	game.player.can_look = false
	ui.toast.modulate.a = 0.0
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	assert(ui.pause_panel.visible and paused, "Escape opens pause from play")
	await menu_frame(prefix + "-pause", ui.pause_panel)
	if prefix == "720-en-1.2":
		ui.music_slider.grab_focus()
		await menu_frame(prefix + "-slider-focus", ui.pause_panel)
		ui.lock_totality_pace()
		game.phase = game.Phase.TOTALITY
		game._apply_light(1.0, 1.0, 0.0, 0.0)
		await menu_frame(prefix + "-disabled", ui.pause_panel)
		game.phase = game.Phase.NIGHT
		game._apply_light(0.0, 0.0, 400.0, 1.0)
		await menu_frame(prefix + "-darkroom", ui.pause_panel)
		game.phase = game.Phase.PREP
		game._apply_light(0.0, 0.0, 0.0, 0.0)
		await settle()
		var motion := InputEventMouseMotion.new()
		motion.position = ui.fullscreen_button.get_global_transform_with_canvas() * (ui.fullscreen_button.size / 2.0)
		motion.global_position = motion.position
		root.notify_mouse_entered()
		root.push_input(motion, true)
		assert(ui.fullscreen_button.is_hovered(), "button receives pointer hover")
		await menu_frame(prefix + "-hover", ui.pause_panel)
		ui.fullscreen_button.grab_focus()
		await menu_frame(prefix + "-focused-hover", ui.pause_panel)
		root.notify_mouse_exited()
	ui.toggle_pause()
	game.stop_all_audio()
	game.free()
	root.get_node("Story").reset()
	load("res://scripts/ui.gd").history.clear()
	await settle()


func menu_frame(id: String, panel: Control) -> void:
	await settle()
	if first:
		print("CAPTURE draw expected")
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_size() == root.size, "unexpected window size: %s" % image.get_size())
	assert(image.save_png(out.path_join(id + ".png")) == OK)
	if first:
		print("CAPTURE first frame saved")
		first = false
	var factor := Vector2(image.get_size()) / root.get_visible_rect().size
	var focus := root.gui_get_focus_owner()
	assert(focus != null and panel.is_ancestor_of(focus), "focus belongs to " + id)
	var items := []
	var fit_clipped: Array[String] = []
	var fit_checked := 0
	var viewport := root.get_visible_rect()
	for node: Control in panel.find_children("*", "Control", true, false):
		if not node.is_visible_in_tree():
			continue
		var bounds := node.get_global_rect()
		var clip := viewport
		var parent := node.get_parent_control()
		while parent != panel:
			if parent.clip_contents:
				clip = clip.intersection(parent.get_global_rect())
			parent = parent.get_parent_control()
		if id.ends_with("-settings") and (node is Button or node is HSlider):
			fit_checked += 1
			if not clip.grow(1).encloses(bounds):
				fit_clipped.append(node.text if node is Button else str(node.get_path()))
		if not (node is Label or node is RichTextLabel or node is Button) or node.text.is_empty():
			continue
		if node is RichTextLabel and bounds.end.y > clip.end.y:
			# A partially visible line can expose only the antialiasing at its edge.
			var bottom := bounds.position.y
			for line in node.get_line_count():
				var line_end: float = bounds.position.y + node.get_line_offset(line) + node.get_line_height(line)
				if line_end > clip.end.y:
					break
				bottom = line_end
			bounds.end.y = bottom
		bounds = bounds.intersection(clip)
		if not bounds.has_area():
			continue
		var state := "normal"
		if node is Button:
			if node.disabled:
				state = "disabled"
			elif node.is_hovered():
				state = "focused + hover" if node == focus else "hover"
			elif node == focus:
				state = "focused"
		elif id.ends_with("-muted") and node.get_parent().get_children().any(func(child): return child is HSlider and not child.editable):
			state = "muted"
		items.append({"text": node.text.left(100), "state": state, "rect": rect_pixels(bounds, factor)})
	var restore: Array[Callable] = []
	suppress_text(panel, restore)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(id + "-paper.png")) == OK)
	for reset in restore:
		reset.call()
	records.append({"frame": id, "items": items, "locale": L.current(), "text_scale": Settings.text_scale,
		"reduced_motion": Settings.reduced_motion, "size": [image.get_width(), image.get_height()],
		"fit_checked": fit_checked, "fit_clipped": fit_clipped,
		"time": Time.get_datetime_string_from_system() + " JST"})
