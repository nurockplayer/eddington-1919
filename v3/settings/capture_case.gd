extends SceneTree

const CASE := preload("res://v3/settings/scenes/settings_case.tscn")
const MEASURE := preload("res://v3/settings/case_measurements.gd")
const FRAMES := [[1920, "en"], [1920, "zh_TW"], [1920, "ko"], [2560, "en"]]
const KNOB_MASK := """
shader_type spatial;
render_mode unshaded;
uniform vec4 cap : source_color;
uniform vec4 wall : source_color;
varying float up;
void vertex() { up = NORMAL.y; }
void fragment() { ALBEDO = up > 0.65 ? cap.rgb : wall.rgb; }
"""

var output := OS.get_environment("EDD_CAPTURE_DIR")
var materials: Array[StandardMaterial3D] = []
var knob_mask := Shader.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	var commit := OS.get_cmdline_user_args()[0]
	var receipt := FileAccess.open(output.path_join("index.md"), FileAccess.WRITE)
	if receipt == null:
		_fail("index.md", FileAccess.get_open_error())
		return
	receipt.store_string("# Settings case\n\nCommit `%s`\n\nLauncher `%s`\n\nGodot `%s`\n" %
		[commit, OS.get_environment("EDD_CAPTURE_COMMAND"), OS.get_environment("EDD_CAPTURE_GODOT_COMMAND")])
	var geometry := {}
	knob_mask.code = KNOB_MASK
	for index in 42:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = _id_color(index)
		materials.append(material)

	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	var viewport := SubViewport.new()
	root.add_child(container)
	container.add_child(viewport)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	print("CAPTURE draw expected")

	for frame in FRAMES:
		viewport.size = Vector2i(frame[0], 1080)
		for scale in [1.0, 1.2]:
			viewport.msaa_3d = Viewport.MSAA_4X
			GameSettings.language = frame[1]
			GameSettings.text_scale = scale
			var result := GameSettings.save_settings()
			if result != OK:
				_fail("isolated GameSettings", result)
				return
			var case := CASE.instantiate()
			viewport.add_child(case)
			for step in 26:
				await RenderingServer.frame_post_draw
			var name := "%s-%d-%.1f.png" % [frame[1], frame[0], scale]
			var still := "settings-case-" + name
			result = viewport.get_texture().get_image().save_png(output.path_join(still))
			if result != OK:
				_fail(still, result)
				return
			if geometry.is_empty():
				print("CAPTURE first frame saved")
			receipt.store_line("\n- [%s](%s), open, %s, text scale %.1f, reduced motion %s, %d×1080, %s JST" %
				[still, still, frame[1], scale, GameSettings.reduced_motion, frame[0],
				Time.get_datetime_string_from_system(false, true)])

			geometry[still] = _mask(case)
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			for step in 2:
				await RenderingServer.frame_post_draw
			var mask := "mask-" + name
			result = viewport.get_texture().get_image().save_png(output.path_join(mask))
			if result != OK:
				_fail(mask, result)
				return
			case.free()

	receipt.store_line("\n[Measurements](measures.md)")
	receipt.close()
	var metadata := FileAccess.open(output.path_join("geometry.json"), FileAccess.WRITE)
	metadata.store_string(JSON.stringify(geometry))
	metadata.close()
	print("CAPTURE done")
	quit()


func _mask(case: Node3D) -> Dictionary:
	var camera := case.get_node("Camera3D") as Camera3D
	var instrument := case.get_node("Dolly/Instrument") as Node3D
	var labels := case.get_node("Dolly/Labels") as Node3D
	case.get_node("HUD").hide()
	for mesh: MeshInstance3D in case.find_children("*", "MeshInstance3D", true, false):
		var is_screw := String(mesh.name).begins_with("Blued slotted screw") or String(mesh.name).begins_with("Screw slot")
		mesh.material_override = materials[8 if is_screw else 0]
	var lining := instrument.find_child("Lid velvet lining", true, false) as MeshInstance3D
	lining.material_override = materials[7]
	var plates := []
	var levers := []
	for i in MEASURE.PLATES.size():
		var plate := instrument.get_node(MEASURE.PLATES[i] + " escutcheon") as MeshInstance3D
		plate.material_override = _face_mask(1 + i, 0)
		var face := MEASURE.face(plate)
		var outline: Array = []
		for corner in [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)]:
			outline.append(_project(camera, plate, face.position + face.size * corner))
		var strips: Array = []
		for step in 19:
			var pair: Array = []
			for side in [0.046, 0.954]:
				var point := face.position + face.size * Vector3(side, 0, 0.13 + 0.74 * step / 18.0)
				pair.append(_project(camera, plate, point))
			strips.append(pair)
		var shaft := instrument.get_node(MEASURE.CONTROLS[i]) as Node3D
		for part: MeshInstance3D in shaft.get_children():
			if i < 4:
				var cap := 15 + 2 * i
				part.material_override = materials[cap]
				if String(part.name).begins_with("Diamond knurl") or part.name == "Selector spindle":
					part.material_override = _face_mask(cap, cap + 1)
			else:
				part.material_override = materials[23 + i - 4]
		instrument.get_node(MEASURE.CONTROLS[i] + "Rim").material_override = materials[9 + i]
		if i < 3:
			var scale_name := "Silvered 270 degree scale" + ("" if i == 0 else ".%03d" % i)
			instrument.get_node(scale_name.validate_node_name()).material_override = materials[9 + i]
		elif i > 3:
			levers.append([_project(camera, shaft, Vector3.ZERO), _project(camera, shaft, Vector3.UP)])
		var names: Array[String] = []
		for label_name in [MEASURE.TITLES[i]] + MEASURE.DETENTS[i]:
			var label := labels.get_node(label_name) as Label3D
			label.modulate = _id_color(26 + label.get_index())
			label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
			names.append(label.text)
		plates.append({"name": MEASURE.PLATES[i], "outline": outline, "strips": strips, "labels": names})
	return {"pitch": -camera.rotation_degrees.x, "plates": plates, "levers": levers,
		"label_order": labels.get_children().map(func(label: Label3D) -> String: return label.text)}


func _face_mask(cap: int, wall: int) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = knob_mask
	surface.set_shader_parameter("cap", _id_color(cap))
	surface.set_shader_parameter("wall", _id_color(wall))
	return surface


func _id_color(id: int) -> Color:
	return Color8(64 * (id & 3), 64 * ((id >> 2) & 3), 64 * ((id >> 4) & 3))


func _project(camera: Camera3D, part: Node3D, local_point: Vector3) -> Array[float]:
	var point := camera.unproject_position(part.to_global(local_point))
	return [point.x, point.y]


func _fail(path: String, result: Error) -> void:
	printerr("CAPTURE ERROR: %s: %s" % [path, error_string(result)])
	quit(1)
