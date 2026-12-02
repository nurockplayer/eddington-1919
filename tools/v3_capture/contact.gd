extends SceneTree

const Autoplay := preload("res://scripts/v3/sundy_autoplay.gd")
const DT := 1.0 / 60.0

var _seen := {}


func _initialize() -> void:
	_run.call_deferred()


func _make_scene(save_path: String) -> Node:
	var ctl = preload("res://scenes/v3/sundy_totality.tscn").instantiate()
	ctl.run_seed = 77
	ctl.skip_rehearsal = true
	ctl.manual = true
	ctl.save_path = save_path
	root.add_child(ctl)
	return ctl


func _run() -> void:
	print("CAPTURE staging")
	var out := OS.get_environment("EDD_CAPTURE_DIR")
	var receipt_clock := -1.0
	var ctl = _make_scene(out.path_join("receipt.cfg"))
	var bot := Autoplay.new()
	await process_frame
	while ctl.eclipse_clock < -30.0:
		bot.tick(ctl, DT)
		ctl.step(DT)

	var frames := FileAccess.open(out.path_join("frames.md"), FileAccess.WRITE)
	frames.store_line("| Frame | State | Captured |\n| --- | --- | --- |")
	var first := Engine.get_process_frames()
	print("CAPTURE draw expected")
	await RenderingServer.frame_post_draw
	var first_image := root.get_texture().get_image()
	assert(first_image.get_size() == Vector2i(1920, 1080),
		"Expected a native 1920×1080 frame, got %s" % first_image.get_size())
	assert(first_image.save_png(out.path_join("clip-start.png")) == OK, "Could not save clip-start.png")
	print("CAPTURE first frame saved")

	var since_c3 := -1.0
	while since_c3 < 15.0 - 0.0001:
		await process_frame
		bot.tick(ctl, DT)
		ctl.step(DT)
		var b: int = ctl.beat
		var t: float = ctl.beat_time
		since_c3 = ctl.exit_s + (t if b == ctl.Beat.RECEIPT else 0.0)
		if ctl.kit_page_line >= 0 and receipt_clock < 0.0:
			receipt_clock = t
		var marks := {
			"02_t-10": b == ctl.Beat.PARTIAL and ctl.eclipse_clock >= -10.0,
			"04_t0+3": b == ctl.Beat.LOOKUP and t >= 3.0,
			"05_work_mid": b == ctl.Beat.WORK and ctl.t_game >= 150.0 and ctl.look_amount == 0.0,
			"07_c3-1": b == ctl.Beat.WORK and ctl.t_game >= 302.0 - ctl.totality_speed(),
			"08_c3+1": b == ctl.Beat.CONTACT and since_c3 >= 1.0,
			"09_c3+3": b == ctl.Beat.CONTACT and since_c3 >= 3.0,
			"10_receipt": receipt_clock >= 0.0 and t - receipt_clock >= 0.8,
			"11_c3+0.25": b == ctl.Beat.CONTACT and since_c3 >= 0.25,
			"12_c3+8": since_c3 >= 8.0,
			"13_c3+10": since_c3 >= 10.0,
			"14_c3+0.5": b == ctl.Beat.CONTACT and since_c3 >= 0.5,
		}
		await RenderingServer.frame_post_draw
		for mark: String in marks:
			if marks[mark] and not _seen.has(mark):
				_seen[mark] = true
				var filename := mark + ".png"
				var image := root.get_texture().get_image()
				assert(image.save_png(out.path_join(filename)) == OK)
				var clock := "T%+.2f" % ctl.eclipse_clock if b <= ctl.Beat.LOCK else "t=%.2f, C3%+.2f" % [ctl.t_game, since_c3]
				frames.store_line("| %s | %s, %s | %s JST |" % [filename, ctl.BEAT_NAMES[b], clock, Time.get_datetime_string_from_system(false, true)])
				if mark == "09_c3+3":
					var crop := image.get_region(Rect2i(1160, 440, 630, 390))
					assert(crop.save_png(out.path_join("kneeling-vs-standing.png")) == OK)
					frames.store_line("| kneeling-vs-standing.png | %s, native 630×390 crop of %s | %s JST |" %
						[clock, filename, Time.get_datetime_string_from_system(false, true)])
	var count := Engine.get_process_frames() - first + 1
	var clip_range := FileAccess.open(out.path_join("movie-range"), FileAccess.WRITE)
	clip_range.store_line("%d %d" % [first, count])
	clip_range.close()
	ctl.queue_free()
	await process_frame
	await _capture_clouds(out, frames)
	frames.close()
	print("CAPTURE done")
	quit()


