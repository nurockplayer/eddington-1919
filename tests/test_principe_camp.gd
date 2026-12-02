extends "res://tests/test_v2_e2e.gd"
## Real title-to-darkroom routes. The windowed launcher uses the same checks and saves the camp frames.

const ARRIVAL := "res://assets/art/stages/principe_camp_arrival.jpg"
const DEBRIEF := "res://assets/art/stages/principe_camp_debrief.jpg"
const MARKS := "res://assets/art/stages/principe_camp_marks.json"
const SIZES := [Vector2i(1280, 720), Vector2i(1920, 1080)]

var _out := OS.get_environment("EDD_CAPTURE_DIR")
var _frames: PackedStringArray


func _run() -> void:
	if _out.is_empty():
		OS.set_environment("EDD_SETTINGS_PATH", "res://.godot/camp-%d.cfg" % OS.get_process_id())
	else:
		print("CAPTURE staging")
	Engine.time_scale = 8.0
	for i in 4:
		var cambridge := i % 2 == 0
		var reduced := i >= 2
		var good := i in [1, 2]
		var dimensions: Vector2i = SIZES[i % 2]
		var label := "%s-%s-motion-%s-%dp" % ["cambridge" if cambridge else "direct",
			"good" if good else "zero", "reduced" if reduced else "full", dimensions.y]
		L.apply("en")
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
		GameSettings.reduced_motion = reduced
		root.size = dimensions
		print("Camp route: ", label)
		var passed := await _camp_route(cambridge, good, label, dimensions, i == 0)
		await current_scene._audio.stop_and_drain()
		if not passed:
			print("Príncipe camp suite: %d checks, 1 failure" % _checks)
			quit(1)
			return
	if not _out.is_empty():
		var index := FileAccess.open(_out.get_base_dir().path_join("index.md"), FileAccess.WRITE)
		index.store_string("# Príncipe camp\n\n`%s`\n\n" % OS.get_environment("EDD_CAMP_CAPTURE_COMMAND"))
		index.store_line("| Frame | State | Locale | Text scale | Reduced motion | Size | Time |")
		index.store_line("| --- | --- | --- | --- | --- | --- | --- |")
		index.store_string("\n".join(_frames) + "\n")
		index.close()
		print("CAPTURE done")
	print("Príncipe camp suite: %d checks, 0 failures" % _checks)
	quit()


func _camp_route(cambridge: bool, good: bool, label: String, dimensions: Vector2i, first: bool) -> bool:
	if cambridge:
		if not await _reach_principe():
			return false
	else:
		_stages = current_scene._stages
		_curtain = current_scene._curtain
		_dialogue = current_scene._dialogue
		if not await _arrive("Main scene → Title", "title_screen"):
			return false
		if not await _press(_stages, L.t("v2.title.start_eclipse")) or not await _arrive("Title → Príncipe", "act2_principe"):
			return false
		if not await _finish_dialogue("Príncipe direct arrival"):
			return false

	var act: Control = _stages.get_child(0)
	var camp: V2StageView = act.get_node("Camp")
	if not _check(camp._bg_rect.texture.resource_path == ARRIVAL, "Arrival uses the storm plate"):
		return false
	if not await _check_marks(camp):
		return false
	root.size = dimensions
	var eddington := "v2.principe.hotspot.eddington"
	var coelostat := "v2.principe.hotspot.coelostat"
	L.apply("ja")
	await process_frame
	if not _check(_button(camp, L.t(eddington)) != null and _button(camp, L.t(coelostat)) != null,
			"Both visible camp hotspots refresh when the locale changes"):
		return false
	L.apply("en")
	await process_frame
	if not await _capture("arrival", label, dimensions, first):
		return false
	if not await _press_arrival_caption(camp, L.t(eddington)) or not _check(
			_dialogue._current.get("t") == "v2.story.principe.arrival.shutter_advice", "Eddington opens shutter advice"):
		return false
	if not await _finish_dialogue("Eddington's advice") or not await _press_arrival_caption(camp, L.t(coelostat)):
		return false
	if not await _press(_stages, L.t("v2.station.warmup.skip")):
		return false
	var station: Control = act._station
	var sim: Sim = station._sim
	if not await _expect("Totality enables the shutter", func():
			return _button(station, L.t("v2.station.shutter.open") % L.t("v2.station.key.space")) != null):
		return false
	if good:
		var gap_time: float = sim.gaps[2].t
		station._advance_totality((gap_time - station._t_game - 4.0) / Sim.TIME_SCALE)
		Engine.time_scale = 1.0
		var centered := await _center_drive_with_keys(sim)
		Engine.time_scale = 8.0
		if not centered:
			return false
		station._advance_totality((gap_time + 1.0 - station._t_game) / Sim.TIME_SCALE)
		_key(KEY_SPACE)
		station._advance_totality(9.0 / Sim.TIME_SCALE)
		_key(KEY_SPACE)
	if not _check(sim.plates.size() == int(good) and sim.count_quality("good") == int(good),
			"Observation records %s (seed %d, plates %s)" % ["one good plate" if good else "zero exposures", sim.run_seed, sim.plates]):
		return false

	var first_line := [false]
	_dialogue.line_shown.connect(func(entry: Dictionary):
		first_line[0] = entry.get("t") == "v2.story.principe.debrief.sunlight" \
			and camp._bg_rect.texture.resource_path == DEBRIEF \
			and not station.is_visible_in_tree() and not camp._hotspot_layer.is_visible_in_tree()
	, CONNECT_ONE_SHOT)
	station._advance_totality(Sim.TOTALITY_S / Sim.TIME_SCALE)
	if not await _expect("Third contact opens the debrief", func(): return _dialogue.active):
		return false
	if not _check(first_line[0], "The sunlit plate is in place as the first debrief line opens"):
		return false
	if not _out.is_empty():
		current_scene._dialogue._finish_reveal()
	if not await _capture("debrief-first-line", label, dimensions, false):
		return false
	if not await _finish_dialogue("Record the Príncipe page"):
		return false
	return await _arrive("Príncipe → Darkroom", "act3_darkroom")


