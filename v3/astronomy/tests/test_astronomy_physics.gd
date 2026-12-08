extends SceneTree

const CATALOGUE_PATH := "res://v3/astronomy/star_catalogue.gd"
const PHYSICS_PATH := "res://v3/astronomy/scripts/relativity_physics.gd"
const READINGS_PATH := "res://v3/astronomy/data/eclipse_plate_readings.json"
const INSTRUMENTS := ["principe", "sobral_4_inch", "sobral_13_inch"]
const TRIALS := 64


class ScriptErrorLogger extends Logger:
	var saw_script_error := false

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			saw_script_error = true


var _checks := 0
var _failures := 0


func _initialize() -> void:
	var logger := ScriptErrorLogger.new()
	OS.add_logger(logger)
	if not ResourceLoader.exists(CATALOGUE_PATH) or not ResourceLoader.exists(PHYSICS_PATH):
		printerr("FAIL: expected astronomy catalogue and physics scripts")
		quit(1)
		return
	var catalogue: GDScript = load(CATALOGUE_PATH)
	var physics: GDScript = load(PHYSICS_PATH)
	_test_catalogue(catalogue, physics)
	_test_mercury(physics)
	_test_reduction(physics)
	if logger.saw_script_error:
		printerr("FAIL: GDScript runtime error during astronomy physics checks")
		quit(1)
		return
	print("Astronomy physics: %d/%d checks passed (%d Monte Carlo trials)" % [
		_checks - _failures, _checks, TRIALS])
	quit(0 if _failures == 0 else 1)


func _test_catalogue(catalogue: GDScript, physics: GDScript) -> void:
	var data: Dictionary = catalogue.load_catalogue()
	var sun: Dictionary = data.sun
	_check(data.coordinate_frame == "CI-NEGATIVE-CONTROL" and data.position_epoch_utc == "1919-05-29T14:15:00Z",
		"catalogue and projection epoch/frame")
	_near(sun.apparent_ra_deg, 65.327232871, 1e-8, "Horizons apparent solar RA")
	_near(sun.apparent_dec_deg, 21.511766932, 1e-8, "Horizons apparent solar declination")
	_near(sun.angular_radius_arcsec, 946.242, 1e-5, "Horizons angular solar radius")

	var names := {}
	var identifiers := {}
	for star: Dictionary in data.stars:
		_check(not identifiers.has(star.catalog_id), "unique star " + star.catalog_id)
		identifiers[star.catalog_id] = true
		names[star.name] = star
		_check(star.ra_deg >= 0.0 and star.ra_deg < 360.0 and absf(star.dec_deg) <= 90.0
			and absf(star.v_mag) < 10.0 and absf(star.b_v) < 2.0
			and not star.spectral_type.is_empty() and star.color_temperature_k > 0.0,
			"catalogue fields for " + star.name)
	for name: String in ["BD +21° 641", "BD +20° 741", "BD +22° 688", "κ² Tauri",
			"υ Tauri", "Aldebaran", "ε Tauri", "θ² Tauri", "Alcyone", "Betelgeuse",
			"Rigel", "Bellatrix", "Saiph", "Alnitak", "Alnilam", "Mintaka"]:
		_check(names.has(name), name + " is catalogued")
	_check(names["κ¹ Tauri"].aliases == ["65 Tauri"], "κ¹ Tauri and 65 Tauri share one entry")
	_check(names.Betelgeuse.color_temperature_k < names.Rigel.color_temperature_k,
		"Johnson B−V distinguishes warm and blue stars")

	var plate_numbers: Array[int] = []
	for star: Dictionary in catalogue.eclipse_stars_by_proximity(data):
		plate_numbers.append(int(star.plate_number))
	_check(plate_numbers == [1, 2, 3, 4, 5, 13, 6, 7, 9, 8, 10, 11, 12],
		"eclipse stars ordered by angular distance to the 1919 Sun")
	_near(catalogue.solar_distance_radii(names["BD +21° 641"], sun), 1.652437, 1e-6,
		"nearest eclipse star's angular distance in solar radii")

	for star: Dictionary in data.stars:
		var radius: float = catalogue.solar_distance_radii(star, sun)
		var flat: Dictionary = physics.deflection(0, radius, 0.0625)
		var newton: Dictionary = physics.deflection(1, radius, 0.0625)
		var einstein: Dictionary = physics.deflection(2, radius, 0.0625)
		var name: String = star.name
		_check(flat.arcsec == 0.0 and flat.drum_divisions == 0.0, "flat model for " + name)
		_near(newton.arcsec * radius, 0.875, 1e-10, "Newton limb constant for " + name)
		_near(einstein.arcsec * radius, 1.751, 1e-10, "Einstein limb constant for " + name)
		_near(snappedf(einstein.arcsec / newton.arcsec, 0.1), 2.0, 1e-10,
			"Einstein/Newton ratio for " + name)
		_near(einstein.drum_divisions * 0.0625, einstein.arcsec, 1e-10,
			"angular calibration for " + name)

	var kappa: Dictionary = names["κ² Tauri"]
	var oxford: Vector2 = catalogue.project_to_plate_mm(kappa.ra_deg, kappa.dec_deg,
		sun.ra_deg, sun.dec_deg, catalogue.OXFORD_FOCAL_LENGTH_MM)
	var cortie: Vector2 = catalogue.project_to_plate_mm(kappa.ra_deg, kappa.dec_deg,
		sun.ra_deg, sun.dec_deg, catalogue.CORTIE_FOCAL_LENGTH_MM)
	_check(oxford.distance_to(Vector2(-9.306665, 29.547549)) < 0.0001,
		"κ² Tauri gnomonic position on the nominal Oxford plate")
	_check(cortie.distance_to(Vector2(-16.075149, 51.036676)) < 0.0001,
		"κ² Tauri gnomonic position on the Cortie plate")


