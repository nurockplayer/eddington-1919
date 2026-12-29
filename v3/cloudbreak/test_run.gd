extends SceneTree

var failures := 0


func _initialize() -> void:
	var run = load("res://v3/cloudbreak/run.gd")
	if not run:
		quit(1)
		return
	var night = run.new(1919)
	night.shutter()
	check(not night.sim.is_exposing(), "No light admitted before C2")
	night.trim(-6)
	check(night.aligned(), "Drive can be centred")
	night.advance(-night.clock)
	night.shutter()
	night.advance(0.4)
	night.shutter()
	check(not night.sim.plates[0].usable, "A rushed plate is blank")
	night.shutter()
	check(not night.sim.is_exposing(), "A holder takes time to replace")
	for i in 3:
		var gap = night.sim.gaps[i]
		night.advance(gap.t - night.clock)
		night.shutter()
		night.advance(9.0 if i != 1 else 6.0)
		night.shutter()
	night.advance(5.0)
	night.shutter()
	check(not night.sim.is_exposing() and night.sim.plates.size() == 4, "Four holders only")
	var plate = night.sim.plates[3]
	check(plate.usable and plate.stars > night.sim.plates[0].stars, "Late thinning records stars")
	check(not night.record(0, 0.0) and not night.record(3, 0.0), "Reject blank and unaligned readings")
	var measured: float = night.sim.reading_for_value(plate.value) + 0.08
	check(night.record(3, measured), "The reference and recorded star agree")
	check(is_equal_approx(night.sim.combined().value, night.sim.reading_value(plate))
		and not is_equal_approx(night.sim.combined().value, plate.value), "Report uses the player's dial")
	var lost = run.new(1919)
	lost.advance(301.0 - lost.clock)
	lost.shutter()
	lost.advance(6.0)
	check(lost.sim.plates.size() == 1 and lost.sim.plates[0].sunlit and not lost.sim.is_exposing(),
		"Third contact burns an open plate exactly once")
	check(lost.sim.combined().n == 0, "No invented measurement")
	print("Cloudbreak observation: %d failures" % failures)
	quit(int(failures > 0))


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)
