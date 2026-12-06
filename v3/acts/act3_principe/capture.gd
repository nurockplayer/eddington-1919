extends SceneTree

const Act := preload("res://v3/acts/act3_principe/act3.tscn")
const SIZE := Vector2i(1920, 1080)
const RAY_SECTORS := 72
const MIN_RAY_CONTRAST := 1.0

var output := OS.get_environment("EDD_CAPTURE_DIR")
var viewport: SubViewport
var act: Node3D
var receipt := PackedStringArray()
var settings := ConfigFile.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("CAPTURE staging")
	if settings.load(OS.get_environment("EDD_SETTINGS_PATH")) != OK:
		printerr("Could not read isolated Act 3 capture settings")
		quit(1)
		return
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var display := SubViewportContainer.new()
	root.add_child(display)
	display.add_child(viewport)
	act = Act.instantiate()
	act.playing = false
	viewport.add_child(act)
	var clouds = act.cloud_deck.effect
	if not act.cloud_deck.effect.enabled:
		await act.cloud_deck.textures_ready
	# The first callback initializes the pipelines. The next one allocates and draws the cloud buffers.
	await RenderingServer.frame_post_draw
	var storm := await _picture(-150.0)
	var cloud_size: Vector2i = clouds.last_size / (1 << clouds.resolution_scale)
	if cloud_size != SIZE / 4 or storm.get_size() != SIZE:
		printerr("Expected %s quarter-resolution play cloud pixels, got %s" % [SIZE / 4, cloud_size])
		quit(1)
		return

	receipt.append("# Príncipe sky gates")
	receipt.append("")
	receipt.append("Launcher: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.append("")
	receipt.append("Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	receipt.append("")
	receipt.append("Play cloud raymarch: %s. Stills: %s." % [cloud_size, SIZE])
	receipt.append("")
	receipt.append("| Still | State | Locale | Text scale | Reduced motion | Size | Time |")
	receipt.append("| --- | --- | --- | --- | --- | --- | --- |")

	print("CAPTURE draw expected")
	var mid: float = act.c3 * 0.5
	var wide: Camera3D = act.get_node("Stage/Wide")
	var glance: Camera3D = act.get_node("Stage/Contact")
	var totality_wide := await _still("totality-wide", "Mid-totality, thin", mid)
	print("CAPTURE first frame saved")
	var sea: Camera3D = act.get_node("Stage/SeaGlance")
	if OS.get_cmdline_user_args().has("v36"):
		sea.make_current()
		var outlook := await _still("totality-sea", "Mid-totality, sea outlook at 30°", mid)
		var band_pass := _check_horizon_pixels(wide, totality_wide, sea, outlook)
		if not band_pass:
			printerr("Rendered horizon pixels did not meet the v36 band checks")
		var shape_checks := _check_band_shape(sea, outlook)
		_finish(0 if band_pass and not shape_checks.has(false) else 1)
		return
	glance.make_current()
	await _still("totality-glance", "Mid-totality, thin", mid)
	var late: float = act.c3 * 0.91
	if OS.get_cmdline_user_args().has("v34"):
		wide.make_current()
		await _still("totality-late-wide", "Last third of totality, thinning cloud", late)
		sea.make_current()
		await _still("totality-sea", "Mid-totality, sea outlook at 30°", mid)
		_finish()
		return
	# Twenty one-second samples across the half-open 20-second interval.
	var previous := Image.new()
	var last_luma := INF
	var luma_trace := PackedStringArray()
	for second in range(-10, 10):
		var name := "c2-%s-%02d" % ["minus" if second < 0 else "plus", absi(second)]
		var picture := await _still(name, "C2 %+d s, thin" % second, float(second))
		var luma := _frame_luma(picture)
		luma_trace.append("%d: %.3f" % [second, luma * 255.0])
		if (second <= 0 and luma >= last_luma) or (second > 0 and luma <= last_luma) \
				or picture.get_data() == previous.get_data():
			printerr("Rendered C2 exposure did not progress at %+d s: %s" % [second, ", ".join(luma_trace)])
			quit(1)
			return
		previous = picture
		last_luma = luma
	receipt.append("")
	receipt.append("C2 glance mean rendered luma (8-bit scale): " + ", ".join(luma_trace))
	var cloud_crops: Array[Image] = []
	var glance_ends: Array[Image] = []
	var aureoles: Array[Vector2] = []
	var ray_contrast := PackedFloat32Array()
	for view in ["wide", "glance"]:
		(wide if view == "wide" else glance).make_current()
		for cloud in range(3):
			var label: String = ["thinnest", "thin", "thick"][cloud]
			act.cloud_state = cloud
			var picture := await _still("cloud-%s-%s" % [view, label], "Mid-totality, %s, %s" % [view, label], mid)
			if view == "wide":
				cloud_crops.append(_sun_crop(picture))
			else:
				ray_contrast.append(_corona_ray_contrast(glance, picture))
				if cloud != 0:
					aureoles.append(_aureole(glance, picture))
				if cloud != 1:
					glance_ends.append(picture)
	wide.make_current()
	act.cloud_state = 1
	var repeat := _sun_crop(await _picture(mid))
	if not _check_cloud_seek("Mid-totality", cloud_crops, repeat) or not _check_rays(ray_contrast):
		quit(1)
		return

	_save_still(storm, "storm-daylight-wide", "Storm daylight wide, C2 −150 s")
	await _still("totality-late-wide", "Last third of totality, thinning cloud", late)
	var ninth_wide := await _picture(9.0)

	var difference := _variant_difference(glance_ends[0], glance_ends[1])
	var sky_mask := wide.cull_mask
	wide.cull_mask = 0
	var ninth_sky := await _draw_picture()
	var sky_only := await _picture(mid)
	clouds.enabled = false
	var cloudless := await _draw_picture()
	var ninth_clear := await _picture(9.0)
	clouds.enabled = true
	wide.cull_mask = sky_mask
	act.seek(mid)
	var metrics := _wide_metrics(wide, totality_wide, sky_only, cloudless)
	var summary := ("Glance thick vs thinnest: %.2f%% differ by ≥ 12 RGB levels. "
		+ "Wide sky cloud cover: %.2f%%. Band: %d/255 maximum channel, %.2f° maximum height.") % [
		100.0 * difference, 100.0 * metrics.x, int(metrics.y), metrics.z]
	print("CAPTURE ", summary)
	if difference <= 0.10 or metrics.x < 0.50 or metrics.y >= 255 or metrics.z <= 0.0 or metrics.z > 3.0:
		printerr("Totality pixels did not meet the cloud or band thresholds")
		quit(1)
		return
	receipt.append("")
	receipt.append(summary)
	var mid_luma := _cloud_luma(wide, totality_wide, sky_only, cloudless)
	var ninth_luma := _cloud_luma(wide, ninth_wide, ninth_sky, ninth_clear)
	sea.make_current()
	var outlook := await _picture(mid)
	if not _check_totality_pixels(mid_luma, ninth_luma, aureoles) \
			or not _check_horizon_pixels(wide, totality_wide, sea, outlook):
		quit(1)
		return

	glance.make_current()
	for contact in [[-2.0, "C2 −2 s"], [-1.0, "C2 −1 s"], [act.c3, "C3"]]:
		var glint := await _contact_glint_delta(contact[0])
		var increase := glint.x
		if increase < 4.0 / 255.0:
			printerr("Contact bead is missing behind the cloud veil at %s (peak luma gain %.4f)" % [contact[1], increase])
			quit(1)
			return
		var result := "%s bead has a peak luma gain of %.4f through the veil." % [contact[1], increase]
		receipt.append("")
		receipt.append(result)
		print("CAPTURE ", result)
		if contact[0] == -1.0:
			var width := "C2 −1 s bead diameter at 20%% of peak: %.1f px." % glint.y
			print("CAPTURE ", width)
			if glint.y < 10.0 or glint.y > 20.0:
				printerr("C2 −1 s bead diameter must be 10–20 px")
				quit(1)
				return
			receipt.append(width)

	wide.make_current()
	cloud_crops.clear()
	for cloud in range(3):
		act.cloud_state = cloud
		cloud_crops.append(_sun_crop(await _picture(late)))
	await _picture(mid)
	act.cloud_state = 1
	repeat = _sun_crop(await _picture(late))
	if not _check_cloud_seek("Late totality", cloud_crops, repeat):
		quit(1)
		return
	_finish()


func _finish(exit_code: int = 0) -> void:
	var index: String = OS.get_cmdline_user_args()[0]
	var status := DirAccess.make_dir_recursive_absolute(index.get_base_dir())
	if status == OK:
		status = _write_receipt(index)
	if status == OK:
		status = _write_receipt(output.path_join("index.md"))
	if status != OK:
		printerr("Could not write Act 3 capture receipt: %s" % error_string(status))
		quit(1)
		return
	print("CAPTURE done")
	quit(exit_code)


func _picture(seconds: float) -> Image:
	act.seek(seconds)
	return await _draw_picture()


func _draw_picture() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _contact_glint_delta(seconds: float) -> Vector2:
	var contact := _sun_crop(await _picture(seconds))
	# Leave the clock, cloud veil and direct scene lighting at the same state.
	act.sky_material.set_shader_parameter("diamond", 0.0)
	RenderingServer.call_on_render_thread(func() -> void: act.cloud_deck.effect.contact_bead = Vector4.ZERO)
	var muted := _sun_crop(await _draw_picture())
	var peak := 0.0
	var gains := PackedFloat32Array()
	for y in range(contact.get_height()):
		for x in range(contact.get_width()):
			var increase := contact.get_pixel(x, y).get_luminance() - muted.get_pixel(x, y).get_luminance()
			gains.append(increase)
			peak = maxf(peak, increase)
	var area := 0
	for gain in gains:
		if gain > 0.20 * peak:
			area += 1
	return Vector2(peak, 2.0 * sqrt(area / PI))


func _variant_difference(first: Image, second: Image) -> float:
	first.convert(Image.FORMAT_RGB8)
	second.convert(Image.FORMAT_RGB8)
	var a := first.get_data()
	var b := second.get_data()
	var changed := 0
	for i in range(0, a.size(), 3):
		if absi(a[i] - b[i]) >= 12 or absi(a[i + 1] - b[i + 1]) >= 12 or absi(a[i + 2] - b[i + 2]) >= 12:
			changed += 1
	return float(changed) / (SIZE.x * SIZE.y)


func _wide_metrics(camera: Camera3D, frame: Image, sky: Image, clear: Image) -> Vector3:
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	var sky_pixels := 0
	var cloud_pixels := 0
	var band_peak := 0.0
	var band_height := 0.0
	for x in range(0, SIZE.x, 4):
		var base := INF
		var top := -INF
		for y in range(0, SIZE.y, 2):
			var ray := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5))
			var altitude := rad_to_deg(asin(ray.y))
			var pixel := frame.get_pixel(x, y)
			if altitude > 2.0 and ray.dot(sun) < cos(deg_to_rad(5.0)) and pixel.is_equal_approx(sky.get_pixel(x, y)):
				sky_pixels += 1
				if clear.get_pixel(x, y).get_luminance() - pixel.get_luminance() >= 6.0 / 255.0:
					cloud_pixels += 1
			if altitude > -4.0 and altitude < 12.0 and pixel.r > 0.38 and pixel.r - pixel.b > 0.14:
				base = minf(base, altitude)
				top = maxf(top, altitude)
				band_peak = maxf(band_peak, maxf(pixel.r, maxf(pixel.g, pixel.b)))
		band_height = maxf(band_height, top - base)
	return Vector3(float(cloud_pixels) / sky_pixels, roundf(band_peak * 255.0), band_height)


