extends RefCounted

const Sim := preload("res://scripts/eclipse_sim.gd")
const Station := preload("res://scripts/v2/desk_eclipse_station.gd")


static func make_sim() -> RefCounted:
	var sim: RefCounted
	# Use #868's long unwound exposure first, before trimming the drive.
	for i in 32:
		sim = Sim.new(74526 + i)
		sim.open_shutter(0.0)
		sim.accumulate(120.0, 0.0)
		var plate: Dictionary = sim.close_shutter()
		if plate.usable and plate.value > 2.6:
			break
	assert(sim.plates[0].usable and sim.plates[0].value > 2.6)
	sim.drive_wound = true
	sim.drive_error = 0.0
	sim.drive_rate_checked = true
	for i in range(1, Station.MAX_HOLDERS):
		sim.open_shutter(120.0 + 17.0 * i)
		sim.accumulate(12.5, 0.0)
		sim.close_shutter()
	for plate in sim.plates:
		assert(plate.usable)
		plate.read = true
		plate.included = plate.number % 2 == 0
		plate.reading = sim.reading_for_value(plate.value)
	return sim
