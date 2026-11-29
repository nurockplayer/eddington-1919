extends SceneTree

const Settings = preload("res://scripts/settings.gd")
const Content = preload("res://scripts/content.gd")
const Judgment = preload("res://scripts/judgment.gd")
const Departure = preload("res://scripts/cambridge/content_departure.gd")
const Coda = preload("res://scripts/content_coda.gd")
var game: Node
var out := ""
var config := ""
var first_frame := true
var story: Node
var scale_value := 1.0
var state := "title"
var target := Vector3.ZERO
var records: FileAccess
var audit: FileAccess
var size_px := Vector2i.ZERO
var restore: Array[Callable] = []
var controls: Array = []
var regions: Array = []
var focus_speakers := {}
var sign_nodes: Array[Label3D] = []

func _initialize() -> void:
	_run.call_deferred()

func settle(count := 3) -> void:
	for i in count:
		await process_frame

func xyz(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

func aim(eye: Vector3, at: Vector3) -> void:
	game.player.global_position = eye - Vector3.UP * 1.62
	game.player.look_at_point(at)
	game.player.rotation.y = game.player.yaw
	game.player.camera.rotation.x = game.player.pitch
	target = at

func facing_target() -> Vector3:
	var camera: Camera3D = game.player.camera
	return camera.global_position - camera.global_basis.z

func emit_record(file: FileAccess, row: Dictionary) -> void:
	file.store_line(JSON.stringify(row))
	file.flush()

func gap(clause: String, label: String, reason: String, extra := {}) -> void:
	emit_record(records, {"state":state, "config":config, "clause":clause, "case":label, "gap":reason, "frame":""}.merged(extra))

func rect_pixels(r: Rect2) -> Array:
	var factor := Vector2(size_px) / root.get_visible_rect().size
	return [floori(r.position.x * factor.x), floori(r.position.y * factor.y), ceili(r.end.x * factor.x), ceili(r.end.y * factor.y)]

func register(surface: String, node: Node) -> void:
	if node is CanvasItem and not node.is_visible_in_tree():
		return
	if node is Control and (node.modulate.a < 0.01 or node.self_modulate.a < 0.01):
		return
	if (node is Label or node is RichTextLabel or node is Button) and not str(node.text).strip_edges().is_empty():
		var bounds: Rect2 = node.get_global_rect()
		var parent: Node = node.get_parent()
		while parent is Control:
			if parent.clip_contents or parent is ScrollContainer:
				bounds = bounds.intersection(parent.get_global_rect())
			parent = parent.get_parent()
		if bounds.has_area():
			regions.append({"surface":surface, "node":str(node.get_path()), "rect":rect_pixels(bounds), "text":node.text})
			if node not in controls:
				controls.append(node)
	for child in node.get_children():
		register(surface, child)

func suppress(node: Control) -> void:
	if node is Label or node is RichTextLabel:
		var count: int = node.visible_characters
		var behavior: int = node.visible_characters_behavior
		node.visible_characters_behavior = TextServer.VC_GLYPHS_AUTO
		node.visible_characters = 0
		restore.append(func():
			node.visible_characters_behavior = behavior
			node.visible_characters = count)
	elif node is Button:
		for key in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color", "font_shadow_color", "font_outline_color"]:
			var had: bool = node.has_theme_color_override(key)
			var old: Color = node.get_theme_color(key)
			node.add_theme_color_override(key, Color.TRANSPARENT)
			restore.append(func():
				if had:
					node.add_theme_color_override(key, old)
				else:
					node.remove_theme_color_override(key))

func shot(clause: String, label: String, groups := {}, extra := {}) -> void:
	await settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var id := config + "_" + state + "_" + clause + "_" + label
	var frame := "frames/" + id + ".png"
	if FileAccess.file_exists(out.path_join(frame)):
		printerr("ROW8 ERROR: Duplicate frame key: " + frame)
		quit(1)
		return
	var camera: Camera3D = game.player.camera
	var hit: Node = game.player.aimed_interactable()
	var record := {"clause":clause, "case":label, "config":config, "state":state,
		"phase":game.Phase.keys()[game.phase], "frame":frame, "at":Time.get_datetime_string_from_system().replace("T"," ") + " JST",
		"size":[image.get_width(), image.get_height()], "locale":"en", "text_scale":scale_value,
		"reduced_motion":Settings.reduced_motion, "journey":false, "seed":game.sim.run_seed,
		"camera_position":xyz(camera.global_position), "camera_target":xyz(target),
		"distance_m":camera.global_position.distance_to(target), "fov":camera.fov,
		"ray_id":str(hit.get_meta("interact_id")) if hit else "", "prompt":game.ui.prompt_label.text,
		"prompt_visible":game.ui.prompt_label.is_visible_in_tree(),
		"prep_left_s":game.prep_left, "t_game_s":game.t_game, "windowed":DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED}
	record.merge(extra, true)
	if image.get_size() != size_px or not record.windowed:
		gap(clause, label, "Window readback mismatch: %s pixel size, windowed=%s" % [image.get_size(), record.windowed])
		return
	var save_error := image.save_png(out.path_join(frame))
	if save_error != OK:
		gap(clause, label, "PNG write failed: " + error_string(save_error))
		return
	if first_frame:
		print("CAPTURE first frame saved")
		first_frame = false
	if record.has("face_rect"):
		var f: Array = record.face_rect
		var clip := Rect2i(f[0], f[1], f[2]-f[0], f[3]-f[1]).intersection(Rect2i(Vector2i.ZERO, size_px))
		if clip.has_area():
			record["crop"] = "crops/" + id + ".png"
			image.get_region(clip).save_png(out.path_join(record.crop))
	regions.clear()
	controls.clear()
	for surface in groups:
		register(surface, groups[surface])
	if extra.has("diagram_regions"):
		regions.append_array(extra.diagram_regions)
	record["text"] = regions
	if not regions.is_empty():
		for node in controls:
			suppress(node)
		if extra.has("diagram_regions"):
			game.calibration.diagram.hide()
		await process_frame
		await RenderingServer.frame_post_draw
		var backdrop := root.get_texture().get_image()
		record["background"] = "measure/" + id + ".png"
		backdrop.save_png(out.path_join(record.background))
		if extra.has("diagram_regions"):
			game.calibration.diagram.show()
		for undo in restore:
			undo.call()
		restore.clear()
		await process_frame
		await RenderingServer.frame_post_draw
		record["repeat"] = "measure/" + id + "-repeat.png"
		root.get_texture().get_image().save_png(out.path_join(record.repeat))
	emit_record(records, record)

func find_objects() -> Dictionary:
	var objects := {}
	for n in game.find_children("*", "Node3D", true, false):
		if n.has_meta("interact_id"):
			objects[str(n.get_meta("interact_id"))] = n
		if n is Label3D and n.text == "ROÇA SUNDY":
			if n not in sign_nodes:
				sign_nodes.append(n)
	return objects

func ray(from: Vector3, to: Vector3, excluded := []) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var ids: Array[RID] = [game.player.get_rid()]
	for rid in excluded:
		ids.append(rid)
	query.exclude = ids
	return game.get_world_3d().direct_space_state.intersect_ray(query)

func stand(x: float, z: float) -> Vector3:
	var floor := ray(Vector3(x, 0.60, z), Vector3(x, -0.65, z))
	if floor.is_empty() or floor.normal.y < 0.8 or floor.collider.has_meta("interact_id"):
		return Vector3.INF
	var shape: CollisionShape3D = game.player.find_children("*", "CollisionShape3D", false, false)[0]
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.exclude = [game.player.get_rid()]
	query.collision_mask = game.player.collision_mask
	query.transform = Transform3D(Basis.IDENTITY, floor.position + Vector3.UP * (shape.position.y + 0.006))
	if not game.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return Vector3.INF
	return floor.position + Vector3.UP * 1.626

func belongs(hit: Dictionary, object: Node) -> bool:
	return not hit.is_empty() and (hit.collider == object or object.is_ancestor_of(hit.collider))

func view_for(n: Node3D, distance: float) -> Array:
	var shapes := n.find_children("*", "CollisionShape3D", true, false)
	var origin: Vector3 = shapes[0].global_position if not shapes.is_empty() else n.global_position
	var samples := [origin]
	for s in shapes:
		var box: Shape3D = s.shape
		if box is BoxShape3D:
			for offset in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				samples.append(s.to_global(offset * box.size * 0.32))
	var toward_spawn: Vector3 = game.world.station_pos - origin
	if n == game.world.eddington or n == game.world.cottingham:
		var mesh := n.find_children("*irises*", "MeshInstance3D", true, false)
		if not mesh.is_empty():
			toward_spawn = mesh[0].global_position - origin
	if n.name == "SundyHotspot":
		toward_spawn = Vector3.BACK
	for sample: Vector3 in samples:
		for j in 144:
			var step := float((j + 1) / 2) * (1.0 if j % 2 else -1.0)
			var angle := atan2(toward_spawn.z, toward_spawn.x) + step * TAU / 144.0
			var dir := Vector3(cos(angle), 0, sin(angle))
			var ground := origin + dir * sqrt(maxf(0.0, distance * distance - pow(1.626 - sample.y, 2)))
			var eye := stand(ground.x, ground.z)
			if not eye.is_finite():
				continue
			var horizontal := sqrt(maxf(0.0, distance * distance - pow(eye.y - sample.y, 2)))
			ground = sample + dir * horizontal
			eye = stand(ground.x, ground.z)
			if not eye.is_finite() or absf(eye.distance_to(sample) - distance) > 0.01:
				continue
			if belongs(ray(eye, sample + (sample - eye).normalized() * 0.03), n):
				return [eye, sample]
	return []

func world_prompts() -> void:
	await physics_frame
	for id in find_objects():
		var n: Node3D = find_objects()[id]
		if game._prompt_for(id, n).is_empty():
			continue
		var view := view_for(n, 3.0)
		if view.is_empty():
			var closer := []
			for d in [2.75, 2.5, 2.0, 1.5, 1.0, 0.75]:
				closer = view_for(n, d)
				if not closer.is_empty():
					break
			if closer.is_empty():
				gap("interactables", id, "No unobstructed standing capsule and target ray found at 3 m or closer samples. Reachability undetermined.")
				continue
			aim(closer[0], closer[1])
			game._process_interaction(0)
			gap("interactables", id, "No unobstructed 3 m standing pose found. Closer ray hit captured separately.", {"nearer_m":closer[0].distance_to(closer[1])})
			await shot("diagnostic", "closer-" + id)
			continue
		aim(view[0], view[1])
		game._process_interaction(0)
		await settle()
		if game.player.aimed_interactable() != n or not game.ui.prompt_label.is_visible_in_tree() or game.ui.prompt_label.text.is_empty():
			gap("interactables", id, "Known collider pose missed the game's ray or prompt check.")
			continue
		await shot("interactables", id, {"prompt":game.ui.prompt_label})
		if id == "drive" and state == "day":
			Input.action_press("interact")
			game._process_interaction(0.33)
			Input.action_release("interact")
			await shot("text", "drive-lesson-and-hold", {"drive lesson":game.ui.objectives, "prompt":game.ui.prompt_label}, {"hold_visible":game.ui.hold_bar.visible, "hold_progress":game.ui.hold_bar.value})
			game._cancel_hold()
			game._hold_complete("drive")
			game._interact_needs_release = false
			game._interact("drive")
			await settle()
			await shot("text", "drive-trim-diagram", {"drive trim":game.calibration}, {"diagram_regions":diagram_regions()})
			game._close_calibration()
			game.sim.drive_wound = false
			game.ui.show_toast("", 0)

func diagram_regions() -> Array:
	var cal = game.calibration
	var diagram: Control = cal.diagram
	var radius: float = cal._field_radius()
	var font: Font = cal.get_theme_default_font()
	var font_size := mini(Settings.fs(22), floori(radius * 0.26))
	var result := []
	for row in [[L.t("剛才"), -0.40, cal.previous_mark], [L.t("現在"), 0.24, cal.now_mark]]:
		var y: float = row[1] * radius + minf(12.0, radius * 0.06) * 7.0 / 6.0 + 4.0
		var h := font.get_height(font_size)
		var w := font.get_string_size(row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var edge := maxf(absf(y), absf(y + h))
		var span: float = sqrt(radius * radius - edge * edge) - w * 0.5 - cal._stroke_width()
		var mark := 0.0 if is_nan(row[2]) else atan(row[2] / 1.7) * radius * 0.83 / atan(24.0 / 1.7)
		var rect := Rect2(diagram.get_global_rect().get_center() + Vector2(clampf(mark, -span, span) - w * 0.5, y), Vector2(w,h))
		result.append({"surface":"drive trim diagram labels", "node":"Diagram custom draw", "rect":rect_pixels(rect), "text":row[0]})
	return result

func face_views() -> void:
	await physics_frame
	for id in ["eddington", "cottingham"]:
		var npc: Node3D = game.world[id]
		if not npc.visible:
			gap("faces", id, "Actor hidden by the real second-contact transition. No 3D face is shown.")
			continue
		var meshes := npc.find_children("*irises*", "MeshInstance3D", true, false)
		if meshes.is_empty():
			gap("faces", id, "No iris mesh landmark for camera-to-face measurement.")
			continue
		var mesh: MeshInstance3D = meshes[0]
		var face := mesh.to_global(mesh.mesh.get_aabb().get_center())
		var figure: Node3D = npc.get_node("figure")
		var front := Vector3(face.x-figure.global_position.x,0,face.z-figure.global_position.z).normalized()
		var best := Vector3.INF
		var best_distance := INF
		for j in 73:
			var dir := front.rotated(Vector3.UP, deg_to_rad(j * 2.5 - 90.0))
			for i in range(8, 121):
				var xz := face + dir * (i * 0.025)
				var eye := stand(xz.x,xz.z)
				if not eye.is_finite() or eye.distance_to(face) >= best_distance:
					continue
				if not ray(eye, face, [npc.get_rid()]).is_empty():
					continue
				best = eye
				best_distance = eye.distance_to(face)
				break
		if not best.is_finite():
			gap("faces", id, "No clear standing approach to face in the front half-circle.")
			continue
		aim(best, face)
		var camera: Camera3D = game.player.camera
		var a := camera.unproject_position(face - camera.global_basis.x * 0.15 + camera.global_basis.y * 0.15)
		var b := camera.unproject_position(face + camera.global_basis.x * 0.15 - camera.global_basis.y * 0.18)
		await shot("faces", id, {}, {"face_rect":rect_pixels(Rect2(a,b-a)), "distance_search_m":0.025, "distance_search_degrees":2.5})

func props(kind: String) -> void:
	await physics_frame
	match kind:
		"signs":
			for sign_node in sign_nodes:
				var at := sign_node.global_position
				var p := at + Vector3(0,0,12)
				var eye := stand(p.x, p.z)
				if not eye.is_finite():
					gap("drawn", "Roça Sundy sign", "No standing pose in front of the sign.")
					continue
				aim(eye,at)
				await shot("drawn", "roca-sundy-sign")
		"crescents":
			var spots: Array[Transform3D] = game.world.sun_crescents.spots
			var at: Vector3 = spots[0].origin
			var eye := stand(at.x + 0.4, at.z + 2.2)
			if eye.is_finite():
				aim(eye, at)
				await shot("drawn", "sun-crescents", {}, {"spot_count":spots.size()})
			else:
				gap("drawn", "sun-crescents", "Ground near the selected cluster failed the standing capsule check.")
		"fireflies":
			var palms: Array = game.world.fireflies.palms
			var centre: Vector3 = palms[0]
			for palm: Vector3 in palms:
				if palm.distance_to(game.world.darkroom_spot) < centre.distance_to(game.world.darkroom_spot):
					centre = palm
			var at := Vector3(centre.x, 1.1, centre.z)
			var eye := stand(at.x, at.z + 5.0)
			if eye.is_finite():
				aim(eye,at)
				await settle(32)
				await shot("drawn", "fireflies", {}, {"fireflies_visible":game.world.fireflies.is_visible_in_tree()})
			else:
				gap("drawn", "fireflies", "Ground near the selected palm failed the standing capsule check.")

func overlays() -> void:
	var ui = game.ui
	ui.toggle_pause()
	await shot("text", "pause", {"pause":ui.pause_panel})
	ui._open_help()
	await shot("text", "help", {"help":ui.help_panel})
	ui._close_help()
	ui.toggle_pause()
	ui.toggle_log()
	await shot("text", "history", {"history":ui.log_panel})
	ui.toggle_log()

func line_stream(sequence: Array, label: String, visual := true) -> void:
	var ui = game.ui
	ui.play(sequence)
	for i in sequence.size():
		var e: Dictionary = sequence[i]
		ui._seq_i = i
		if i > 0:
			ui._show_entry()
		var speaker: String = str(e.get("s",""))
		var display: String = L.t(speaker) if not speaker.is_empty() else "(unnamed narrator)"
		var portrait: bool = ui.dialogue_portrait.is_visible_in_tree() and ui.dialogue_portrait.image.texture != null
		emit_record(audit, {"config":config, "state":state,"source":label, "line":i+1, "speaker":display,
			"body":ui.text_label.get_parsed_text(), "portrait":portrait})
		if visual and (not focus_speakers.has(display) or e.has("choices")):
			var groups := {"dialogue":ui.dialog_panel}
			if not ui._choice_buttons.is_empty():
				groups["choices"] = ui.choice_box
			if portrait:
				groups["portrait disclosure"] = ui.dialogue_portrait.disclosure
			await shot("dialogue", label + "-" + str(i+1), groups, {"speaker":display, "portrait":portrait})
			focus_speakers[display] = true
		if e.has("then"):
			for j in e.then.size():
				if not e.then[j].is_empty():
					await line_stream(e.then[j], label + "-" + str(i+1) + "-choice-" + str(j+1), visual)
					ui.play(sequence)
	ui.dialog_panel.hide()
	ui.dialogue_portrait.hide()
	ui._seq.clear()

func totality_groups() -> Dictionary:
	var ui = game.ui
	return {"totality panel and shutter status":ui.tot_label, "shutter hint":ui.tot_hint,
		"shutter callout":ui.callout, "toast":ui.toast}

func totality() -> void:
	state = "totality"
	await game._begin_totality()
	target = facing_target()
	game._process_totality(0.0)
	await shot("text", "totality-ready-strip", totality_groups(), {"strip_visible":game.ui.tot_strip.is_visible_in_tree(), "strip_marker":str(game.ui.tot_strip.holder_mark)})
	for id in find_objects():
		gap("interactables", id, "Movement locks at second contact. Interact operates the shutter, so the object prompt is unavailable.")
	await face_views()
	await overlays()
	game.ui.show_toast("", 0)
	game.t_game = 214.0
	game._toggle_shutter()
	game._process_totality(3.0 / game._totality_rate)
	await shot("text", "totality-exposing-strip", totality_groups(), {"strip_marker":str(game.ui.tot_strip.holder_mark)})
	game._toggle_shutter()
	await shot("text", "totality-changing-strip", totality_groups(), {"strip_marker":str(game.ui.tot_strip.holder_mark)})
	game.change_left = 0
	game.t_game = game.sim.TOTALITY_S - 7.0
	game.plates_left = 0
	game._process_totality(0)
	await shot("text", "totality-final-seconds", totality_groups(), {"strip_marker":str(game.ui.tot_strip.holder_mark)})
	game._end_totality()
	await create_timer(game.THIRD_CONTACT_S + 1.55).timeout
	state = "day-return"
	target = facing_target()
	focus_speakers.clear()
	await line_stream(Content.after_totality(game.sim.plates.size()), "after-totality")
	game._on_dialogue_done({})
	
func _run() -> void:
	if OS.get_environment("EDD_SETTINGS_PATH").is_empty():
		printerr("Set EDD_SETTINGS_PATH to an isolated survey settings file")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	print("CAPTURE staging")
	out = OS.get_environment("EDD_CAPTURE_DIR")
	config = args[0]
	for directory in ["frames", "measure", "crops"]:
		var result := DirAccess.make_dir_recursive_absolute(out.path_join(directory))
		if result != OK:
			push_error("Could not create survey output directory: " + error_string(result))
			quit(1)
			return
	story = root.get_node("Story")
	size_px = DisplayServer.window_get_size()
	var expected := Vector2i(1920,1080) if config.begins_with("1080") else Vector2i(1280,720)
	if expected != size_px:
		size_px = expected
		DisplayServer.window_set_size(size_px)
	DisplayServer.window_set_position(Vector2i(0, 30))
	scale_value = 1.2 if config.ends_with("120") else 1.0
	records = FileAccess.open(out.path_join("receipts-" + config + ".jsonl"), FileAccess.WRITE)
	audit = FileAccess.open(out.path_join("dialogue-" + config + ".jsonl"), FileAccess.WRITE)
	L.apply("en")
	Settings.language = "en"
	Settings.text_scale = scale_value
	Settings.fullscreen = false
	if Settings.save_settings() != OK:
		printerr("Could not write the isolated survey settings")
		quit(1)
		return
	seed(7)
	load("res://scripts/main.gd").next_seed = 7
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.player.set_physics_process(false)
	var ui = game.ui
	ui.set_process(false)
	await settle(12)
	target = facing_target()
	ui.prologue_btn.grab_focus()
	print("CAPTURE draw expected")
	await shot("text", "title", {"title":ui.title_panel})
	ui.open_settings()
	await shot("text", "options", {"options":ui.pause_panel})
	ui.close_settings()
	ui._open_credits()
	await shot("text", "credits", {"credits":ui.credits_panel})
	ui._close_credits()
	game._start_game()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.player.can_look = false
	game.player.can_move = false
	state = "day"
	game._process_prep(0)
	await shot("text", "arrival-hud", {"objective":ui.objectives, "clock":ui.clock_label, "toast":ui.toast})
	game._add_departure_loupe(preload("res://scripts/world_builder.gd").new(game))
	story.departure_done = true
	story.prologue_done = true
	story.plan.assign(["rules_first"])
	game._came_from_departure = true
	await world_prompts()
	if scale_value == 1.0:
		await face_views()
		await props("signs")
	await line_stream(Content.briefing(false), "briefing")
	await line_stream(Content.cottingham_first(), "cottingham")
	await line_stream(Content.eddington_prep(4,false,false,0), "prep-choices")
	await line_stream(Content.plan_text(), "exposure-plan")
	await line_stream(Content.oxford_text(), "oxford-plate")
	game._interact("sundy")
	await line_stream(ui._seq.duplicate(true), "sundy")
	await overlays()
	state = "pre-contact-30s"
	game.prep_left = 30.0
	game._process_prep(0.0)
	await shot("text", "countdown-hud", {"objective":ui.objectives, "clock":ui.clock_label, "prompt":ui.prompt_label})
	await world_prompts()
	if scale_value == 1.0:
		await face_views()
		await props("crescents")
	await totality()
	await create_timer(2.05).timeout
	state = "darkroom-transition"
	aim(game.player.camera.global_position, game.world.measure_pos)
	await shot("text", "night-caption", {"caption":ui.caption})
	await create_timer(4.20).timeout
	state = "night"
	target = facing_target()
	if ui.dialog_active():
		ui.dialog_panel.hide()
		ui.dialogue_portrait.hide()
		ui._seq.clear()
		game._on_dialogue_done({})
	game._process_interaction(0)
	await shot("text", "darkroom-hud", {"objective":ui.objectives,"prompt":ui.prompt_label})
	await world_prompts()
	if scale_value == 1.0:
		await face_views()
		await props("fireflies")
	focus_speakers.clear()
	await line_stream(Content.night_intro(game.sim.plates.size()), "night-intro")
	await line_stream(Content.rules_prompt(true, 0), "rules")
	await line_stream(Content.rules_prompt(false, 1), "rules-alternate", false)
	await line_stream(Content.bet_prompt({}), "prediction")
	await line_stream(Content.comparison_errand(), "comparison-errand")
	await line_stream(Content.comparison_fetched(), "comparison-fetched")
	await line_stream(Content.press_eddington(0), "press-eddington")
	await line_stream(Departure.principe_workbook("", game.sim.plates, game.plate_changed), "workbook")
	await overlays()
	game.sim.rule_id = "strict"
	game._open_viewer()
	await shot("text", "plate-viewer", {"plate viewer":ui.viewer})
	ui.close_viewer()
	game._begin_coda()
	if game._camera_turn:
		game._camera_turn.kill()
	state = "coda"
	target = facing_target()
	await line_stream(Coda.opening(), "coda-opening")
	game._busy = false
	game.coda_step = game.CodaStep.WORKBOOK
	game._refresh_objectives()
	await world_prompts()
	game.coda_step = game.CodaStep.LOUPE
	game._refresh_objectives()
	await world_prompts()
	await line_stream(Coda.ashby_answer(2,true,false), "coda-loupe")
	await line_stream(Coda.small_numbers(true,false), "coda-reprise")
	await line_stream(Coda.workbook_again(), "coda-reread")
	await line_stream(Coda.kit_close("close", 1), "coda-kit")
	game._telegram = 3
	game._reason = 3
	game._grade = Judgment.grade(game.sim, "none", "nostars")
	game._show_ending()
	state = "ending"
	await shot("text", "ending", {"ending":ui.ending_panel})
	ui._toggle_ending_review()
	await shot("text", "ending-review", {"ending review":ui.ending_panel})
	ui._toggle_ending_review()
	ui._toggle_ending_history()
	await shot("text", "ending-history", {"ending history":ui.ending_panel})
	ui._toggle_ending_history()
	# The last shot resumes inside frame_post_draw. Reload outside that callback.
	game._restart.call_deferred(true)
	await scene_changed
	game = current_scene
	game.set_process(false)
	game.player.set_physics_process(false)
	game.ui.set_process(false)
	game._start_game()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.player.can_look = false
	game.player.can_move = false
	game._process_prep(0)
	aim(Vector3(2.6, 1.67, 4.2), Vector3(0, 1.4, -1.0))
	state = "replay-day"
	focus_speakers.clear()
	await line_stream(Content.plan_text(), "replay-plan")
	await line_stream(Content.replay_opening(2, true), "replay-opening")
	game.stop_all_audio()
	print("CAPTURE done")
	quit()