func _check_horizon_pixels(wide: Camera3D, frame: Image, sea: Camera3D, outlook: Image) -> bool:
	# Rectify by ray elevation so perspective curvature does not count as cloud structure.
	var profiles := PackedVector3Array()
	var peak := 0
	var peak_ceiling := sin(deg_to_rad(3.0))
	for x in range(0, SIZE.x, 4):
		var chroma := 0.0
		var luma := 0.0
		var samples := PackedVector2Array()
		for y in range(0, SIZE.y, 2):
			var altitude := wide.project_ray_normal(Vector2(x + 0.5, y + 0.5)).y
			if altitude < -0.025 or altitude > peak_ceiling:
				continue
			var pixel := frame.get_pixel(x, y)
			var amber := (pixel.r - pixel.b) * 255.0
			if amber >= 15.0:
				peak = maxi(peak, pixel.r8)
			# The narrower profile measures the opening below the cloud tint.
			if altitude < -0.010 or altitude > 0.040:
				continue
			chroma = maxf(chroma, amber)
			luma = maxf(luma, pixel.get_luminance())
			samples.append(Vector2(altitude, amber))
		var top := 0.0
		for i in range(1, samples.size()):
			if samples[i].y >= 0.5 * chroma and samples[i - 1].y < 0.5 * chroma:
				top = lerpf(samples[i - 1].x, samples[i].x,
					inverse_lerp(samples[i - 1].y, samples[i].y, 0.5 * chroma))
				break
		profiles.append(Vector3(chroma, luma, top))

	var runs: Array[Vector2i] = []
	var longest := Vector2i.ZERO
	var lit := 0
	var start := 0
	for column in range(profiles.size() + 1):
		if column < profiles.size() and profiles[column].x >= 31.0:
			continue
		var length := column - start
		if length >= 3:
			var run := Vector2i(start, column)
			runs.append(run)
			lit += length
			if length > longest.y - longest.x:
				longest = run
		start = column + 1
	var width := float(lit) / profiles.size()
	var fade := 1.0
	var short_lengths := PackedInt32Array()
	for run in runs:
		if run != longest:
			short_lengths.append(run.y - run.x)
		var inset := (run.y - run.x) / 4
		fade = minf(fade, _horizon_fade(profiles, run.x + inset, -1))
		fade = minf(fade, _horizon_fade(profiles, run.y - 1 - inset, 1))
	var dark := INF
	var bright := 0.0
	var edge := PackedFloat32Array()
	var trim := (longest.y - longest.x) / 8
	for column in range(longest.x + trim, longest.y - trim):
		dark = minf(dark, profiles[column].y)
		bright = maxf(bright, profiles[column].y)
		edge.append(profiles[column].z)
	var contrast := bright / dark
	var periodicity := _edge_periodicity(edge)
	var weather := _horizon_weather(sea, outlook, _overhead_column_means(wide, frame))
	var summary := ("Horizon lit %.1f%% in %d openings, peak %d/255, shortest end fade %.1f%%. "
		+ "Longest opening luma ratio %.2f, strongest edge harmonic %.2f. "
		+ "Bank / overhead column variance %.2f / %.2f. Near glint fragments %d; distant excess %.1f/255.") % [
			width * 100.0, runs.size(), peak, fade * 100.0, contrast, periodicity,
			weather.x, weather.y, int(weather.z), weather.w]
	print("CAPTURE ", summary)
	receipt.append("")
	receipt.append(summary)
	var spacing_ok := runs.size() == 2 or (runs.size() == 3 \
		and absi((runs[1].x - runs[0].y) - (runs[2].x - runs[1].y)) >= 8)
	var size_ok := true
	for length in short_lengths:
		size_ok = size_ok and length <= 0.60 * (longest.y - longest.x)
	return (width >= 0.35 and width <= 0.50 and runs.size() in [2, 3] and peak <= 235
		and spacing_ok and size_ok and fade >= 0.03 and contrast >= 1.4 and periodicity <= 0.40
		and weather.x <= weather.y and weather.z >= 3 and weather.w < 4.0)


