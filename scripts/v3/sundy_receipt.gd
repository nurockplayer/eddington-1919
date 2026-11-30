extends RefCounted
## Per-holder plate receipt for the v3 Sundy scene, derived from EclipseSim's
## developed plates and the cloud samples the scene fed into each exposure.

const Lines := preload("res://scripts/v3/sundy_lines.gd")


## What one holder's glass shows: clear_stars / thin_cloud / smear / empty.
static func classify(plate) -> String:
	if plate == null or (plate as Dictionary).is_empty():
		return "empty"
	if plate.sunlit:
		return "smear"
	if int(plate.stars) == 0:
		return "empty"
	if float(plate.trail) >= 0.35:
		return "smear"
	if plate.quality == "good":
		return "clear_stars"
	return "thin_cloud"


static func detail(plate, kind: String) -> Array:
	if plate == null or (plate as Dictionary).is_empty():
		return ["沒有曝光。", "Never exposed."]
	match kind:
		"smear":
			if plate.sunlit:
				return ["陽光灌了進來，整片發白。", "Sunlight flooded in; the glass is fogged white."]
			return ["走速沒穩，%d 顆星拖成了線。" % plate.stars, "The drive wandered; %d stars dragged into lines." % plate.stars]
		"empty":
			return ["雲太厚，玻璃上什麼都沒留下。", "Cloud too thick; nothing on the glass."]
		"clear_stars":
			return ["%d 顆星，點點分明。" % plate.stars, "%d stars, sharp points." % plate.stars]
	return ["雲霧蓋住了，只留下 %d 顆星。" % plate.stars, "Haze over it; only %d stars." % plate.stars]


## One entry per holder that went into the slot. `holder_plates` maps holder
## index -> index into sim.plates; `samples` maps holder index -> densities.
static func build(sim, holders_loaded: int, holder_plates: Dictionary, samples: Dictionary) -> Array:
	var out := []
	for h in holders_loaded:
		var plate = null
		if holder_plates.has(h):
			plate = sim.plates[holder_plates[h]]
		var kind := classify(plate)
		var entry := {
			"holder": h + 1,
			"kind": kind,
			"label": Lines.RECEIPT_CLASSES[kind],
			"detail": detail(plate, kind),
			"exposed": plate != null,
			"seconds": float(plate.duration) if plate != null else 0.0,
			"stars": int(plate.stars) if plate != null else 0,
			"mean_cloud": float(plate.cloudy) / maxf(float(plate.duration), 0.001) if plate != null else 0.0,
			"samples": (samples.get(h, []) as Array).size(),
		}
		out.append(entry)
	return out
