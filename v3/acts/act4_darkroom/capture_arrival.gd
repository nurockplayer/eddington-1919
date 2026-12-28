extends SceneTree

const ROOM := preload("res://v3/acts/act4_darkroom/scenes/darkroom_room.tscn")
const SIZE := Vector2i(1920, 1080)

var viewport := SubViewport.new()
var output := OS.get_environment("EDD_CAPTURE_DIR")
var receipt: FileAccess
var regions := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	GameSettings.load_settings()
	TranslationServer.set_locale("en")
	receipt = FileAccess.open(output.path_join("index.md"), FileAccess.WRITE)
	receipt.store_line("# Act IV · Eyepiece arrival\n")
	receipt.store_line("Commit `%s` · en · 1920×1080 · fixed 60 fps · text scale %s · reduced motion %s\n" %
		[OS.get_cmdline_user_args()[0], GameSettings.text_scale, GameSettings.reduced_motion])
	receipt.store_line("Launcher `%s`\n" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.store_line("Godot `%s`\n" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))

	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	root.add_child(container)
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
	var room := ROOM.instantiate()
	viewport.add_child(room)
	(room.get_node("BenchFocus") as Control).grab_focus()
	var backdrop := room.get_node("Room")
	backdrop.set_process(false)
	backdrop.get_node("RainGlass").material_override.set_shader_parameter("rain_time", 0.5)
	var bench := room.get_node("BenchMount/Bench")
	var rig := bench.get_node("Rig")
	var camera := rig.get_node("Camera3D") as Camera3D
	var surround := camera.get_node("FocusSurround").material_override as ShaderMaterial
	var reticle := camera.get_node("OpticalComparison/Reticle") as MeshInstance3D
	var caption := bench.get_node("Caption/Stack/Caption") as Label

	print("CAPTURE draw expected")
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	if not _save(viewport.get_texture().get_image(), "bench-entry", "Bench, Plate W untouched"):
		return
	regions["bench-entry"] = _carrier_regions(bench, camera)
	print("CAPTURE first frame saved")
	_use_prop()
	await bench._plate.picked_up
	_use_prop()
	await rig.pose_reached
	await RenderingServer.frame_post_draw
	if not _save(viewport.get_texture().get_image(), "drum-plate", "Closest drum dolly, Plate W seated"):
		return
	regions["drum-plate"] = _carrier_regions(bench, camera)

	_use_prop()
	var frames := FileAccess.open(output.path_join("visibility.tsv"), FileAccess.WRITE)
	for frame in range(41):
		await RenderingServer.frame_post_draw
		if frame < 10:
			continue
		var pull: float = surround.get_shader_parameter("pull")
		var radius: Variant = surround.get_shader_parameter("lever_radius")
		var lever := smoothstep(0.60, 1.0, pull) if radius is float and radius > 0.0 else 0.0
		var caption_alpha := caption.modulate.a if caption.is_visible_in_tree() else 0.0
		var field := 1.0 - reticle.transparency if reticle.is_visible_in_tree() else 0.0
		frames.store_csv_line(PackedStringArray([str(frame), str(pull), str(field),
			str(lever), str(caption_alpha)]), "\t")
		if not _save(viewport.get_texture().get_image(), "arrival-%02d" % frame, "Eyepiece move frame %d" % frame):
			return
	frames.close()
	var head: Vector2 = surround.get_shader_parameter("lever_head")
	regions["lever"] = [head.x * SIZE.y + SIZE.x * 0.5, head.y * SIZE.y + SIZE.y * 0.5,
		float(surround.get_shader_parameter("lever_radius")) * SIZE.y]
	var output_regions := FileAccess.open(output.path_join("regions.json"), FileAccess.WRITE)
	output_regions.store_string(JSON.stringify(regions))
	output_regions.close()
	receipt.close()
	print("CAPTURE done")
	quit()


