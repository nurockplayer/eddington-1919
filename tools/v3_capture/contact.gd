extends SceneTree

const Autoplay := preload("res://scripts/v3/sundy_autoplay.gd")
const DT := 1.0 / 60.0

var _seen := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	var out := OS.get_environment("EDD_CAPTURE_DIR")
	var receipt_clock := -1.0
	var ctl = preload("res://scenes/v3/sundy_totality.tscn").instantiate()
	ctl.run_seed = 77
	ctl.skip_rehearsal = true
	ctl.manual = true
	ctl.save_path = out.path_join("receipt.cfg")
	root.add_child(ctl)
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
		}
		await RenderingServer.frame_post_draw
		for mark: String in marks:
			if marks[mark] and not _seen.has(mark):
				_seen[mark] = true
				var filename := mark + ".png"
				assert(root.get_texture().get_image().save_png(out.path_join(filename)) == OK)
				var clock := "T%+.2f" % ctl.eclipse_clock if b <= ctl.Beat.LOCK else "t=%.2f, C3%+.2f" % [ctl.t_game, since_c3]
				frames.store_line("| %s | %s, %s | %s JST |" % [filename, ctl.BEAT_NAMES[b], clock, Time.get_datetime_string_from_system(false, true)])
	var count := Engine.get_process_frames() - first + 1
	frames.close()
	var clip_range := FileAccess.open(out.path_join("movie-range"), FileAccess.WRITE)
	clip_range.store_line("%d %d" % [first, count])
	clip_range.close()
	ctl.queue_free()
	await process_frame
	print("CAPTURE done")
	quit()
