extends SceneTree

const Camp := preload("res://scenes/v2/act2_principe.tscn")
const Dialogue := preload("res://scenes/v2/dialogue_bar.tscn")
const Audio := preload("res://scripts/v2/audio_director.gd")
const Sim := preload("res://scripts/eclipse_sim.gd")
const Settings := preload("res://scripts/settings.gd")
const DT := 1.0 / 60.0
const MARKS := {-60: "c3-1", 0: "c3", 15: "c3+0.25", 30: "c3+0.5",
	60: "c3+1", 180: "c3+3", 600: "c3+10"}
const CASES := [[62, "gaps"], [64, "gaps"], [64, "open"], [41, "gaps"], [7, "look"]]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	root.content_scale_size = Vector2i(1600, 900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	Settings.load_settings()
	L.apply("en")
	var out := OS.get_environment("EDD_CAPTURE_DIR")
	var manifest := FileAccess.open(out.path_join("frames.md"), FileAccess.WRITE)
	manifest.store_line("| File | State | Captured |\n| --- | --- | --- |")
	var ranges := FileAccess.open(out.path_join("movie-ranges"), FileAccess.WRITE)
	for item: Array in CASES:
		await _capture_case(item[0], item[1], out, manifest, ranges)
	manifest.close()
	ranges.close()
	print("CAPTURE done")
	quit()


func _capture_case(seed_number: int, trace: String, out: String, manifest: FileAccess, ranges: FileAccess) -> void:
	var tag := "%d-%s" % [seed_number, trace]
	var sim := Sim.new(seed_number)
	var camp := Camp.instantiate()
	var dialogue := Dialogue.instantiate()
	var audio := Audio.new()
	root.add_child(camp)
	root.add_child(audio)
	root.add_child(dialogue)
	dialogue.audio_director = audio
	camp.start_act(sim, dialogue, audio, true)
	while dialogue.active:
		dialogue._advance_or_reveal()
	camp._on_hotspot("coelostat")
	var station: Control = camp._station
	station._begin_totality()
	station.set_process(false)
	var stage = station._stage
	var last_gap: Dictionary = sim.gaps.back()
	var last_close: float = Sim.TOTALITY_S if trace == "open" else last_gap.t + last_gap.d + 0.5
	var start_at := minf(last_close - 0.5, Sim.TOTALITY_S - 1.2 * Sim.TIME_SCALE)
	while station._t_game < start_at:
		_input_trace(station, sim, trace)
		station._process(DT)
	var first := Engine.get_process_frames()
	var contact_frame := first - 1
	var clock: float = station._t_game
	while clock < Sim.TOTALITY_S:
		clock += DT * Sim.TIME_SCALE
		contact_frame += 1
	var last_closed_at := -1.0
	var density := sim.cloud_over_sun(Sim.TOTALITY_S)
	var data := FileAccess.open(out.path_join(tag + ".csv"), FileAccess.WRITE)
	data.store_line("frame,c3,stage_s,camera_x,camera_y,zoom,sun_x,sun_y,radius,moon_x,moon_y,cloud_mix,reacted")
	station.c3_locked.connect(func(): print("C3 %s t=%.3f density=%.6f" % [tag, station._t_game, density]))
	if seed_number == 62:
		print("CAPTURE draw expected")
	var debrief_drawn := false
	while true:
		var frame := Engine.get_process_frames()
		var relative := frame - contact_frame
		if relative <= 0:
			var before_time: float = station._t_game
			var open_before := sim.is_exposing()
			_input_trace(station, sim, trace)
			station._process(DT)
			if open_before and not sim.is_exposing():
				last_closed_at = before_time
			if trace == "open" and station._t_game == Sim.TOTALITY_S:
				last_closed_at = sim.plates.back().start + sim.plates.back().duration
			assert((station._t_game == Sim.TOTALITY_S) == (relative == 0), "C3 landed on an unexpected frame")
		if debrief_drawn:
			var before: int = dialogue._body_lbl.visible_characters
			var advance := InputEventKey.new()
			advance.keycode = KEY_SPACE
			advance.pressed = true
			Input.parse_input_event(advance)
			Input.flush_buffered_events()
			assert(not dialogue._revealing and dialogue._body_lbl.visible_characters != before,
				"First debrief input must reveal its line")
		await RenderingServer.frame_post_draw
		if tag == "62-gaps" and frame == first:
			var first_image := root.get_texture().get_image()
			assert(first_image.get_size() == Vector2i(1920, 1080))
			assert(first_image.save_png(out.path_join("clip-start.png")) == OK)
			print("CAPTURE first frame saved")
		if MARKS.has(relative) or debrief_drawn:
			var image := root.get_texture().get_image()
			assert(image.get_size() == Vector2i(1920, 1080), "Expected native 1920×1080: %s" % image.get_size())
			var state: String = "debrief-input" if debrief_drawn else MARKS[relative]
			var filename := "%s-%s.png" % [tag, state]
			assert(image.save_png(out.path_join(filename)) == OK)
			manifest.store_line("| [%s](%s) | %s, frame %d | %s JST |" % [filename, filename, state, relative, Time.get_datetime_string_from_system()])
		if is_instance_valid(stage):
			var native: float = 1080.0 / stage.size.y
			var sun: Vector2 = stage._sun_px * native
			var radius: float = stage._sun_radius_px * native
			var mat: ShaderMaterial = stage.sky_material
			var moon := sun - Vector2(2.15, -0.15) * (1.0 - float(mat.get_shader_parameter("contact"))) * radius
			var pan: Vector2 = stage._layers[1].position * native
			var reacted := 0
			for i in range(2, 5):
				if stage._figures[i].texture == stage.FIGURES[i].textures[stage.REACTIONS[i]]:
					reacted += 1
			data.store_line("%d,%d,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%d" %
				[frame - first, relative, stage._contact, pan.x, pan.y, stage._camera_zoom,
				sun.x, sun.y, radius, moon.x, moon.y, mat.get_shader_parameter("contact_cloud_mix"), reacted])
		if debrief_drawn:
			ranges.store_line("%s %d %d %.3f %.6f" % [tag, first, frame - first + 1, last_closed_at, density])
			break
		debrief_drawn = dialogue.active
		await process_frame
	Input.action_release("st_look_up")
	camp.queue_free()
	dialogue.queue_free()
	audio.queue_free()
	await process_frame


func _input_trace(station: Control, sim: Sim, trace: String) -> void:
	var t: float = station._t_game
	if trace == "look" and t >= Sim.TOTALITY_S - 2.0 * Sim.TIME_SCALE:
		Input.action_press("st_look_up")
	var holder: int = station._holder
	if holder >= sim.gaps.size():
		return
	var gap: Dictionary = sim.gaps[holder]
	var release: float = Sim.TOTALITY_S if trace == "open" and holder == sim.gaps.size() - 1 else gap.t + gap.d + 0.5
	if sim.is_exposing() and t >= release:
		_press(station, KEY_SPACE)
	if station._holder_spent and holder + 1 < sim.gaps.size() and station._change_left == 0.0:
		_press(station, KEY_R)
	elif not station._holder_spent and station._change_left == 0.0 and not sim.is_exposing() and t >= gap.t:
		_press(station, KEY_SPACE)


func _press(station: Control, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	station._input(event)
