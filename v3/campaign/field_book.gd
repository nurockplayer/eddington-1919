extends "res://v3/expedition/logbook.gd"


class Storm extends "res://v3/expedition/weather.gd":
	const SQUALL_SECONDS := 7.0
	var spring := false
	var bearing := false
	var hood := false
	var guarded := false
	var manual := false
	var old_sky := false

	func _init(weather_seed: int, legacy := false) -> void:
		old_sky = legacy
		super(weather_seed)

	func _make_gaps() -> void:
		if old_sky:
			super._make_gaps()
			return
		# Fictional fronts carved into the same texture the camera samples.
		# Two narrow openings bracket two stretches of translucent cloud.
		# The front never reacts to a choice, shutter state or handoff.
		var rng := RandomNumberGenerator.new()
		rng.seed = run_seed
		for front in [[26.5, 7.0, 0.11], [96.0, 12.5, 0.48], [196.0, 11.5, 0.54], [282.0, 9.0, 0.10]]:
			var gap := {"t": front[0] + rng.randf_range(-2.0, 2.0), "d": front[1] + rng.randf_range(-0.45, 0.45),
				"depth": front[2] + rng.randf_range(-0.035, 0.035)}
			if gaps.size() == 1:
				gap.seam = true
			gaps.append(gap)

	func accumulate_light(dt: float, density: float) -> void:
		super.accumulate_light(dt, density)
		# The hood blocks a fraction of the scattered light, not the cloud.
		if hood:
			_open.cloudy -= dt * density * 0.28

	func drift_rate() -> float:
		var rate := super.drift_rate()
		return lerpf(CENTERED_DRIFT_RATE, rate, 0.5) if bearing else rate

	func squall_time() -> float:
		return INF if old_sky else gaps[3].t + 3.0

	func accumulate_drive(dt: float) -> void:
		super.accumulate_drive(dt)
		if old_sky or _open.is_empty() or absf(drive_error) <= DRIVE_DEADBAND:
			return
		# The canvas strains for seven seconds. Only time actually spent
		# exposing off-centre in that wind contributes to the extra streak.
		# accumulate_light has already moved the end of this exposure.
		var squall := squall_time()
		var end: float = _open.start + _open.duration
		var overlap := minf(end, squall + SQUALL_SECONDS) - maxf(end - dt, squall)
		if overlap > 0.0:
			var smear := drive_error * overlap * (0.105 if bearing else 0.21)
			_open.drive_trail += absf(smear)
			_open.signed_drive_trail += smear

	func apply_live_drift_disturbance(change: float) -> void:
		if not manual:
			if guarded:
				guarded = false
				return
			if spring:
				spring = false
				return
		super.apply_live_drift_disturbance(change)


const TURN := 6.0
const CONTACT_LEAD := 8.0
const CONTACT_TAIL := 3.0
var contact := -1.0
var rack := false
var glimpse := "none"
var handoff := -1.0
var legacy := false
var damp_case := false
var dry_line := false


func _init(weather_seed: int, old_sky := false) -> void:
	legacy = old_sky
	super(weather_seed)


func _weather(weather_seed: int) -> Sim:
	return Storm.new(weather_seed, legacy)


func fit(facts: Dictionary) -> void:
	var weather := sim as Storm
	weather.bearing = facts.get("island_kit") == "bearing"
	damp_case = facts.get("wet_case", false)
	dry_line = facts.get("dry_line", false)
	rack = facts.get("island_kit") == "rack"
	weather.hood = facts.get("cargo") == "hood"
	weather.spring = facts.get("cargo") == "spring"


func trim(steps: int) -> void:
	(sim as Storm).manual = true
	super.trim(steps)
	(sim as Storm).manual = false


func sharing() -> bool:
	return handoff >= 0.0 and glimpse == "none"


func can_offer() -> bool:
	return handoff < 0 and clock >= 3.6 and clock + TURN <= END and not sim.is_exposing()


func offer_lens() -> bool:
	if not can_offer():
		return false
	handoff = clock
	return true


func take_back() -> void:
	if sharing():
		glimpse = "cut"


func clear_looks() -> int:
	# Take the same samples after reloading mid-turn, independent of frame rate.
	if handoff < 0.0 or glimpse == "cut":
		return 0
	var visible := 0
	for i in 48:
		if cover(handoff + (float(i) + 0.5) / 8.0) < 0.38:
			visible += 1
	return visible


func stowed() -> bool:
	return sim.plates.size() == LIMIT


func at_contact() -> bool:
	return clock >= END - CONTACT_LEAD and clock <= END + CONTACT_TAIL


func mark_contact() -> bool:
	# The stopwatch is a separate record. It cannot close an open shutter.
	if contact >= 0 or not at_contact() or sharing() or sim.is_exposing():
		return false
	contact = clock
	return true


func last_wind() -> float:
	return (sim as Storm).squall_time()


func advance(seconds: float) -> void:
	# Kit has to put the holder down to look. Delay only the part of this
	# step inside his turn. The deadline itself already travels in the save.
	if sharing() and not stowed() and loaded_at > clock:
		loaded_at += clampf(seconds, 0.0, maxf(0.0, handoff + TURN - clock))
	# Once the last plate is in its case the drive is uncoupled. Still advance
	# time normally for the loan, the cloud bank and the return of daylight.
	if stowed():
		clock = minf(clock + seconds, END + 5.0)
	else:
		# One last tug on the drive, inside the late opening. Split the
		# integration at the gust so a long frame never smears earlier light.
		var wind := last_wind()
		if clock < wind and clock + seconds >= wind:
			var lead := wind - clock
			super.advance(lead)
			sim.apply_live_drift_disturbance(-0.5)
			gust = wind + 4.0
			seconds -= lead
		super.advance(maxf(0.0, seconds))
	if sharing() and clock >= handoff + TURN:
		glimpse = "seen" if clear_looks() >= 8 else "cloud"


func shutter() -> void:
	if sharing():
		return
	var open := sim.is_exposing()
	super.shutter()
	if open and not sim.is_exposing():
		if rack:
			loaded_at = clock + 2.5
		if damp_case:
			loaded_at += 1.0 if dry_line else 2.0


# Only used once the whole tray has been developed (or in the short
# crossing's automatic bath). No simulated deflection or answer is exposed.
func impressions() -> Array:
	var sheets := []
	for plate in sim.plates:
		sheets.append({"sunlit": plate.sunlit, "fog": plate.fog, "trail": plate.trail,
			"field": sim.star_offsets.slice(0, plate.stars), "sigma": plate.sigma, "deep": plate.deep,
			"clear": plate.clear, "usable": plate.usable, "exposure": plate.duration,
			"wind": plate.start < last_wind() and plate.start + plate.duration > last_wind()})
	return sheets


func proof_notes() -> Array:
	var notes := []
	for plate in sim.plates:
		var target := "內圈" if plate.deep else "外圈"
		var result := "%d 顆星" % plate.stars
		if not plate.usable:
			if plate.sunlit:
				result = "復光燒白"
			elif plate.fog >= 0.60:
				result = "霧光蓋住了星點"
			elif plate.trail >= 0.55:
				result = "星點拖成線"
			else:
				result = "星光太淡"
		notes.append("%s　%.1f 秒　%s" % [target, plate.clear, result])
	return notes
