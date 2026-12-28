extends SceneTree

const CASE := preload("res://v3/settings/scenes/settings_case.tscn")
const MEASURE := preload("res://v3/settings/case_measurements.gd")
const NAME_FACE := preload("res://assets/fonts/NotoSansKR-Regular.otf")
const FRAME_SIZES := [Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(2560, 1080),
	Vector2i(3440, 1440), Vector2i(1920, 1080)]

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "user://v3_case_layout_%d.cfg" % OS.get_process_id()
	OS.set_environment("EDD_SETTINGS_PATH", path)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	root.add_child(viewport)
	for locale in ["en", "zh_TW"]:
		for caption_scale in [1.0, 1.2]:
			GameSettings.language = locale
			GameSettings.text_scale = caption_scale
			GameSettings.reduced_motion = false
			check(GameSettings.save_settings() == OK, "save isolated settings")
			var case := CASE.instantiate()
			viewport.add_child(case)
			await case.get("_motion").finished
			var camera := case.get_node("Camera3D") as Camera3D
			var instrument := case.get_node("Dolly/Instrument") as Node3D
			var labels := case.get_node("Dolly/Labels") as Node3D
			var front := instrument.get_node("Long mahogany rail") as MeshInstance3D
			var front_edge := MEASURE.bounds(camera, front, front.get_aabb()).position.y
			for i in MEASURE.PLATES.size():
				var plate := instrument.get_node(MEASURE.PLATES[i] + " escutcheon") as MeshInstance3D
				var plate_rect := MEASURE.bounds(camera, plate, MEASURE.face(plate))
				var state := "%s %.1f %s" % [locale, caption_scale, plate.name]
				check(plate_rect.end.y <= front_edge, "%s clear of the front wall" % state)
				var outlines := MEASURE.control_outlines(camera, instrument, i)
				for label_name in [MEASURE.TITLES[i]] + MEASURE.DETENTS[i]:
					var label := labels.get_node_or_null(NodePath(label_name)) as Label3D
					check(label != null, "%s %s is typeset" % [state, label_name])
					if label == null:
						continue
					var ink := MEASURE.glyph_bounds(camera, label)
					var gap := MEASURE.label_gap(plate_rect, ink, outlines)
					check(ink.has_area() and gap >= 6.0 and gap <= 14.0,
						"%s %s clearance %.1f px" % [state, label_name, gap])
			for name_text in MEASURE.DETENTS[3]:
				var label := labels.get_node_or_null(NodePath(name_text)) as Label3D
				check(label != null, "%s %.1f %s is typeset" % [locale, caption_scale, name_text])
				if label == null:
					continue
				var height := MEASURE.glyph_bounds(camera, label).size.y
				check(height >= 18.0 and height <= 26.0,
					"%s %.1f %s height %.1f px" % [locale, caption_scale, name_text, height])
				check(label.text == name_text and label.font == NAME_FACE
					and label.rotation_degrees.is_equal_approx(Vector3(-90, 0, 0)),
					"%s uses the upright face" % name_text)
				for letter in name_text:
					check(NAME_FACE.has_char(letter.unicode_at(0)), "%s glyph is in the face" % letter)
			_check_framing(viewport, camera, instrument, labels, "%s %.1f" % [locale, caption_scale])
			case.free()
	check(DirAccess.remove_absolute(path) == OK, "remove isolated settings")
	print("Settings case layout: %d/%d passed" % [checks - failures, checks])
	quit(1 if failures else 0)


func _check_framing(viewport: SubViewport, camera: Camera3D, instrument: Node3D,
		labels: Node3D, state: String) -> void:
	# Returning to 1920×1080 restores the v149 framing.
	var baseline := Camera3D.new()
	baseline.position = Vector3(0, 3.082, 2.105)
	baseline.rotation_degrees = Vector3(-53, 0, 0)
	baseline.keep_aspect = Camera3D.KEEP_WIDTH
	baseline.fov = 18.7
	for size in FRAME_SIZES:
		viewport.size = size
		if size == Vector2i(1920, 1080):
			check(camera.transform == baseline.transform and camera.fov == baseline.fov
				and camera.keep_aspect == baseline.keep_aspect, "%s restores the v149 camera" % state)
		var frame := Rect2(Vector2.ZERO, viewport.get_visible_rect().size)
		for name_text in MEASURE.PLATES:
			var plate := instrument.get_node(name_text + " escutcheon") as MeshInstance3D
			_check_in_frame(camera, frame, plate, plate.get_aabb(), state)
		for label: Label3D in labels.get_children():
			_check_in_frame(camera, frame, label, MEASURE.glyph_box(label), state)
	baseline.free()


func _check_in_frame(camera: Camera3D, frame: Rect2, part: Node3D, box: AABB, state: String) -> void:
	var in_front := true
	for i in range(8):
		if camera.is_position_behind(part.to_global(box.get_endpoint(i))):
			in_front = false
	var margin := MEASURE.edge_gap(frame, MEASURE.bounds(camera, part, box))
	check(box.has_surface() and in_front and margin >= 8.0,
		"%s %dx%d %s margin %.2f px" % [state, frame.size.x, frame.size.y, part.name, margin])


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", message)
