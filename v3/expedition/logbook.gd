extends "res://v3/cloudbreak/run.gd"

const Weather := preload("weather.gd")
const Render := preload("res://scripts/plate_render.gd")
const MAX_SPREAD := 0.35
var deep := false


func _weather(weather_seed: int) -> Sim:
	return Weather.new(weather_seed)


func shutter() -> void:
	super.shutter()
	if sim.is_exposing():
		sim._open.deep = deep


func star(p: Dictionary, pass_index: int) -> int:
	return (6 if p.deep else 4) if pass_index else 0


func displacement(p: Dictionary, pass_index: int, arcseconds: float) -> float:
	return arcseconds * Render.EXAGGERATION / sim.star_offsets[star(p, pass_index)].length()


func measure(p: Dictionary, pass_index: int, pixels: float) -> bool:
	if not p.usable:
		return false
	# No comparison against the simulated answer. Each setting is an observation.
	p.samples[pass_index] = pixels / displacement(p, pass_index, 1.0)
	if p.samples.size() == 2:
		p.reading = sim.reading_for_value((p.samples[0] + p.samples[1]) * 0.5)
		p.read = true
		p.included = true
	return true


func inconsistent(p: Dictionary) -> bool:
	return p.read and absf(p.samples[0] - p.samples[1]) > MAX_SPREAD


func verdict() -> String:
	var readings := sim.included_usable()
	if readings.is_empty():
		return "none"
	if readings.size() == 1 or readings.any(inconsistent):
		return "ambiguous"
	for a in readings:
		for b in readings:
			var distance := absf(sim.reading_value(a) - sim.reading_value(b))
			var spread := Vector2(sim.measured_sigma(a), sim.measured_sigma(b)).length()
			if distance > 2 * spread:
				return "ambiguous"
	return sim.evidence_class()


func diagnosis(p: Dictionary) -> String:
	if p.sunlit or p.duration < 0.5 or p.fog >= 0.6:
		return super.diagnosis(p)
	if p.trail >= 0.55:
		return "星像拖得太長。聽見齒輪滑動時，先把追蹤指針調回中央。"
	if not p.usable:
		if p.deep and p.stars >= 5:
			return "內圈的暗星沒留下來。短雲隙時可以改拍外圈。"
		return "淨光只有 %.1f 秒。下次等到雲散開，讓光錶進入金色區間。" % p.clear
	if inconsistent(p):
		return "兩顆星相差超過 0.35″。可以重測，或保留這個疑點。"
	return super.diagnosis(p)