func _check_band_shape(camera: Camera3D, frame: Image) -> Array[bool]:
	# Sample the sea view on a common elevation grid. The sea closes the gap
	# at -0.008, and the intended cloud base is about 0.011 above level.
	const SEA_LINE := 8
	const BASE := 46
	const STEP := 0.0005
	var columns: Array[PackedColorArray] = []
	var peaks := PackedFloat32Array()
	var forward := -camera.global_basis.z
	forward.y = 0.0
	var horizon_y := camera.unproject_position(camera.global_position + 100.0 * forward).y
	for x in range(4, SIZE.x - 4, 4):
		var heading := camera.project_ray_normal(Vector2(x, horizon_y))
		heading.y = 0.0
		heading = heading.normalized()
		var column := PackedColorArray()
		var peak := 0.0
		for row in range(71):
			var altitude := (row - 24) * STEP
			var ray := heading * sqrt(1.0 - altitude * altitude) + Vector3.UP * altitude
			var p := Vector2i(camera.unproject_position(camera.global_position + 100.0 * ray))
			var pixel := frame.get_pixelv(p)
			column.append(pixel)
			if row >= SEA_LINE and row <= BASE:
				peak = maxf(peak, pixel.get_luminance())
		columns.append(column)
		peaks.append(peak)

	# A dark tatter reaching the sea should not split the weather opening.
	# Measure the broad opening from the average peak over a 68 px window.
	var longest := Vector2i.ZERO
	var start := 8
	for x in range(8, columns.size() - 7):
		var peak := 0.0
		if x < columns.size() - 8:
			for i in range(x - 8, x + 9):
				peak += peaks[i] / 17.0
		if peak > 0.36:
			continue
		if x - start > longest.y - longest.x:
			longest = Vector2i(start, x)
		start = x + 1
	var length := longest.y - longest.x
	if length < 32:
		printerr("Row B has no measurable sea opening")
		return [false, false, false]

	# Use the upper envelope in short blocks so descending tatters don't
	# count as a change in the height of the bank itself.
	var edges := PackedInt32Array()
	var inset := length / 8
	var luma := PackedFloat32Array()
	var red_green := PackedVector2Array()
	luma.resize(BASE + 1)
	red_green.resize(BASE + 1)
	for x in range(longest.x + inset, longest.y - inset):
		var edge := SEA_LINE
		for row in range(SEA_LINE, BASE + 1):
			var pixel := columns[x][row]
			luma[row] += pixel.get_luminance()
			red_green[row] += Vector2(pixel.r, pixel.g)
		for row in range(BASE + 18, SEA_LINE, -1):
			var pixel := columns[x][row]
			if pixel.get_luminance() >= 0.65 * peaks[x] and pixel.r8 - pixel.b8 >= 25:
				edge = row
				break
		edges.append(edge)
	var block_edges := PackedInt32Array()
	for x in range(0, edges.size() - 15, 16):
		var block := edges.slice(x, x + 16)
		block.sort()
		block_edges.append(block[13])
	block_edges.sort()
	var spread := block_edges[-1] - block_edges[0]
	var peak_row := SEA_LINE
	for row in range(SEA_LINE + 1, BASE + 1):
		if luma[row] > luma[peak_row]:
			peak_row = row
	var base_ratio := luma[BASE] / luma[peak_row]
	var base_red := red_green[BASE].x / red_green[BASE].y
	var peak_red := red_green[peak_row].x / red_green[peak_row].y
	var scraps := _enclosed_band_scraps(columns, peaks)
	var summary := ("Row B edge spread %.4f / %.4f gap, enclosed scraps %d. "
		+ "Luma peaks %.0f%% up the gap; base %.0f%% of peak, R/G %.2f vs %.2f.") % [
			spread * STEP, (BASE - SEA_LINE) * STEP, scraps,
			100.0 * (peak_row - SEA_LINE) / (BASE - SEA_LINE), 100.0 * base_ratio,
			base_red, peak_red]
	print("CAPTURE ", summary)
	receipt.append("")
	receipt.append(summary)
	return [3 * spread <= BASE - SEA_LINE, scraps <= 2,
		3 * (peak_row - SEA_LINE) <= BASE - SEA_LINE and base_ratio <= 0.60 and base_red > peak_red]