func _capture_clouds(out: String, frames: FileAccess) -> void:
	var ctl = _make_scene(out.path_join("cloud-replay.cfg"))
	var bot := Autoplay.new()
	await process_frame
	# Keep the scene at the same instant for each cloud state. Only move the
	# seed-77 sky field, borrowing its clearest gap, a thin patch and the bank.
	var cloud_times := {}
	for state: String in ["clear", "thin", "thick"]:
		var target: float = {"clear": 0.0, "thin": 0.48, "thick": 0.93}[state]
		var closest := INF
		for i in range(1209):
			var t := i * 0.25
			var difference := absf(ctl.sim.cloud_over_sun(t) - target)
			if difference < closest:
				cloud_times[state] = t
				closest = difference
		var density: float = ctl.sim.cloud_over_sun(cloud_times[state])
		assert({"clear": density < 0.2, "thin": density > 0.4 and density < 0.55, "thick": density >= 0.9}[state])

	while ctl.beat < ctl.Beat.LOOKUP or ctl.beat_time < 3.0:
		bot.tick(ctl, DT)
		ctl.step(DT)
	await _cloud_frames(ctl, frames, out, "totality", "T0+3 s", cloud_times)
	while ctl.beat < ctl.Beat.CONTACT or ctl.exit_s < 0.25:
		bot.tick(ctl, DT)
		ctl.step(DT)
	await _cloud_frames(ctl, frames, out, "c3", "C3+0.25 s", cloud_times)
	while ctl.exit_s < 0.5:
		bot.tick(ctl, DT)
		ctl.step(DT)
	await _cloud_frames(ctl, frames, out, "c3p05", "C3+0.5 s", cloud_times)
	while ctl.exit_s < 1.0:
		bot.tick(ctl, DT)
		ctl.step(DT)
	await _cloud_frames(ctl, frames, out, "c3p1", "C3+1 s", cloud_times)
	ctl.queue_free()


func _cloud_frames(ctl, frames: FileAccess, out: String, phase: String, clock: String, cloud_times: Dictionary) -> void:
	var sky: ShaderMaterial = ctl._sky_mat
	var profile_material := ShaderMaterial.new()
	var profile_shader := Shader.new()
	# Pack core coverage, corona without stars, and sky-plus-halo luminance.
	const COLOR_OUTPUT := "COLOR = vec4(contact_sky, 1.0);"
	assert(sky.shader.code.contains(COLOR_OUTPUT))
	profile_shader.code = sky.shader.code.replace(COLOR_OUTPUT, """
		vec3 luma = vec3(0.299, 0.587, 0.114);
		vec3 corona_sky = mix(sky_before_stars, line_white, corona_alpha * transmittance);
		float ray_luma = corona_alpha > 0.0 ? dot(corona_sky, luma) : 0.0;
		COLOR = vec4(core_light, ray_luma, dot(halo_sky, luma), 1.0);
	""")
	profile_material.shader = profile_shader
	for uniform: Dictionary in sky.shader.get_shader_uniform_list():
		var parameter: StringName = uniform.name
		profile_material.set_shader_parameter(parameter, sky.get_shader_parameter(parameter))
	for state: String in cloud_times:
		var t: float = cloud_times[state]
		sky.set_shader_parameter("cloud_time", t)
		await process_frame
		await RenderingServer.frame_post_draw
		var filename := "cloud_%s_%s.png" % [phase, state]
		var image := root.get_texture().get_image()
		assert(image.save_png(out.path_join(filename)) == OK, "Could not save " + filename)
		frames.store_line("| %s | %s, %s cloud (density %.3f at field time %.2f s) | %s JST |" %
			[filename, clock, state, ctl.sim.cloud_over_sun(t), t, Time.get_datetime_string_from_system(false, true)])
		if phase != "totality":
			if state != "thick":
				var crop := image.get_region(Rect2i(1225, 101, 176, 160))
				crop.resize(704, 640, Image.INTERPOLATE_NEAREST)
				var crop_name := "bead_%s_%s.png" % [phase, state]
				assert(crop.save_png(out.path_join(crop_name)) == OK, "Could not save " + crop_name)
				frames.store_line("| %s | %s, %s cloud, 704×640 crop at 4× | %s JST |" %
					[crop_name, clock, state, Time.get_datetime_string_from_system(false, true)])
			profile_material.set_shader_parameter("cloud_time", t)
			ctl._sky.material = profile_material
			await process_frame
			await RenderingServer.frame_post_draw
			var profile := root.get_texture().get_image().get_region(Rect2i(1140, 24, 320, 320))
			var profile_name := "bead-light_%s_%s.png" % [phase, state]
			assert(profile.save_png(out.path_join(profile_name)) == OK, "Could not save " + profile_name)
			frames.store_line("| %s | %s, %s cloud, 320×320 native bead light profile | %s JST |" %
				[profile_name, clock, state, Time.get_datetime_string_from_system(false, true)])
			ctl._sky.material = sky
