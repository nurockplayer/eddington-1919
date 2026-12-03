extends SceneTree
## From the repository root after import:
## godot --headless --path . --script res://slice3d/tools/generate_plates.gd

const EclipseSim := preload("res://scripts/eclipse_sim.gd")
const PlateRender := preload("res://scripts/plate_render.gd")
const OUTPUT := "res://slice3d/assets/plates/"
const SEED := 1919_0529
const SIZE := 4096
const SCALE := float(SIZE) / PlateRender.SIZE
const CENTRE := Vector2.ONE * (PlateRender.SIZE * 0.5)
const FIELD := 213
const DISC := 229
const STAR_A_REGISTRATION_STEPS := 15


func _initialize() -> void:
	var offsets := EclipseSim.new(SEED).star_offsets
	var reference: Array[Vector2] = []
	var eclipse: Array[Vector2] = []
	for offset in offsets:
		var centroid := CENTRE + offset * PlateRender.SUN_PX
		reference.append(centroid)
		eclipse.append(centroid + offset.normalized() * (
			PlateRender.EXAGGERATION * EclipseSim.EINSTEIN / offset.length()))

	var fixture := {
		"seed": SEED,
		"limb_shift_arcsec": EclipseSim.EINSTEIN,
		"texture_size_px": SIZE,
		"reference_centroids_px": reference.map(xy),
		"eclipse_centroids_px": eclipse.map(xy),
		"star_a": {
			"index": 0,
			"distance_solar_radii": offsets[0].length(),
			"radial_axis_xy": xy(offsets[0].normalized()),
		},
		"calibration": {
			"pixel_axes": "upper-left origin, +x right, +y down",
			"plate_span_px": PlateRender.SIZE,
			"plate_width_m": 0.160,
			"solar_center_px": xy(CENTRE),
			"solar_radius_px": PlateRender.SUN_PX,
			"px_per_local_arcsec": PlateRender.EXAGGERATION,
			# Set the radial pitch from the demonstration registration, in whole drum divisions.
			"graduation_px": (EclipseSim.EINSTEIN * PlateRender.EXAGGERATION
				/ (STAR_A_REGISTRATION_STEPS * offsets[0].length())),
		},
	}
	var output := FileAccess.open(OUTPUT + "principe_oxford.json", FileAccess.WRITE)
	if output == null:
		printerr("Cannot write plate fixture: ", error_string(FileAccess.get_open_error()))
		quit(1)
		return
	output.store_string(JSON.stringify(fixture, "\t", true, true) + "\n")
	output.close()
	var oxford_error := draw_plate(reference, false).save_png(OUTPUT + "oxford.png")
	var principe_error := draw_plate(eclipse, true).save_png(OUTPUT + "principe.png")
	if oxford_error != OK or principe_error != OK:
		printerr("Cannot write plate PNGs: Oxford ", error_string(oxford_error),
			", Príncipe ", error_string(principe_error))
		quit(1)
		return
	print("Generated Príncipe–Oxford registration and two %d px negatives." % SIZE)
	quit()


func xy(point: Vector2) -> Array[float]:
	return [point.x, point.y]


func draw_plate(centroids: Array[Vector2], eclipsed: bool) -> Image:
	var pixels := PackedByteArray()
	pixels.resize(SIZE * SIZE)
	pixels.fill(FIELD)
	if eclipsed:
		draw_corona(pixels)
	for index in centroids.size():
		var centre := centroids[index] * SCALE
		var sigma := (0.74 - 0.028 * index) * SCALE
		var radius := ceili(sigma * 4.0)
		for y in range(int(centre.y) - radius, int(centre.y) + radius + 1):
			for x in range(int(centre.x) - radius, int(centre.x) + radius + 1):
				var squared := Vector2(x + 0.5, y + 0.5).distance_squared_to(centre)
				var darkness := (161.0 - 5.0 * index) * exp(-0.5 * squared / (sigma * sigma))
				var pixel := y * SIZE + x
				pixels[pixel] = maxi(0, pixels[pixel] - roundi(darkness))
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, pixels)


func draw_corona(pixels: PackedByteArray) -> void:
	var centre := CENTRE * SCALE
	var radius := PlateRender.SUN_PX * SCALE
	var extent := ceili(radius * 2.5)
	for y in range(int(centre.y) - extent, int(centre.y) + extent):
		for x in range(int(centre.x) - extent, int(centre.x) + extent):
			var offset := Vector2(x + 0.5, y + 0.5) - centre
			var r := offset.length() / radius
			if r >= 2.5:
				continue
			if r <= 0.994:
				pixels[y * SIZE + x] = DISC
				continue
			var a := offset.angle()
			var streamer := 0.55 * cos(2.0 * a + 0.55) + 0.25 * cos(5.0 * a - 0.9) + 0.20 * cos(11.0 * a)
			var falloff := 1.95 - 1.35 * streamer
			var taper := 1.0 - smoothstep(1.65 + 0.28 * streamer, 2.45 + 0.05 * streamer, r)
			var corona := FIELD - (60.0 + 24.0 * streamer) * exp(-maxf(r - 1.0, 0.0) * falloff) * taper
			pixels[y * SIZE + x] = roundi(lerpf(DISC, corona, smoothstep(0.994, 1.11, r)))
