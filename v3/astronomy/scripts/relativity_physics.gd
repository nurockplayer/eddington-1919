extends RefCounted

enum Model { FLAT, NEWTON, EINSTEIN }

const LIMB_DEFLECTION_ARCSEC := [0.0, 0.875, 1.751]
const MERCURY_ECCENTRICITY := 0.2056
const MERCURY_SEMIMAJOR_AXIS_AU := 0.387098
const MERCURY_ADVANCE_ARCSEC_PER_CENTURY := 42.98
const GAUSSIAN_PROBABLE_ERROR_FACTOR := 0.6744897501960817


## Distance is measured from the Sun's center in solar radii.
static func deflection(model: Model, distance_solar_radii: float,
		arcsec_per_drum_division: float) -> Dictionary:
	var arcsec: float = LIMB_DEFLECTION_ARCSEC[model] / distance_solar_radii
	return {"arcsec": arcsec, "drum_divisions": arcsec / arcsec_per_drum_division}


## One closed osculating ellipse in AU at the elapsed Julian year.
## The origin is the Sun. Drawing ellipses at successive epochs gives the rosette.
static func mercury_orbit_points(elapsed_years: float, segments: int) -> PackedVector2Array:
	var advance_arcsec := MERCURY_ADVANCE_ARCSEC_PER_CENTURY * elapsed_years / 100.0
	var advance := deg_to_rad(advance_arcsec / 3600.0)
	var semiminor_au := MERCURY_SEMIMAJOR_AXIS_AU * sqrt(1.0 - MERCURY_ECCENTRICITY ** 2)
	var points := PackedVector2Array()
	for i in segments:
		var anomaly := TAU * i / segments
		var point := Vector2(
			MERCURY_SEMIMAJOR_AXIS_AU * (cos(anomaly) - MERCURY_ECCENTRICITY),
			semiminor_au * sin(anomaly))
		points.append(point.rotated(advance))
	points.append(points[0])
	return points


## Each reading is an independent reduced limb estimate with instrument, limb_arcsec
## and positive sigma_arcsec. astro_weight scales the Sobral astrograph's contribution
## to the combined estimate, from 0 (excluded) to 1 (full inverse variance).
static func reduce_plates(readings: Array, astro_weight: float) -> Dictionary:
	var sums := {}
	for reading: Dictionary in readings:
		var instrument: String = reading.instrument
		var sigma: float = reading.sigma_arcsec
		var inverse_variance := 1.0 / (sigma * sigma)
		var sum: Dictionary = sums.get_or_add(instrument, {"weight": 0.0, "weighted_limb": 0.0})
		sum.weight += inverse_variance
		sum.weighted_limb += inverse_variance * reading.limb_arcsec

	var estimates := {}
	var combined_weight := 0.0
	var combined_weighted_limb := 0.0
	for instrument: String in sums:
		var sum: Dictionary = sums[instrument]
		estimates[instrument] = _estimate(sum.weighted_limb, sum.weight)
		var multiplier := astro_weight if instrument == "sobral_13_inch" else 1.0
		combined_weight += multiplier * sum.weight
		combined_weighted_limb += multiplier * sum.weighted_limb
	var combined: Variant = null
	if combined_weight > 0.0:
		combined = _estimate(combined_weighted_limb, combined_weight)
	return {"by_instrument": estimates, "combined": combined}


static func _estimate(weighted_limb: float, weight: float) -> Dictionary:
	return {
		"limb_arcsec": weighted_limb / weight,
		"probable_error_arcsec": GAUSSIAN_PROBABLE_ERROR_FACTOR / sqrt(weight),
	}
