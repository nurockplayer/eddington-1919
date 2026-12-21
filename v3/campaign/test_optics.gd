extends SceneTree

var errors := 0


func _initialize() -> void:
	var Book = load("res://v3/campaign/field_book.gd")
	if not Book:
		quit(1)
		return
	var plain = Book.new(1919)
	var reinforced = Book.new(1919)
	reinforced.fit({"island_kit": "bearing", "cargo": "hood"})
	for book in [plain, reinforced]:
		book.advance(-book.clock)
		book.shutter()
		book.advance(10.0)
		book.shutter()
	var a: Dictionary = plain.sim.plates[0]
	var b: Dictionary = reinforced.sim.plates[0]
	check(is_equal_approx(a.clear, b.clear) and b.fog < a.fog, "Hood reduces scatter, adds no starlight")
	check(is_equal_approx(a.drive_trail, b.drive_trail * 2), "Bearing halves excess drag")
	var fast = Book.new(1923)
	fast.fit({"island_kit": "rack", "cargo": "spring"})
	fast.advance(-fast.clock)
	fast.shutter()
	fast.advance(3.0)
	fast.shutter()
	check(is_equal_approx(fast.loaded_at - fast.clock, 2.5), "Rack changes the reload time")
	fast.trim(-6)
	fast.advance(fast.sim.middle_seam_time + 1.0 - fast.clock)
	check(fast.aligned() and not fast.sim.spring, "A spare spring absorbs one gust")
	fast.advance(fast.sim.gaps[2].t - fast.clock)
	check(not fast.aligned(), "Second gust is live")
	var lab = load("res://v3/campaign/laboratory.gd").new(1919, {})
	var solve = load("res://v3/campaign/solve_laboratory.gd")
	var steps := 0
	var done := false
	while steps < 240 and not done:
		steps += 1
		done = lab.press(solve.next_key(lab))
		var copy = lab.get_script().new(1919, {})
		copy.s = bytes_to_var(var_to_bytes(lab.s))
		lab = copy
	check(done and lab.evidence().standards == 5, "Every calibration survives resumption")
	print("Laboratory steps ",steps)
	print("Campaign optics: %d failures" % errors)
	quit(int(errors > 0))


func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ", message)
		errors += 1
