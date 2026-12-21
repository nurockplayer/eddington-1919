extends SceneTree
## No shadow score for helping Kit. His six seconds use the same sky as a plate.
var failures := 0


func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", why)


func _initialize() -> void:
	var Book = load("res://v3/campaign/field_book.gd")
	var watch = Book.new(1919)
	if not watch.has_method("offer_lens"):
		printerr("FAIL: no way to give Kit the eyepiece")
		quit(1)
		return
	check(not watch.offer_lens(), "No handoff outside totality")
	watch.advance(21.0)
	check(watch.offer_lens(), "Give Kit the first cloudy interval")
	watch.advance(2.0)
	watch.shutter()
	check(watch.sharing() and not watch.sim.is_exposing(), "Handoff excludes exposure")
	watch.advance(4.0)
	check(watch.glimpse == "cloud" and not watch.sharing(), "All six seconds obscured")
	check(watch.sim.plates.is_empty() and not watch.offer_lens(), "A single turn, no plate fabricated")
	for seed_value in [1919, 1920, 1923]:
		var fresh = Book.new(seed_value)
		var start: float = 0
		for gap in fresh.sim.gaps:
			if gap.depth < 0.35:
				start = gap.t + 1.0
				break
		fresh.advance(start - fresh.clock)
		check(fresh.offer_lens(), "Share in a clear spell")
		for i in 48:
			fresh.advance(0.125)
		check(fresh.glimpse == "seen" and is_equal_approx(fresh.clock, start + 6.0), "Kit saw the corona")
		check(fresh.sim.plates.is_empty(), "A memory is not a measurement")
		fresh.shutter()
		check(fresh.sim.is_exposing(), "Shutter returned")
	var interrupted = Book.new(1919)
	interrupted.advance(22.0)
	interrupted.shutter()
	check(not interrupted.offer_lens(), "Do not steal a live exposure")
	interrupted.advance(1.0)
	interrupted.shutter()
	interrupted.advance(5.0)
	check(interrupted.offer_lens(), "Offer after changing plates")
	interrupted.advance(2.5)
	interrupted.take_back()
	check(interrupted.glimpse == "cut" and not interrupted.sharing(), "Recover the eyepiece early")
	var late = Book.new(1919)
	late.advance(late.END - late.clock - 5)
	check(not late.offer_lens(), "Need six seconds before third contact")
	print("Six seconds: %d failures" % failures)
	quit(int(failures > 0))