func _enclosed_band_scraps(columns: Array[PackedColorArray], peaks: PackedFloat32Array) -> int:
	var size := Vector2i(columns.size(), columns[0].size())
	var dark := PackedByteArray()
	dark.resize(size.x * size.y)
	for x in range(size.x):
		for y in range(size.y):
			var pixel := columns[x][y]
			dark[y * size.x + x] = int(pixel.r8 - pixel.b8 < 25 or pixel.get_luminance() < 0.55 * peaks[x])
	var count := 0
	for i in range(dark.size()):
		if dark[i] == 0:
			continue
		var pending := PackedInt32Array([i])
		dark[i] = 0
		var touches_edge := false
		var area := 0
		while not pending.is_empty():
			var cell := pending[-1]
			pending.resize(pending.size() - 1)
			var p := Vector2i(cell % size.x, cell / size.x)
			area += 1
			for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var neighbour: Vector2i = p + step
				if neighbour.x < 0 or neighbour.x >= size.x or neighbour.y < 0 or neighbour.y >= size.y:
					touches_edge = true
					continue
				var j := neighbour.y * size.x + neighbour.x
				if dark[j] != 0:
					dark[j] = 0
					pending.append(j)
		if not touches_edge and area >= 3:
			count += 1
	return count


func _horizon_fade(profiles: PackedVector3Array, column: int, step: int) -> float:
	var shoulder := profiles[column].x
	var inside := column
	while column >= 0 and column < profiles.size():
		var chroma := profiles[column].x
		if chroma >= 0.75 * shoulder:
			inside = column
		if chroma <= maxf(6.0, 0.10 * shoulder):
			return float(absi(column - inside)) / profiles.size()
		column += step
	return 0.0