func _save(image: Image, shot: String, state: String) -> bool:
	var path := output.path_join(shot + ".png")
	if image.get_size() != SIZE or image.save_png(path) != OK:
		printerr("CAPTURE ERROR: could not save native frame ", path)
		quit(1)
		return false
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600)
	receipt.store_line("- [%s](<%s>) · %s · %s JST" % [path.get_file(), path, state, jst])
	return true


func _carrier_regions(bench: Node, camera: Camera3D) -> Dictionary:
	var carriage := bench.get_node("Attachments/ComparatorBase/Comparator/Carriage")
	var slot := carriage.get_node("OxfordSlot")
	var parts: Array[Node] = [slot.get_node("Label"), slot.get_node("Engraving")]
	for part in slot.get_children():
		if String(part.name).begins_with("SlotLip") or String(part.name).begins_with("SlotCheek"):
			parts.append(part)
	parts.append(carriage.get_node("ScrewNut"))
	parts.append_array(carriage.get_node("ScrewNut").get_children())
	parts.append_array(slot.get_node("Label").get_children())
	var key := bench.get_node("Lamp/Shade/Key") as SpotLight3D
	var table := bench.get_node("BenchTop") as MeshInstance3D
	var table_bounds := table.get_aabb()
	var bearing := bench.get_node("Attachments/ComparatorBase/Comparator/Bed/Bearing") as MeshInstance3D
	var bearing_bounds: AABB = bearing.global_transform * bearing.get_aabb()
	var bearing_x := [table.to_local(bearing_bounds.position).x, table.to_local(bearing_bounds.end).x]
	var bearing_points := PackedVector2Array()
	var vertices: PackedVector3Array = bearing.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in vertices:
		bearing_points.append(camera.unproject_position(bearing.to_global(vertex)))
	var bearing_outline := Geometry2D.convex_hull(bearing_points)
	var sources := PackedVector3Array()
	# Enclose the penumbra from the practical's finite light source.
	for uv in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		var offset: Vector3 = (key.global_basis.x.normalized() * uv.x + key.global_basis.y.normalized() * uv.y) * key.light_size
		sources.append(table.to_local(key.global_position + offset))
	var outlines := []
	var shadows := []
	for part: MeshInstance3D in parts:
		var bounds := part.get_aabb()
		var points := PackedVector2Array()
		var shadow_points := PackedVector2Array()
		var bearing_shadow_points := PackedVector2Array()
		for index in 8:
			var corner := part.to_global(bounds.get_endpoint(index))
			points.append(camera.unproject_position(corner))
			var local := table.to_local(corner)
			for source in sources:
				var ray := local - source
				for x: float in bearing_x:
					var intercept := source + ray * ((x - source.x) / ray.x)
					bearing_shadow_points.append(camera.unproject_position(table.to_global(intercept)))
				var hit := source + ray * ((table_bounds.end.y - source.y) / ray.y)
				if hit.z > table_bounds.end.z:
					hit = source + ray * ((table_bounds.end.z - source.z) / ray.z)
					hit.y = clampf(hit.y, table_bounds.position.y, table_bounds.end.y)
				shadow_points.append(camera.unproject_position(table.to_global(hit)))
		outlines.append(_outline(points))
		shadows.append(_outline(shadow_points))
		# Clip the carrier's shadow volume to the nearby bearing silhouette.
		for polygon in Geometry2D.intersect_polygons(bearing_outline, Geometry2D.convex_hull(bearing_shadow_points)):
			shadows.append(_outline(polygon))
	return {"parts": outlines, "shadows": shadows}


func _outline(points: PackedVector2Array) -> Array:
	var outline := []
	for point in Geometry2D.convex_hull(points):
		outline.append([roundi(point.x), roundi(point.y)])
	return outline


func _use_prop() -> void:
	for key in [KEY_TAB, KEY_ENTER]:
		for pressed in [true, false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = pressed
			viewport.push_input(event, true)
