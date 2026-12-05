extends SceneTree
## Use --dry-run, or pass -- <stage.tscn> <locale> to preview a wired stage.

const SHOTLIST := "res://v3/release/data/trailer_shots.json"
const DURATION_MS := 30000
const LOCALES := ["en", "ja", "zh_TW", "ko"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var shots := read_shots()
	var problem := validate(shots)
	if not problem.is_empty():
		printerr("Trailer shotlist: " + problem)
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if args == PackedStringArray(["--dry-run"]) or DisplayServer.get_name() == "headless":
		print("Trailer dry run: %d shots, %.3f s, %d locales." % [shots.size(), DURATION_MS / 1000.0, LOCALES.size()])
		quit()
		return
	if args.size() != 2 or not LOCALES.has(args[1]) or change_scene_to_file(args[0]) != OK:
		printerr("Usage: pass -- --dry-run or -- <stage.tscn> <en|ja|zh_TW|ko>.")
		quit(2)
		return
	await scene_changed
	if not current_scene.has_method("apply_trailer_shot"):
		printerr("The trailer stage must define apply_trailer_shot(camera_pose, audio_cue).")
		quit(2)
		return
	await play(self, shots, args[1], Callable(current_scene, "apply_trailer_shot"))
	quit()


static func read_shots() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SHOTLIST))
	return parsed if parsed is Array else []


static func validate(shots: Array) -> String:
	if shots.size() != 6:
		return "Expected exactly six shots in " + SHOTLIST
	var cursor := 0
	for shot: Variant in shots:
		if not shot is Dictionary:
			return "Expected a shot object at %d ms." % cursor
		var end: Variant = shot.get("end_ms")
		if shot.get("start_ms") != cursor or not (end is float or end is int) or end != int(end) or end <= cursor:
			return "Expected a contiguous positive shot starting at %d ms." % cursor
		for key in ["camera_pose", "audio_cue"]:
			if not shot.get(key) is String or shot[key].strip_edges().is_empty():
				return "Missing %s at %d ms." % [key, cursor]
		var taglines: Variant = shot.get("taglines")
		if not taglines is Dictionary or taglines.size() != LOCALES.size():
			return "Expected exactly four locale taglines at %d ms." % cursor
		for locale in LOCALES:
			if not taglines.get(locale) is String or taglines[locale].strip_edges().is_empty():
				return "Missing %s tagline at %d ms." % [locale, cursor]
		cursor = int(end)
	return "" if cursor == DURATION_MS else "Expected the final cut at %d ms, got %d ms." % [DURATION_MS, cursor]


static func shot_at(shots: Array, elapsed_ms: int) -> int:
	for index in range(shots.size()):
		if elapsed_ms >= shots[index].start_ms and elapsed_ms < shots[index].end_ms:
			return index
	return -1


## The stage resolves each named camera pose and audio cue at the cut.
static func play(tree: SceneTree, shots: Array, locale: String, apply_shot: Callable) -> void:
	var layer := CanvasLayer.new()
	var caption := Label.new()
	tree.root.add_child(layer)
	layer.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -140
	caption.offset_bottom = -38
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	caption.add_theme_font_size_override("font_size", 32)
	caption.add_theme_constant_override("outline_size", 6)

	# Process delta can lose time when Godot caps physics catch-up.
	var start_ms := Time.get_ticks_msec()
	var elapsed_ms := 0
	var previous := -1
	while elapsed_ms < DURATION_MS:
		var index := shot_at(shots, elapsed_ms)
		if index != previous:
			var shot: Dictionary = shots[index]
			apply_shot.call(shot.camera_pose, shot.audio_cue)
			caption.text = shot.taglines[locale]
			previous = index
		await tree.process_frame
		elapsed_ms = Time.get_ticks_msec() - start_ms
	layer.queue_free()