func _edge_periodicity(edge: PackedFloat32Array) -> float:
	if edge.size() < 4:
		return 1.0
	# Remove the broad slope and look between the integer frequency bins as well.
	var detail := PackedFloat32Array()
	var mean := 0.0
	for i in range(edge.size()):
		var start := maxi(0, i - 10)
		var end := mini(edge.size(), i + 11)
		var local := 0.0
		for j in range(start, end):
			local += edge[j]
		var residual := edge[i] - local / (end - start)
		detail.append(residual)
		mean += residual / edge.size()
	var energy := 0.0
	for value in detail:
		energy += (value - mean) ** 2
	if energy / edge.size() < 0.00000025:
		return 1.0
	var strongest := 0.0
	for quarter in range(8, 2 * edge.size()):
		var amplitude := Vector2.ZERO
		for i in range(edge.size()):
			amplitude += (detail[i] - mean) * Vector2.from_angle(TAU * 0.25 * quarter * i / edge.size())
		strongest = maxf(strongest, 2.0 * amplitude.length_squared() / (energy * edge.size()))
	return strongest


func _overhead_column_means(camera: Camera3D, frame: Image) -> PackedFloat32Array:
	# The sea camera ends at 11° elevation. Sample the deck in the wide camera
	# on the open left side, above the horizon bank and below the solar aureole.
	var means := PackedFloat32Array()
	var bottom := sin(deg_to_rad(21.0))
	var top := sin(deg_to_rad(33.0))
	for x in range(0, int(SIZE.x * 0.40), 4):
		var column := Vector2.ZERO
		for y in range(0, SIZE.y, 2):
			var altitude := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5)).y
			if altitude > bottom and altitude < top:
				column += Vector2(frame.get_pixel(x, y).get_luminance() * 255.0, 1.0)
		means.append(column.x / column.y)
	return means


