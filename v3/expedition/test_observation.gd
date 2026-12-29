extends SceneTree
var failed := 0


func _initialize() -> void:
	var logbook = load("res://v3/expedition/logbook.gd")
	if not logbook:
		quit(1)
		return
	var opportunities := 0
	var late := 0
	for seed_number in range(1919, 1943):
		var run = logbook.new(seed_number)
		run.trim(-6)
		var seen := 0
		var late_clear := false
		for g in run.sim.gaps:
			if run.cover(g.t + 3) < 0.35:
				seen += 1
				if g.t > 202:
					late_clear = true
		opportunities += int(seen >= 2)
		late += int(late_clear)
	check(opportunities == 24, "Two distinct openings in each sampled sky")
	check(late > 0 and late < 24, "Waiting until the end is no guarantee")
	var run = logbook.new(1919)
	var game = load("res://v3/expedition/expedition.gd").new()
	game.book = run
	var scratch := "/private/tmp" if OS.get_name() == "macOS" else OS.get_cache_dir()
	game.save_path = scratch.path_join("edd-checkpoint-%d.dat" % OS.get_process_id())
	game._checkpoint(false)
	var previous: Dictionary = game.saved
	var temp: String = game.save_path + ".writing"
	check(DirAccess.make_dir_absolute(temp) == OK, "Block the next checkpoint")
	game._checkpoint(true)
	check(FileAccess.open(game.save_path, FileAccess.READ).get_var() == previous, "Keep the previous checkpoint")
	check(game.message == "無法寫入觀測簿。這一局仍可繼續。", "Explain checkpoint failure")
	DirAccess.remove_absolute(temp)
	# Model a flush that reported success but left only the length prefix.
	var original := FileAccess.get_file_as_bytes(game.save_path)
	var short_file := FileAccess.open(temp, FileAccess.WRITE)
	short_file.store_32(original.size() - 4)
	short_file.close()
	check(not game._commit_save(temp, original.size()), "Reject a truncated checkpoint")
	check(FileAccess.get_file_as_bytes(game.save_path) == original, "Preserve every checkpoint byte")
	game._checkpoint(true)
	check(FileAccess.open(game.save_path, FileAccess.READ).get_var().desk, "Retry after a short write")
	DirAccess.remove_absolute(game.save_path)
	game.free()
	run.trim(-6)
	for g in run.sim.gaps:
		run.advance(g.t - run.clock)
		run.trim(roundi(-run.sim.drive_error * 10))
		run.shutter()
		run.advance(9.0)
		run.shutter()
	var good := 0
	for p in run.sim.plates:
		if not p.usable:
			check(not run.measure(p, 0, 1.0), "A spoilt plate cannot be read")
			continue
		good += 1
		var r: float = run.displacement(p, 0, 1.72)
		run.measure(p, 0, r)
		check(not p.read, "One reference is insufficient")
		run.measure(p, 1, run.displacement(p, 1, 1.78))
		check(is_equal_approx(run.sim.reading_value(p), 1.75), "Mean of two player settings")
		if good == 1:
			check(run.verdict() == "ambiguous", "One photograph is provisional")
	check(good >= 2 and run.verdict() == "favors_e", "Two agreeing plates support a prediction")
	var first: Dictionary = run.sim.included_usable()[0]
	run.measure(first, 1, run.displacement(first, 1, 0.5))
	check(run.verdict() == "ambiguous", "Conflicting stars force caution")
	run.measure(first, 1, run.displacement(first, 1, 1.78))
	check(run.verdict() == "favors_e", "Rechecking a star repairs the record")
	var missed = logbook.new(1921)
	missed.advance(301.0 - missed.clock)
	missed.shutter()
	missed.advance(6.0)
	check(missed.sim.plates[0].sunlit and missed.verdict() == "none", "Third contact spoils open glass")
	print("Skies with two openings: %d/24, clear late: %d/24" % [opportunities, late])
	print("Expedition observation: %d failures" % failed)
	quit(int(failed != 0))


func check(ok: bool, note: String) -> void:
	if not ok:
		printerr("FAIL ", note)
		failed += 1
