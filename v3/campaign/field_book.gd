extends "res://v3/expedition/logbook.gd"


class Storm extends "res://v3/expedition/weather.gd":
	var spring := false
	var bearing := false
	var hood := false
	var guarded := false
	var manual := false

	func accumulate_light(dt: float, density: float) -> void:
		super.accumulate_light(dt, density)
		# The hood blocks a fraction of the scattered light, not the cloud.
		if hood:
			_open.cloudy -= dt * density * 0.28

	func drift_rate() -> float:
		var rate := super.drift_rate()
		return lerpf(CENTERED_DRIFT_RATE, rate, 0.5) if bearing else rate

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
var rack := false
var glimpse := "none"
var handoff := -1.0


func _weather(weather_seed: int) -> Sim:
	return Storm.new(weather_seed)


func fit(facts: Dictionary) -> void:
	var weather := sim as Storm
	weather.bearing = facts.get("island_kit") == "bearing"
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


func advance(seconds: float) -> void:
	super.advance(seconds)
	if sharing() and clock >= handoff + TURN:
		# Sample exactly the offered interval, independent of frame rate and
		# mid-turn saves. One cumulative second of open sky is enough to see.
		var visible := 0
		for i in 48:
			if cover(handoff + (float(i) + 0.5) / 8.0) < 0.38:
				visible += 1
		glimpse = "seen" if visible >= 8 else "cloud"


func shutter() -> void:
	if sharing():
		return
	var open := sim.is_exposing()
	super.shutter()
	if rack and open and not sim.is_exposing():
		loaded_at = clock + 2.5