func _horizon_weather(camera: Camera3D, frame: Image, overhead: PackedFloat32Array) -> Vector4:
	var columns: Array[PackedFloat32Array] = [PackedFloat32Array(), overhead]
	var glints := PackedVector4Array()
	var brightest := 0
	var distant := 0.0
	for x in range(0, SIZE.x, 4):
		var bank := Vector2.ZERO
		var red := Vector3.ZERO
		var far_red := 0.0
		var base_red := 0.0
		var slit := 0
		for y in range(0, SIZE.y, 2):
			var altitude := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5)).y
			var pixel := frame.get_pixel(x, y)
			if altitude > 0.022 and altitude < 0.056:
				bank += Vector2(pixel.get_luminance() * 255.0, 1.0)
			elif altitude < -0.013 and altitude >= -0.034:
				var band := clampi(int((-altitude - 0.013) / 0.007), 0, 2)
				red[band] = maxf(red[band], pixel.r8)
			elif altitude < -0.046 and altitude > -0.085:
				far_red = maxf(far_red, pixel.r8)
			elif altitude < -0.085 and altitude > -0.104:
				base_red = maxf(base_red, pixel.r8)
			elif altitude >= -0.010 and altitude < 0.018:
				slit = maxi(slit, pixel.r8 - pixel.b8)
		columns[0].append(bank.x / bank.y)
		brightest = maxi(brightest, slit)
		glints.append(Vector4(red.x - base_red, red.y - base_red, red.z - base_red, slit))
		distant = maxf(distant, far_red - base_red)
	var fragments := 0
	for i in range(3):
		var length := 0
		var count := 0
		for sample in glints:
			if sample.w >= 0.48 * brightest and sample[i] >= 4.0:
				length += 1
			else:
				if length >= 2:
					count += 1
				length = 0
		fragments = maxi(fragments, count + int(length >= 2))
	var variance := Vector2.ZERO
	for i in range(columns.size()):
		var mean := 0.0
		for value in columns[i]:
			mean += value / columns[i].size()
		for value in columns[i]:
			variance[i] += (value - mean) ** 2 / columns[i].size()
	return Vector4(variance.x, variance.y, fragments, distant)


