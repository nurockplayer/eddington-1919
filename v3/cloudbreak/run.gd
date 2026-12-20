extends RefCounted
## One observing assistant's four holders. All times are expedition seconds.

const Sim := preload("res://scripts/eclipse_sim.gd")
const LIMIT := 4
const START := -14.0
const END := Sim.TOTALITY_S
const TOLERANCE := 0.18 # illustrated plate pixels

var sim: Sim
var clock := START
var loaded_at := 0.0
var gust := 0.0


func _init(weather_seed: int) -> void:
	sim = _weather(weather_seed)
	sim.drive_wound = true
	sim.drive_error = 0.6


func _weather(weather_seed: int) -> Sim:
	return Sim.new(weather_seed)


func trim(steps: int) -> void:
	sim.apply_live_drift_disturbance(steps * 0.1)


func aligned() -> bool:
	return absf(sim.drive_error) <= Sim.DRIVE_DEADBAND


func cover(at: float) -> float:
	return sim.cloud_over_sun(maxf(at, 0.0))


func advance(seconds: float) -> void:
	var until := minf(clock + seconds, END + 5.0)
	# Even when the player speeds through cloud, don't skip a thin seam or C3.
	while clock < until:
		var next := minf(until, clock + 0.125)
		if clock < END:
			next = minf(next, END)
		if sim.is_exposing():
			sim.accumulate(next - clock, cover((clock + next) * 0.5))
		for squall: float in [sim.middle_seam_time, sim.gaps[2].t - 15.0]:
			if clock < squall and next >= squall:
				sim.apply_live_drift_disturbance(-0.6 if squall == sim.middle_seam_time else 0.4)
				gust = squall + 4.0
		clock = next
		if clock >= END and sim.is_exposing():
			sim.close_shutter(true)


func shutter() -> void:
	if clock < loaded_at or clock >= END or sim.plates.size() >= LIMIT:
		return
	if sim.is_exposing():
		sim.close_shutter()
		loaded_at = clock + Sim.PLATE_CHANGE_S
	else:
		sim.open_shutter(clock)


func record(index: int, pixels: float) -> bool:
	var p: Dictionary = sim.plates[index]
	if not p.usable or absf(sim.reading_for_value(p.value) - pixels) > TOLERANCE:
		return false
	p.reading = pixels
	p.read = true
	p.included = true
	return true


func diagnosis(p: Dictionary) -> String:
	if p.sunlit:
		return "復光時擋板還開著，日光燒白了底片。"
	if p.duration < 0.5:
		return "擋板關得太快，連日冕也沒有留下。"
	if p.fog >= 0.6:
		return "雲霧的散射光蓋住了星點。厚雲一到就收片。"
	if not p.usable:
		return "只收到 %.1f 秒淨光。等雲薄些，至少收足五顆星。" % p.clear
	if p.trail >= 0.35:
		return "星像拉長了。校準追蹤，或縮短曝光。"
	return "星點清楚。可以拿牛津的同一片星空來比對。"
