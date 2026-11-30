extends SceneTree
## Windowed capture of the v3 Sundy totality scene (V3_SUNDY_SPEC "Done
## (worker)" frame list). Run through tools/v3_capture/capture.sh only, which
## sets the 1080p window, fixed 60 fps, Movie Maker clip and output folder.
##
## The scene is stepped by exactly 1/60 s per rendered frame with the
## deterministic autoplay player, so stills and the clip follow the same run.
## Starts at T-90 (rehearsal skipped) and quits 3 s after the receipt shows.
##
## User args: --seed=<n> (default 77), --out=<dir> (required).

const Autoplay := preload("res://scripts/v3/sundy_autoplay.gd")
const DT := 1.0 / 60.0

var _out := ""
var _seed := 77
var _ctl
var _bot
var _done := {}
var _receipt_seen_at := -1.0
var _index: FileAccess


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed = int(arg.get_slice("=", 1))
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
	_run.call_deferred()


func _marks() -> Array:
	var c = _ctl
	var B = c.Beat
	return [
		["01_t-60", c.beat == B.PARTIAL and c.eclipse_clock >= -60.0],
		["02_t-10", c.beat == B.PARTIAL and c.eclipse_clock >= -10.0],
		["03_t0+1", c.beat == B.LOOKUP and c.beat_time >= 1.0],
		["04_t0+3", c.beat == B.LOOKUP and c.beat_time >= 3.0],
		["05_work_mid", c.beat == B.WORK and c.t_game >= 150.0 and not c.look_hold and c.look_amount == 0.0],
		["06_lookup_held", c.beat == B.WORK and c.look_hold and c.look_amount >= 1.0],
		["07_c3-1", c.beat == B.WORK and c.t_game >= 302.0 - c.totality_speed()],
		["08_c3+1", c.beat == B.CONTACT and c.exit_s >= 1.0],
		["09_c3+3", c.beat == B.CONTACT and c.exit_s >= 3.0],
		["10_receipt", c.beat == B.RECEIPT and c.kit_page_line >= 0 and c.beat_time - _receipt_seen_at >= 0.8],
	]


func _run() -> void:
	if _out == "":
		printerr("CAPTURE ERROR: --out=<dir> is required")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_index = FileAccess.open(_out.path_join("frames.md"), FileAccess.WRITE)
	_index.store_line("| Frame | Beat | Clock | Captured |\n| --- | --- | --- | --- |")
	_ctl = (load("res://scenes/v3/sundy_totality.tscn") as PackedScene).instantiate()
	_ctl.run_seed = _seed
	_ctl.skip_rehearsal = true
	_ctl.manual = true
	_ctl.save_path = _out.path_join("v3_sundy_capture.cfg")
	root.add_child(_ctl)
	_bot = Autoplay.new()
	_bot.kit_choice = 0
	await process_frame
	var first := root.get_texture().get_image()
	var dry := first == null or first.is_empty()   # headless dry run: marks only
	print("CAPTURE start seed=%d window=%s" % [_seed, "headless dry run" if dry else str(first.get_size())])
	var frames := 0
	while true:
		_bot.tick(_ctl, DT)
		_ctl.step(DT)
		frames += 1
		if _ctl.beat == _ctl.Beat.RECEIPT and _ctl.kit_page_line >= 0 and _receipt_seen_at < 0.0:
			_receipt_seen_at = _ctl.beat_time
		await process_frame
		for m: Array in _marks():
			if m[1] and not _done.has(m[0]):
				_done[m[0]] = true
				if not dry:
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(_out.path_join(m[0] + ".png"))
				var clock := "T%+.1f" % _ctl.eclipse_clock if _ctl.beat <= _ctl.Beat.LOCK else "t=%.1f exit=%.1f" % [_ctl.t_game, _ctl.exit_s]
				_index.store_line("| %s.png | %s | %s | %s JST |" % [m[0], _ctl.BEAT_NAMES[_ctl.beat], clock,
					Time.get_datetime_string_from_system(false, true)])
				print("CAPTURE frame %s" % m[0])
		if _receipt_seen_at >= 0.0 and _ctl.beat_time - _receipt_seen_at >= 3.0:
			break
		if frames > 60 * 60 * 6:
			printerr("CAPTURE ERROR: run did not reach the receipt")
			break
	_index.store_line("\nFrames: %d (%.1f s at 60 fps). Missing: %s" % [frames, frames / 60.0,
		str(_marks().map(func(m): return m[0]).filter(func(n): return not _done.has(n)))])
	_index.close()
	DirAccess.remove_absolute(_out.path_join("v3_sundy_capture.cfg"))
	print("CAPTURE done frames=%d" % frames)
	quit(0 if _done.size() == 10 else 1)