func _cloud_luma(camera: Camera3D, frame: Image, sky: Image, clear: Image) -> Vector2:
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	var samples := PackedFloat32Array()
	for y in range(0, SIZE.y, 4):
		for x in range(0, SIZE.x, 4):
			var ray := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5))
			if ray.y < 0.10 or ray.dot(sun) > cos(deg_to_rad(12.0)):
				continue
			var pixel := frame.get_pixel(x, y)
			var luma := pixel.get_luminance()
			if pixel.is_equal_approx(sky.get_pixel(x, y)) and clear.get_pixel(x, y).get_luminance() - luma >= 6.0 / 255.0:
				samples.append(luma * 255.0)
	if samples.is_empty():
		return Vector2.ZERO
	samples.sort()
	return Vector2(samples[0], samples[floori((samples.size() - 1) * 0.90)])


func _aureole(camera: Camera3D, frame: Image) -> Vector2:
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	var core := cos(deg_to_rad(1.5))
	var outer := cos(deg_to_rad(12.0))
	var background_edge := cos(deg_to_rad(14.0))
	var background := PackedFloat32Array()
	var glow := PackedFloat32Array()
	var peak := 0.0
	for y in range(0, SIZE.y, 4):
		for x in range(0, SIZE.x, 4):
			var angle := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5)).dot(sun)
			if angle >= core or angle < background_edge:
				continue
			var luma := frame.get_pixel(x, y).get_luminance() * 255.0
			if angle < outer:
				background.append(luma)
			else:
				glow.append(luma)
				peak = maxf(peak, luma)
	background.sort()
	var ambient := background[background.size() >> 1]
	var area := 0
	for luma in glow:
		if luma > lerpf(ambient, peak, 0.20):
			area += 16
	return Vector2(peak, sqrt(area / PI))


func _corona_ray_contrast(camera: Camera3D, frame: Image) -> float:
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	var east: Vector3 = act.sky_material.get_shader_parameter("celestial_east")
	var radius: float = act.sky_material.get_shader_parameter("sun_radius")
	var sun_point := camera.global_position + sun * 100.0
	var centre := camera.unproject_position(sun_point)
	var disc_radius := centre.distance_to(camera.unproject_position(sun_point + east * radius * 100.0))
	return _ray_contrast(frame, centre, disc_radius)


func _ray_contrast(frame: Image, centre: Vector2, disc_radius: float) -> float:
	# Average along each ray to score contrast that persists radially.
	var sectors := PackedFloat32Array()
	for angle in range(RAY_SECTORS):
		var direction := Vector2.from_angle(TAU * angle / RAY_SECTORS)
		var streak := 0.0
		for step in range(20):
			var radius := disc_radius * lerpf(1.8, 3.8, step / 19.0)
			var pixel := Vector2i(centre + direction * radius)
			streak += frame.get_pixelv(pixel).get_luminance()
		sectors.append(streak * 255.0 / 20.0)
	# Angular Fourier RMS below a 45° period. The excluded low modes contain
	# the broad lobes and cloud gradient. Omit the alternating-sample bin.
	var power := 0.0
	for harmonic in range(9, RAY_SECTORS / 2):
		var coefficient := Vector2.ZERO
		for angle in range(RAY_SECTORS):
			coefficient += Vector2.from_angle(TAU * harmonic * angle / RAY_SECTORS) * sectors[angle]
		power += coefficient.length_squared()
	return sqrt(2.0 * power) / RAY_SECTORS


