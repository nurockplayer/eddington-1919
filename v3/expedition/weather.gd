extends "res://scripts/eclipse_sim.gd"
## Four invented storm fronts. A break can appear before or after the squall.
## The parent carves these into its moving noise field and integrates actual light.

func _make_gaps() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = run_seed
	var best := r.randi_range(0, 3)
	var other := (best + r.randi_range(1, 3)) % 4
	for i in 4:
		var open := i == best or i == other
		var t := [26.0, 99.0, 175.0, 247.0][i] as float
		var gap := {
			"t": t + r.randf_range(-8.0, 19.0),
			"d": r.randf_range(12.5, 17.0) if open else r.randf_range(7.0, 12.0),
			"depth": r.randf_range(0.05, 0.20) if open else r.randf_range(0.39, 0.65),
		}
		if i == 1:
			gap.seam = true
			gap.d += 9.0
		gaps.append(gap)


func develop(raw: Dictionary, index: int) -> Dictionary:
	var p := super.develop(raw, index)
	p.deep = raw.get("deep", false)
	p.samples = {}
	p.usable = p.stars >= (7 if p.deep else 5) and p.fog < 0.60 and p.trail < 0.55
	# The fainter, inner star has a longer radial displacement. A more precise
	# setting is possible there, at the cost of exposing through another gust.
	if p.deep:
		p.sigma *= 0.79
		p.value = EINSTEIN + (p.value - EINSTEIN) * 0.79
	return p


func measured_sigma(p: Dictionary) -> float:
	var base := super.measured_sigma(p)
	var half_range: float = absf(p.samples[0] - p.samples[1]) * 0.5
	return sqrt(base * base + half_range * half_range)