func _test_mercury(physics: GDScript) -> void:
	const A := 0.387098
	const E := 0.2056
	for years: float in [0.0, 100.0, 500000.0]:
		var angle := deg_to_rad(42.98 * years / 360000.0)
		var orbit: PackedVector2Array = physics.mercury_orbit_points(years, 64)
		var axis := Vector2.from_angle(angle)
		var other_focus := -2.0 * A * E * axis
		_check(orbit.size() == 65 and orbit[0].distance_to(orbit[-1]) < 1e-7, "closed ellipse")
		_check(orbit[0].distance_to(A * (1 - E) * axis) < 1e-7, "precessed perihelion")
		_check(orbit[32].distance_to(-A * (1 + E) * axis) < 1e-7, "opposite aphelion")
		for point: Vector2 in orbit:
			_near(point.length() + point.distance_to(other_focus), 2.0 * A, 1e-7,
				"Mercury ellipse has the Sun at the origin focus")


func _test_reduction(physics: GDScript) -> void:
	var readings: Array = JSON.parse_string(FileAccess.get_file_as_string(READINGS_PATH))
	var nominal: Dictionary = physics.reduce_plates(readings, 1.0)
	var empty: Dictionary = physics.reduce_plates([], 0.0)
	_check(empty.by_instrument.is_empty() and empty.combined == null, "no usable plates")
	var no_astro: Dictionary = physics.reduce_plates(readings, 0.0)
	var half_astro: Dictionary = physics.reduce_plates(readings, 0.5)
	_check(no_astro.combined.limb_arcsec > half_astro.combined.limb_arcsec
		and half_astro.combined.limb_arcsec > nominal.combined.limb_arcsec,
		"published estimates move toward lower astrograph value as its weight rises")
	# Inverse-variance weights relative to Principe are 1, (0.30 / 0.12)^2 = 6.25,
	# and 0.5 * (0.30 / 0.30)^2 = 0.5 after downweighting the astrograph.
	# (1.61 + 6.25 * 1.98 + 0.5 * 0.93) / (1 + 6.25 + 0.5) = 14.45 / 7.75.
	_near(half_astro.combined.limb_arcsec, 14.45 / 7.75, 1e-10,
		"combined estimate at half astrograph weight")
	var expected := [Vector2(1.61, 0.30), Vector2(1.98, 0.12), Vector2(0.93, 0.30)]
	var sums := [0.0, 0.0, 0.0]
	var squared_errors := [0.0, 0.0, 0.0]
	for i in INSTRUMENTS.size():
		var estimate: Dictionary = nominal.by_instrument[INSTRUMENTS[i]]
		_near(estimate.limb_arcsec, expected[i].x, 1e-7, "historical " + INSTRUMENTS[i])
		_near(estimate.probable_error_arcsec, expected[i].y, 1e-7,
			"historical probable error " + INSTRUMENTS[i])
	for trial in TRIALS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1919 + trial
		var noisy := readings.duplicate(true)
		for row: Dictionary in noisy:
			row.limb_arcsec = rng.randfn(row.limb_arcsec, row.sigma_arcsec)
		var off: Dictionary = physics.reduce_plates(noisy, 0.0)
		var half: Dictionary = physics.reduce_plates(noisy, 0.5)
		var full: Dictionary = physics.reduce_plates(noisy, 1.0)
		var astro_value: float = full.by_instrument.sobral_13_inch.limb_arcsec
		_check(absf(astro_value - full.combined.limb_arcsec) < absf(astro_value - half.combined.limb_arcsec)
			and absf(astro_value - half.combined.limb_arcsec) < absf(astro_value - off.combined.limb_arcsec),
			"increasing astro weight moves toward its estimate in trial %d" % trial)
		_check(full.combined.probable_error_arcsec < half.combined.probable_error_arcsec
			and half.combined.probable_error_arcsec < off.combined.probable_error_arcsec,
			"increasing astro weight reduces the nominal error in trial %d" % trial)
		for i in INSTRUMENTS.size():
			var error: float = full.by_instrument[INSTRUMENTS[i]].limb_arcsec - expected[i].x
			sums[i] += error
			squared_errors[i] += error * error
	for i in INSTRUMENTS.size():
		var expected_sigma: float = expected[i].y / 0.6744897501960817
		_near(sums[i] / TRIALS, 0.0, 0.35 * expected_sigma, "Monte Carlo mean " + INSTRUMENTS[i])
		_near(sqrt(squared_errors[i] / TRIALS), expected_sigma, 0.30 * expected_sigma,
			"Monte Carlo RMS " + INSTRUMENTS[i])


func _near(actual: float, expected: float, tolerance: float, label: String) -> void:
	_check(absf(actual - expected) <= tolerance, "%s (got %.10f, expected %.10f)" % [
		label, actual, expected])


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)