func _check_rays(contrast: PackedFloat32Array) -> bool:
	var summary := "Glance ray contrast (8-bit luma RMS): thinnest %.3f, thin %.3f, thick %.3f." % [
		contrast[0], contrast[1], contrast[2]]
	print("CAPTURE ", summary)
	if contrast[0] <= contrast[1] or contrast[1] < MIN_RAY_CONTRAST or contrast[2] > 0.75:
		printerr("Expected increasingly readable rays from thick to thin to thinnest")
		return false
	receipt.append(summary)
	return true


func _check_cloud_seek(label: String, crops: Array[Image], repeat: Image) -> bool:
	var samples := [crops[0].get_data(), crops[1].get_data(), crops[2].get_data(), repeat.get_data()]
	var differences := PackedInt32Array()
	for pair in [[0, 1], [1, 2], [0, 2], [1, 3]]:
		var changed := 0
		for i in range(samples[0].size()):
			changed += int(samples[pair[0]][i] != samples[pair[1]][i])
		differences.append(changed)
	var summary := ("%s 96 × 96 px Sun crop differing bytes: thinnest/thin %d, thin/thick %d, "
		+ "thinnest/thick %d, thin/repeat %d.") % [label, differences[0], differences[1], differences[2], differences[3]]
	print("CAPTURE ", summary)
	if differences[0] == 0 or differences[1] == 0 or differences[2] == 0 or differences[3] != 0:
		printerr("Expected three distinct presets and a byte-identical thin repeat seek at %s" % label)
		return false
	receipt.append("")
	receipt.append(summary)
	return true


func _check_totality_pixels(mid: Vector2, ninth: Vector2, aureoles: Array[Vector2]) -> bool:
	var thin := aureoles[0]
	var thick := aureoles[1]
	var summary := ("Wide cloud luma minimum / 90th percentile: "
		+ "mid %.1f / %.1f, C2 +9 s %.1f / %.1f. Glance aureole peak luma / effective radius: "
		+ "thin %.1f / %.1f px, thick %.1f / %.1f px.") % [
			mid.x, mid.y, ninth.x, ninth.y, thin.x, thin.y, thick.x, thick.y]
	print("CAPTURE ", summary)
	for luma in [mid, ninth]:
		if luma.x < 12.0 or luma.y < 35.0 or luma.y > 50.0:
			printerr("Totality wide cloud luma is outside the twilight limits")
			return false
	if thin.y <= 0.0 or thick.y <= 0.0 or thick.x >= thin.x or thick.y < 2.0 * thin.y:
		printerr("Both aureoles must have positive radii, and thick must have a lower peak and at least twice the thin radius")
		return false
	receipt.append("")
	receipt.append(summary)
	return true


func _frame_luma(picture: Image) -> float:
	var sum := 0.0
	for y in range(0, SIZE.y, 8):
		for x in range(0, SIZE.x, 8):
			sum += picture.get_pixel(x, y).get_luminance()
	return sum / (SIZE.x * SIZE.y / 64.0)


func _sun_crop(picture: Image) -> Image:
	var camera := viewport.get_camera_3d()
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	var centre := Vector2i(camera.unproject_position(camera.global_position + sun * 100.0))
	return picture.get_region(Rect2i(centre - Vector2i(48, 48), Vector2i(96, 96)))


func _still(name: String, state: String, seconds: float) -> Image:
	var picture := await _picture(seconds)
	_save_still(picture, name, state)
	return picture


func _save_still(picture: Image, name: String, state: String) -> void:
	var path := output.path_join(name + ".png")
	var status := picture.save_png(path)
	if status != OK:
		printerr("Could not save %s: %s" % [path, error_string(status)])
		quit(1)
		return
	receipt.append("| [%s.png](<%s>) | %s | %s | %s | %s | %s | %s JST |" % [
		name, path, state, settings.get_value("ui", "language"),
		settings.get_value("ui", "text_scale"), settings.get_value("ui", "reduced_motion"),
		picture.get_size(), Time.get_datetime_string_from_system(false, true),
	])


func _write_receipt(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string("\n".join(receipt) + "\n")
	return file.get_error()
