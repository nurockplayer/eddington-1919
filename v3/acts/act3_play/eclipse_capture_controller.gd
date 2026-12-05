extends Node
## Elapsed time and exposure durations are simulated seconds. Progress and transmission are 0–1.

signal totality_progress_changed(progress: float)
signal cloud_transmission_changed(transmission: float)
signal plate_exposed(plate: Dictionary)
signal act_completed(plates: Array[Dictionary])

enum Breech { EMPTY, INSERTED, DRAWN, EXPOSING, SPENT, SHEATHED }

const TOTALITY_SECONDS := 302.0
const PLATE_COUNT := 16
const SETTLE_SECONDS := 1.5
# Through-cloud reconstruction. The last third thins without a clear sky before C3.
const CLOUD := [
	Vector2(0, 0.07), Vector2(24, 0.035), Vector2(76, 0.09),
	Vector2(108, 0.30), Vector2(125, 0.24), Vector2(173, 0.10),
	Vector2(201, 0.19), Vector2(232, 0.44), Vector2(255, 0.37),
	Vector2(268, 0.76), Vector2(286, 0.81), Vector2(302, 0.66),
]

@export_range(0.01, 100.0, 0.01, "or_greater") var time_scale := 1.0

var elapsed := 0.0
var started := false
var completed := false
var breech := Breech.EMPTY
var next_plate := 1
var crated_count := 0
var plates: Array[Dictionary] = []

var _slide_drawn_at := 0.0
var _shutter_opened_at := 0.0


func begin_totality() -> void:
	if started:
		return
	started = true
	totality_progress_changed.emit(0.0)
	cloud_transmission_changed.emit(transmission_at(0.0))


func advance(real_seconds: float) -> void:
	if not started or completed:
		return
	elapsed = minf(elapsed + real_seconds * time_scale, TOTALITY_SECONDS)
	totality_progress_changed.emit(elapsed / TOTALITY_SECONDS)
	cloud_transmission_changed.emit(transmission_at(elapsed))
	if elapsed == TOTALITY_SECONDS:
		stop_exposure()
		completed = true
		act_completed.emit(plates.duplicate(true))


func insert_plate() -> bool:
	if not started or completed or breech != Breech.EMPTY or next_plate > PLATE_COUNT:
		return false
	breech = Breech.INSERTED
	return true


func open_slide() -> bool:
	if completed or breech != Breech.INSERTED:
		return false
	breech = Breech.DRAWN
	_slide_drawn_at = elapsed
	return true


func start_exposure() -> bool:
	if completed or breech != Breech.DRAWN:
		return false
	breech = Breech.EXPOSING
	_shutter_opened_at = elapsed
	return true


func stop_exposure() -> bool:
	if breech != Breech.EXPOSING:
		return false
	breech = Breech.SPENT
	var plate := _score()
	plates.append(plate)
	plate_exposed.emit(plate.duplicate())
	return true


func close_slide() -> bool:
	if completed or breech != Breech.SPENT:
		return false
	breech = Breech.SHEATHED
	return true


func eject_plate() -> bool:
	if completed or breech != Breech.SHEATHED:
		return false
	breech = Breech.EMPTY
	next_plate += 1
	crated_count += 1
	return true


func transmission_at(second: float) -> float:
	for i in range(1, CLOUD.size()):
		var left: Vector2 = CLOUD[i - 1]
		var right: Vector2 = CLOUD[i]
		if second <= right.x:
			return lerpf(left.y, right.y, inverse_lerp(left.x, right.x, second))
	return CLOUD.back().y


func _score() -> Dictionary:
	# Integrate on every cloud/settle breakpoint. Simpson's rule is exact here:
	# transmission and image steadiness are each linear within an interval.
	var duration := elapsed - _shutter_opened_at
	var cuts: Array[float] = [_shutter_opened_at, elapsed]
	for knot: Vector2 in CLOUD:
		if knot.x > _shutter_opened_at and knot.x < elapsed:
			cuts.append(knot.x)
	var settled_at := _slide_drawn_at + SETTLE_SECONDS
	if settled_at > _shutter_opened_at and settled_at < elapsed:
		cuts.append(settled_at)
	cuts.sort()
	var transmitted := 0.0
	var steady_light := 0.0
	for i in range(1, cuts.size()):
		var a := cuts[i - 1]
		var b := cuts[i]
		var mid := (a + b) * 0.5
		transmitted += (b - a) * transmission_at(mid)
		steady_light += (b - a) / 6.0 * (_steady_light_at(a)
			+ 4.0 * _steady_light_at(mid) + _steady_light_at(b))

	var star_signal := steady_light * 10.0
	var fog := duration * 1.1 + (duration - transmitted) * 3.2
	var snr := star_signal / sqrt(star_signal + fog + 12.0)
	var measurable := snr >= 4.0 and fog < 68.0
	var rating := "measurable" if measurable else ("fogged" if fog >= 68.0 else "faint")
	return {
		"number": next_plate, "opened_at": _shutter_opened_at, "duration": duration,
		"mean_transmission": transmitted / duration if duration > 0.0 else 0.0,
		"snr": snr, "measurable": measurable, "rating": rating,
	}


func _steady_light_at(second: float) -> float:
	var settled := clampf((second - _slide_drawn_at) / SETTLE_SECONDS, 0.0, 1.0)
	return transmission_at(second) * lerpf(0.2, 1.0, settled)