func _press_arrival_caption(camp: V2StageView, title: String) -> bool:
	await _observe()
	await process_frame
	var button := _button(camp, title)
	if not _check(button != null, "Available hotspot: " + title):
		return false
	var caption: Control = button.get_node("Caption")
	var point := caption.get_global_rect().get_center()
	if not _check(not button.get_global_rect().has_point(point), "Caption click is outside the original target: " + title):
		return false
	var click := InputEventMouseButton.new()
	click.position = point
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)
	return true


func _check_marks(camp: V2StageView) -> bool:
	var marks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MARKS))[ARRIVAL.get_file()]
	var tex_size := camp._bg_rect.texture.get_size()
	if not _check(roundi(marks.eddington_torso[2] * tex_size.x) == 51, "Arrival torso target is 51 source pixels wide"):
		return false
	for dimensions: Vector2i in SIZES:
		root.size = dimensions
		await process_frame
		if not _check(root.size == dimensions, "Window size is %s" % dimensions):
			return false
		for locale: String in L.LOCALES:
			L.apply(locale)
			await process_frame
			for extreme in [Vector2(9, 6), Vector2(-9, -6)]:
				# Exercise the production layout at the endpoints without relying on the OS cursor.
				camp._cur_parallax = extreme
				camp._process(0.0)
				if not _check_arrival_layout(camp, marks, tex_size, dimensions):
					return false
	L.apply("en")
	return true


func _check_arrival_layout(camp: V2StageView, marks: Dictionary, tex_size: Vector2, dimensions: Vector2i) -> bool:
	var background := camp._bg_rect
	var cover := maxf(background.size.x / tex_size.x, background.size.y / tex_size.y)
	var drawn_size := tex_size * cover
	var origin := background.get_global_rect().get_center() - drawn_size * 0.5
	var screen := root.get_stretch_transform()
	var projected := {}
	for key: String in marks:
		var values: Array = marks[key]
		projected[key] = screen * Rect2(origin + Vector2(values[0], values[1]) * drawn_size,
			Vector2(values[2], values[3]) * drawn_size)
	for id in ["eddington", "coelostat"]:
		var target: Rect2 = projected["eddington_torso" if id == "eddington" else id]
		var marker: Button = camp._hotspots[id]
		var center: Vector2 = screen * marker.get_global_rect().get_center()
		var context := "%s at %s, locale=%s, reduced=%s, parallax=%s" % [
			id, dimensions, L.current(), GameSettings.reduced_motion, camp._bg_holder.position]
		if not _check(target.has_point(center) and center.distance_to(target.get_center()) < 1.0,
				"%s click center %s in %s" % [context, center, target]):
			return false
		var caption: Rect2 = screen * marker.get_node("Caption").get_global_rect()
		var gap := (target.position - caption.end).max(caption.position - target.end).max(Vector2.ZERO)
		if not _check(gap.length() <= 40.0 and Rect2(Vector2.ZERO, Vector2(dimensions)).encloses(caption)
				and not caption.intersects(projected.eddington_head_and_torso)
				and not caption.intersects(projected.cottingham_head_and_torso),
				"%s label %s clears both people and stays by its target" % [context, caption]):
			return false
	return true


func _capture(state: String, label: String, dimensions: Vector2i, first: bool) -> bool:
	if _out.is_empty():
		return true
	if first:
		print("CAPTURE draw expected")
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var file := "%s-%s.png" % [state, label]
	if not _check(frame.get_size() == dimensions and frame.save_png(_out.path_join(file)) == OK, "Save %s" % file):
		return false
	var jst := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600, true)
	_frames.append("| [%s](%s/%s) | %s | %s | %.2f | %s | %s | %s JST |" %
		[file, _out.get_file(), file, state, L.current(), GameSettings.text_scale,
			GameSettings.reduced_motion, dimensions, jst])
	if first:
		print("CAPTURE first frame saved")
	return true
