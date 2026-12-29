extends SceneTree

const Act := preload("res://v3/acts/act3_principe/act3.tscn")
const SIZE := Vector2i(1920, 1080)
const RAY_SECTORS := 72
const MIN_RAY_CONTRAST := 1.0
const OPENING_CHROMA := 16
const STAND_INS := ["Tube", "Metronome", "CarrierStack"]
# Brass slide pull in the fixed 1920×1080 plate-changing pose used for #1132.
const BRASS_PULL := Rect2i(345, 560, 67, 25)

var output := OS.get_environment("EDD_CAPTURE_DIR")
var viewport: SubViewport
var act: Node3D:
	set(value):
		act = value
		act.shelter_reflection_update_requested.connect(func() -> void:
			# Allow two eight-frame captures if a previous phase is still being filtered.
			_reflection_ready_frame = Engine.get_frames_drawn() + 16)
var receipt := PackedStringArray()
var settings := ConfigFile.new()
var foreground_pass := false
var eclipse_centres := PackedStringArray()
var rig_wide_mirror_pixels := 0
var canvas_order_failed := false
var _reflection_ready_frame := 0
var _captions: CanvasLayer
var _caption_seconds: float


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
	var soundscape: V3Soundscape = act.get_node("Soundscape")
	_captions = soundscape.get_node("CinemaCaptions")
	_caption_seconds = soundscape._caption_hold.wait_time
	# Stills seek the eclipse clock, so the caption follows that clock too.
	soundscape._caption_hold.stop()
	var args := OS.get_cmdline_user_args()
	var set_light_mask := args.has("set-light-mask")
	foreground_pass = args.has("foreground-mask") or set_light_mask
	var stand_ins_hidden := args.has("stand-ins-hidden")
	if stand_ins_hidden:
		for part in STAND_INS:
			act.get_node("Stage/" + part).hide()
	var clouds = act.cloud_deck.effect
	if foreground_pass:
		_prepare_foreground_pass(set_light_mask)
	elif not clouds.enabled:
		await act.cloud_deck.textures_ready
	# The first callback initializes the pipelines. The next one allocates and draws the cloud buffers.
	await RenderingServer.frame_post_draw
	if args.has("ingress-bloom"):
		await _capture_ingress_bloom()
		return
	if args.has("c2-corona"):
		await _capture_c2_corona()
		return
	var storm := await _picture(-150.0)
	var cloud_size: Vector2i = clouds.last_size / (1 << clouds.resolution_scale)
	if (not foreground_pass and cloud_size != SIZE / 8) or storm.get_size() != SIZE:
		printerr("Expected render %s and cloud march %s, got %s and %s" % [SIZE, SIZE / 8, storm.get_size(), cloud_size])
		quit(1)
		return

	receipt.append("# Príncipe sky gates")
	receipt.append("")
	receipt.append("Launcher: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.append("")
	receipt.append("Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	receipt.append("")
	receipt.append("Play cloud raymarch: %s. Stills: %s." % [cloud_size, SIZE])
	if stand_ins_hidden:
		receipt.append("Full-color reveal reference with the tube, breech, metronome and carrier stand-ins hidden.")
	receipt.append("")
	receipt.append("| Still | State | Locale | Text scale | Reduced motion | Size | Time |")
	receipt.append("| --- | --- | --- | --- | --- | --- | --- |")

	print("CAPTURE draw expected")
	var mid: float = act.c3 * 0.5
	var wide: Camera3D = act.get_node("Stage/Wide")
	if args.has("egress-hold"):
		wide.make_current()
		await _still("egress-c3-plus-02.5", "C3 +2.5 s, thin, wide", act.c3 + 2.5)
		print("CAPTURE first frame saved")
		await _still("egress-c3-plus-10", "C3 +10 s, thin, wide", act.c3 + 10.0)
		await _still("egress-c3-plus-20", "C3 +20 s, thin, wide", act.c3 + 20.0)
		await _still("final-hold-wide", "C3 +30 s, restored daylight, thin, wide", act.c3 + 30.0)
		_finish()
		return
	if args.has("totality-water"):
		wide.make_current()
		await _capture_totality_water(storm, mid)
		_finish()
		return
	var glance: Camera3D = act.get_node("Stage/Contact")
	var plate_light := args.has("plate-light")
	var rig_pass := true
	if args.has("rig-gate") or plate_light:
		rig_pass = await _rig_stills(mid, plate_light)
		if canvas_order_failed or (not rig_pass and (not plate_light or not args.has("contact-gate"))):
			_finish(1)
			return
		wide.make_current()
	if args.has("scene-gate") or args.has("contact-gate"):
		await _scene_gate(storm, wide, glance, mid)
		if args.has("contact-gate"):
			wide.make_current()
			_save_still(storm, "contacts-c2--150", "C2 −150 s, thin, wide")
			for second in [-75, -20, -1, 1, 3, 9]:
				await _still("contacts-c2-%+d" % second, "C2 %+d s, thin, wide" % second, second)
			await _still("contacts-c2-before", "C2 −1 frame at 60 fps, thin, wide", -1.0 / 60.0)
			await _still("contacts-c2-at", "C2, thin, wide", 0.0)
			for offset in [-0.2, 0.2, 2.0]:
				await _still("contacts-c3-%+.1f" % offset, "C3 %+.1f s, thin, wide" % offset, act.c3 + offset)
			if args.has("c2-motion") and not await _contact_motion("c2", 0.0, 10):
				quit(1)
				return
			if args.has("c3-motion") and not await _contact_motion("c3", act.c3, 5):
				quit(1)
				return
			act.get_node("Stage/SeaGlance").make_current()
			for frame in [-1, 0, 1]:
				await _still("contacts-sea-c3-%+d" % frame, "C3 +1 s %+d frames, thin, sea outlook" % frame,
					act.c3 + 1.0 + frame / 60.0)
			if foreground_pass:
				var status := FileAccess.open(output.path_join("eclipse-centres.txt"), FileAccess.WRITE)
				if status == null:
					printerr("Could not write foreground-pass eclipse centres")
					quit(1)
					return
				status.store_string("\n".join(eclipse_centres) + "\n")
				_finish()
				return
			var transparent := await _check_transparent_pale_mask()
			var proportional := await _check_partial_pale_mask()
			_finish(0 if transparent and proportional and rig_pass else 1)
			return
		_finish()
		return
	var totality_wide := await _still("totality-wide", "Mid-totality, thin", mid)
	print("CAPTURE first frame saved")
	var sea: Camera3D = act.get_node("Stage/SeaGlance")
	if args.size() == 3 and args[1] == "row-b":
		sea.make_current()
		var outlook := await _still("totality-sea", "Mid-totality, sea outlook at 30°", mid)
		var wide_pass := _check_horizon_still(totality_wide, "wide", args[2])
		var sea_pass := _check_horizon_still(outlook, "sea", args[2])
		_finish(0 if wide_pass and sea_pass else 1)
		return
	glance.make_current()
	await _still("totality-glance", "Mid-totality, thin", mid)
	var late: float = act.c3 * 0.91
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
	receipt.append("C2 glance mean rendered luma above the caption area (8-bit scale): " + ", ".join(luma_trace))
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
	var cover := _wide_cloud_cover(wide, totality_wide, sky_only, cloudless)
	var summary := "Glance thick vs thinnest: %.2f%% differ by ≥ 12 RGB levels. Wide sky cloud cover: %.2f%%." % [
		100.0 * difference, 100.0 * cover]
	print("CAPTURE ", summary)
	if difference <= 0.10 or cover < 0.50:
		printerr("Totality pixels did not meet the cloud thresholds")
		quit(1)
		return
	receipt.append("")
	receipt.append(summary)
	var mid_luma := _cloud_luma(wide, totality_wide, sky_only, cloudless)
	var ninth_luma := _cloud_luma(wide, ninth_wide, ninth_sky, ninth_clear)
	if not _check_totality_pixels(mid_luma, ninth_luma, aureoles):
		quit(1)
		return
	if not _check_wide_horizon_peak(wide, totality_wide) or not _check_horizon_openings(wide, sky_only):
		quit(1)
		return
	sea.make_current()
	var outlook := await _picture(mid)
	if not _check_sea_reflection(sea, outlook):
		quit(1)
		return
	_save_still(outlook, "totality-sea", "Mid-totality, sea outlook at 30°")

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
			var width := "C2 −1 s base bead diameter at 20%% of peak: %.1f px." % glint.y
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


func _capture_totality_water(storm: Image, mid: float) -> void:
	_save_still(storm, "water-pre-eclipse", "C2 −150 s, thin, wide")
	print("CAPTURE first frame saved")
	var c2 := await _still("water-c2", "C2, thin, wide", 0.0)
	var totality := await _still("water-mid-totality", "Mid-totality, thin, wide", mid)
	var totality_next := await _still("water-mid-totality-plus-1", "Mid-totality +1.0 s, thin, wide", mid + 1.0)
	var c3 := await _still("water-c3", "C3, thin, wide", act.c3)
	receipt.append_array([
		"", "Display RGB luma (Rec. 709 weights on 8-bit RGB), mean and population standard deviation.",
		"Both bands use columns 100–899, clear of the shelter. Sky rows 875–904, sea rows 925–954.",
		"Reflection patch: columns 700–1000, rows 908–920 (inclusive).",
		"Glow above patch: same columns, rows 890–904. Sea and sky away from glow use columns 100–299.",
		"", "| Wide | Sea mean / spread | Sky mean / spread | Patch luma / spread | Patch R−B | Glow luma / R−B | Away sea / sky luma |",
		"| --- | ---: | ---: | ---: | ---: | ---: | ---: |",
	])
	for sample in [["Pre-eclipse", storm], ["C2", c2], ["Mid-totality", totality],
			["Mid-totality +1.0 s", totality_next], ["C3", c3]]:
		var sea := _water_band_luma(sample[1], Rect2i(100, 925, 800, 30))
		var sky := _water_band_luma(sample[1], Rect2i(100, 875, 800, 30))
		var patch := _water_band_luma(sample[1], Rect2i(700, 908, 301, 13))
		var glow := _water_band_luma(sample[1], Rect2i(700, 890, 301, 15))
		var away_sea := _water_band_luma(sample[1], Rect2i(100, 925, 200, 30))
		var away_sky := _water_band_luma(sample[1], Rect2i(100, 875, 200, 30))
		receipt.append("| %s | %.2f / %.2f | %.2f / %.2f | %.2f / %.2f | %.2f | %.2f / %.2f | %.2f / %.2f |" % [
			sample[0], sea.x, sea.y, sky.x, sky.y, patch.x, patch.y, patch.z, glow.x, glow.z, away_sea.x, away_sky.x,
		])

	var material: ShaderMaterial = act.get_node("Stage/Atlantic").material_override
	var reflection: Variant = material.get_shader_parameter("glow_reflection")
	if reflection is Vector2:
		material.set_shader_parameter("glow_reflection", Vector2(0.0, reflection.y))
		var plain := await _picture(mid)
		var fade := 0
		for y in range(908, 1009):
			var row := Rect2i(700, y, 301, 1)
			if _water_band_luma(totality, row).x - _water_band_luma(plain, row).x >= 2.0:
				fade = y - 908
		receipt.append("")
		receipt.append("Mid-totality reflection fades into the plain sea after %d px. Measured from row 908 to the last row at least 2 luma above a same-time render with the reflection disabled, in columns 700–1000." % fade)


func _water_band_luma(picture: Image, box: Rect2i) -> Vector3:
	var sum := 0.0
	var squares := 0.0
	var warmth := 0.0
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var pixel := picture.get_pixel(x, y)
			var luma := pixel.get_luminance() * 255.0
			sum += luma
			squares += luma * luma
			warmth += (pixel.r - pixel.b) * 255.0
	var area := float(box.get_area())
	var mean := sum / area
	return Vector3(mean, sqrt(maxf(0.0, squares / area - mean * mean)), warmth / area)


func _prepare_foreground_pass(mark_set: bool) -> void:
	act.get_node("WorldEnvironment").compositor = null
	act.environment.background_mode = Environment.BG_COLOR
	act.environment.background_color = Color.BLACK
	act.environment.glow_enabled = false
	var stage := act.get_node("Stage")
	stage.get_node("Atlantic").hide()
	stage.get_node("ShelterReflections").hide()
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color.RED
	var magenta := red.duplicate() as StandardMaterial3D
	magenta.albedo_color = Color.MAGENTA
	var cloth_mask := (magenta if mark_set else white).duplicate() as StandardMaterial3D
	cloth_mask.cull_mode = BaseMaterial3D.CULL_DISABLED
	var roof_mask := cloth_mask.duplicate() as StandardMaterial3D
	roof_mask.albedo_color = Color(1.0, 0.5, 1.0)
	var opening_layer: int = stage.get_node("SeaOpening").light_cull_mask if mark_set else 0
	var paths := ["PrincipeRig"] if stage.has_node("PrincipeRig") else STAND_INS
	var replaced := []
	for path in paths:
		replaced.append(stage.get_node(path))
	for mesh: MeshInstance3D in stage.find_children("*", "MeshInstance3D", true, false):
		# Hidden surface overrides can leave stale material RIDs on teardown (Godot #85817).
		for surface in range(mesh.get_surface_override_material_count()):
			mesh.set_surface_override_material(surface, null)
		mesh.material_override = white
		if mesh.get_parent() == stage and mesh.name.begins_with("Canvas"):
			var roof: bool = mesh.name.begins_with("Canvas roof") or mesh.name.begins_with("Canvas eave") \
				or mesh.name.begins_with("Canvas opening")
			mesh.material_override = roof_mask if mark_set and roof else cloth_mask
		elif mesh.get_parent() == stage and (mesh.layers & opening_layer) != 0:
			# Red marks the comparator footprint. Blue distinguishes set from rig in the receipt.
			mesh.material_override = magenta
		for part: Node in replaced:
			if part == mesh or part.is_ancestor_of(mesh):
				mesh.material_override = red
				break


func _canvas_luma_ok(canvas: float, panel: float) -> bool:
	return canvas <= panel


func _rig_stills(mid: float, plate_light: bool) -> bool:
	var rig := act.get_node("Stage/PrincipeRig") as Node3D
	var camera := Camera3D.new()
	camera.far = 24000.0
	camera.near = 0.02
	rig.add_child(camera)
	camera.make_current()
	camera.position = Vector3(-0.420, 1.660, 0.620)
	camera.look_at(rig.to_global(Vector3(0.230, 1.250, 0.200)))
	camera.fov = 38.5
	if plate_light:
		await _still("plate-changing-daylight", "C2 −150 s, thin, reconstructed breech eye", -150.0)
		print("CAPTURE first frame saved")
	var totality := await _picture(mid)
	var panel := _crop_luma(totality, Rect2i(290, 600, 180, 280))
	var canvas := _crop_luma(totality, Rect2i(1600, 400, 300, 200))
	_save_still(totality, "plate-changing-totality" if plate_light else "plate-changing",
		"C2 +151 s, thin, reconstructed breech eye, canvas %.2f / panel %.2f luma" % [canvas, panel])
	if not plate_light:
		print("CAPTURE first frame saved")
	if not _canvas_luma_ok(canvas, panel):
		canvas_order_failed = true
		printerr("CAPTURE ERROR: Totality canvas luma %.2f exceeds holder panel luma %.2f" % [canvas, panel])
		return false
	if plate_light:
		var probe: ReflectionProbe = act.get_node("Stage/ShelterReflections")
		var intensity := probe.intensity
		probe.intensity = 0.0
		var probe_off := await _still("plate-changing-totality-probe-off", "C2 +151 s, thin, shelter reflections off", mid)
		await _still("plate-changing-daylight-probe-off", "C2 −150 s, thin, shelter reflections off", -150.0)
		probe.intensity = intensity
		var pull_delta := _crop_luma(totality, BRASS_PULL) - _crop_luma(probe_off, BRASS_PULL)
		var summary := "Totality brass pull mean luma gain with probe: %.3f/255 (minimum 3/255)." % pull_delta
		print("CAPTURE ", summary)
		receipt.append("")
		receipt.append(summary)
		return pull_delta >= 3.0
	camera.position = Vector3(1.25, 2.25, 4.75)
	camera.look_at(rig.to_global(Vector3(2.0, 0.85, 0.0)))
	camera.fov = 40.0
	await _still("rig-wide", "C2 +151 s, thin, shelter and complete instrument", mid)
	var live_texture: ViewportTexture = rig.reflection_view.get_texture()
	var mirror: MeshInstance3D = rig.mirror
	var material := mirror.get_active_material(0) as ShaderMaterial
	if material == null or material.get_shader_parameter("reflection") != live_texture:
		printerr("CAPTURE ERROR: The rendered mirror is not bound to its live reflection texture")
		return false
	var reflection := live_texture.get_image()
	if reflection == null or reflection.get_size() != Vector2i(768, 768):
		printerr("The live mirror did not produce its 768×768 render")
		return false
	var low := 1.0
	var high := 0.0
	for y in range(64, 704, 32):
		for x in range(64, 704, 32):
			var luma := reflection.get_pixel(x, y).get_luminance()
			low = minf(low, luma)
			high = maxf(high, luma)
	if high <= low:
		printerr("The wide did not yield a non-flat live mirror reflection")
		return false
	rig_wide_mirror_pixels = await _saved_mirror_pixels(rig.mirror)
	if rig_wide_mirror_pixels == 0:
		printerr("rig-wide.png has no visible mirror-surface pixels")
		return false
	reflection.convert(Image.FORMAT_RGBA8)
	_save_still(reflection, "rig-mirror-buffer", "Live coelostat reflection in the rig wide")
	return true


func _saved_mirror_pixels(mirror: MeshInstance3D) -> int:
	var saved := Image.load_from_file(output.path_join("rig-wide.png"))
	var original := mirror.material_override
	var marker := StandardMaterial3D.new()
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.disable_fog = true
	marker.albedo_color = Color.GREEN
	mirror.material_override = marker
	var foreground := await _draw_picture()
	mirror.material_override = original
	mirror.hide()
	var without_mirror := await _draw_picture()
	mirror.show()
	var pixels := 0
	for y in SIZE.y:
		for x in SIZE.x:
			var color := foreground.get_pixel(x, y)
			if color.g > 0.0 and color.r == 0.0 and color.b == 0.0 \
					and saved.get_pixel(x, y) != without_mirror.get_pixel(x, y):
				pixels += 1
	return pixels


func _scene_gate(storm: Image, wide: Camera3D, glance: Camera3D, mid: float) -> void:
	_save_still(storm, "storm-daylight-wide", "Storm daylight, C2 −150 s, thin preset")
	if not OS.get_cmdline_user_args().has("rig-gate") and not OS.get_cmdline_user_args().has("plate-light"):
		print("CAPTURE first frame saved")
	await _still("totality-wide", "Mid-totality, C2 +%.1f s, thin" % mid, mid)
	glance.make_current()
	await _still("totality-glance", "Mid-totality, C2 +%.1f s, thin" % mid, mid)
	for second in range(-10, 10):
		var name := "c2-%s-%02d" % ["minus" if second < 0 else "plus", absi(second)]
		await _still(name, "C2 %+d s, thin, contact glance" % second, float(second))
	for view in [wide, glance]:
		view.make_current()
		var shot := "wide" if view == wide else "glance"
		for cloud in range(3):
			act.cloud_state = cloud
			var label: String = ["thinnest", "thin", "thick"][cloud]
			await _still("cloud-%s-%s" % [shot, label],
				"Mid-totality, C2 +%.1f s, %s" % [mid, label], mid)
	act.cloud_state = 1
	wide.make_current()
	var late: float = act.c3 * 0.91
	await _still("totality-late-wide", "Last third, C2 +%.2f s, thin preset with late thinning" % late, late)
	for second in [-1, 1, 3, 9]:
		await _still("c2-wide-%+d" % second, "C2 %+d s, thin, wide" % second, float(second))
	for offset in [-0.2, 0.2]:
		await _still("c3-wide-%+.1f" % offset, "C3 %+.1f s, thin, wide" % offset, act.c3 + offset)
	act.get_node("Stage/SeaGlance").make_current()
	await _still("totality-sea", "Mid-totality, C2 +%.1f s, thin, sea outlook at 30°" % mid, mid)


func _contact_motion(contact: String, centre: float, radius: int) -> bool:
	var frames := output.path_join(contact + "-motion")
	var status := DirAccess.make_dir_absolute(frames)
	if status != OK:
		printerr("Could not create %s: %s" % [frames, error_string(status)])
		return false
	var started := Time.get_datetime_string_from_system(false, true)
	var count := radius * 120 + 1
	var sun_centres := PackedStringArray()
	for frame in range(count):
		act.seek(centre - radius + frame / 60.0)
		var picture := await _draw_picture()
		if contact == "c3":
			var sun := _sun_centre()
			sun_centres.append("%d %d" % [sun.x, sun.y])
		var path := frames.path_join("%04d.png" % frame)
		status = picture.save_png(path)
		if status != OK:
			printerr("Could not save %s: %s" % [path, error_string(status)])
			return false
	if contact == "c3":
		var path := frames.path_join("sun-centres.txt")
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			printerr("Could not write %s: %s" % [path, error_string(FileAccess.get_open_error())])
			return false
		file.store_string("\n".join(sun_centres) + "\n")
		if file.get_error() != OK:
			printerr("Could not write %s: %s" % [path, error_string(file.get_error())])
			return false
	receipt.append("")
	receipt.append("Motion: %s −%d s through +%d s, thin, wide. %d frames at 60 fps, %s. %s · scale %s · reduced motion %s · %s JST." % [
		contact.to_upper(), radius, radius, count, SIZE, settings.get_value("ui", "language"), settings.get_value("ui", "text_scale"),
		settings.get_value("ui", "reduced_motion"), started,
	])
	return true


func _capture_c2_corona() -> void:
	act.get_node("Stage/Contact").make_current()
	var args := OS.get_cmdline_user_args()
	receipt.append_array([
		"# Príncipe second-contact corona",
		"",
		"Candidate: `%s`. Main: `%s`." % [args[2], args[3]],
		"Launcher: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"),
		"Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"),
		"",
		"Contact camera. Main is on the left in each pair and uses the original sky path with inner corona gain set to 1.",
		"",
		"| Still | State | Locale | Text scale | Reduced motion | Size | Time |",
		"| --- | --- | --- | --- | --- | --- | --- |",
	])
	var levels := PackedStringArray([
		"",
		"Peak and count use an aperture of 60 px about the projected Sun, covering the corona and its rim. Counts use any RGB channel >120.",
		"",
		"| State | Main peak | Main px >120 | Candidate peak | Candidate px >120 | Max RGB Δ outside 60 px | Max RGB Δ whole frame |",
		"| --- | ---: | ---: | ---: | ---: | ---: | ---: |",
	])
	print("CAPTURE draw expected")
	var protected_frames_match := true
	for cloud in [1, 2]:
		act.cloud_state = cloud
		var weather := "thin" if cloud == 1 else "thick"
		for second: float in [0.0, 1.0, 3.0, 9.0, -1.0, -0.5, -1.0 / 60.0]:
			var candidate := await _picture(second)
			act.sky_material.set_shader_parameter("inner_corona_gain", 1.0)
			var main := await _draw_picture()
			var centre := _sun_centre()
			var stem := "%s-c2-%+.3f" % [weather, second]
			var state := "%s, Contact camera, C2 %+.3f s" % [weather, second]
			_save_still(main, stem + "-main", state)
			_save_still(candidate, stem + "-candidate", state)
			if cloud == 1 and second == 0.0:
				print("CAPTURE first frame saved")
			var main_levels := _ingress_levels(main, centre)
			var candidate_levels := _ingress_levels(candidate, centre)
			var delta := _ingress_frame_delta(main, candidate, centre)
			var protected_delta: int = delta[2] if cloud == 2 or second < 0.0 or second >= 9.0 else delta[1]
			if protected_delta > 2:
				printerr("%s exceeds the two-level tolerance in protected pixels: %d" % [state, protected_delta])
				protected_frames_match = false
			var pair := Image.create_empty(SIZE.x * 2, SIZE.y, false, Image.FORMAT_RGB8)
			pair.blit_rect(main, Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
			pair.blit_rect(candidate, Rect2i(Vector2i.ZERO, SIZE), Vector2i(SIZE.x, 0))
			_save_still(pair, stem + "-pair", state)
			levels.append("| %s | %d | %d | %d | %d | %d | %d |" % [state,
				main_levels.x, main_levels.z, candidate_levels.x, candidate_levels.z, delta[1], delta[2]])
	receipt.append_array(levels)
	_finish(0 if protected_frames_match else 1)


func _capture_ingress_bloom() -> void:
	var glance: Camera3D = act.get_node("Stage/Contact")
	glance.make_current()
	var measure_path := output.path_join("measures.md")
	var measures := FileAccess.open(measure_path, FileAccess.WRITE)
	if measures == null:
		printerr("Could not open %s: %s" % [measure_path, error_string(FileAccess.get_open_error())])
		quit(1)
		return
	receipt.append_array([
		"# Príncipe ingress diamond ring",
		"",
		"Candidate: `%s`" % OS.get_cmdline_user_args()[2],
		"Launcher: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"),
		"Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"),
		"",
		"[Measurements](<%s>)" % measure_path,
		"",
		"| Still | State | Locale | Text scale | Reduced motion | Size | Time |",
		"| --- | --- | --- | --- | --- | --- | --- |",
	])
	measures.store_string("\n".join([
		"# Príncipe ingress diamond ring measurements",
		"",
		"Draft PR #1358 · candidate `%s` · %s JST" % [
			OS.get_cmdline_user_args()[2], Time.get_datetime_string_from_system(false, true)],
		"",
		"Native 1920×1080 SDR, Contact camera. Each main still restores the main bead with the same camera, sky and cloud weather.",
		"Peak and counts use the 60 px disc around the projected limb bead. The white-core count requires every channel at 250 or more.",
		"Above 120 is reported for both any channel and all channels. Count columns show main / candidate.",
		"The sky radius is the farthest point that differs from main by more than two RGB levels inside the disc.",
		"Radial deltas are maximum absolute RGB differences in 5 px rings beginning at 15 px.",
		"",
		"| Weather and time | Main | Candidate | Centre (px) | Peak | All ≥250 | Any >120 | All >120 | Sky radius (px) | Max Δ in rings 15–40 px | Max Δ outside 60 px | Max Δ whole frame |",
		"| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | --- | ---: | ---: |",
	]) + "\n")
	print("CAPTURE draw expected")
	for cloud in [1, 2]:
		act.cloud_state = cloud
		var label := "thin" if cloud == 1 else "thick"
		await _ingress_bloom_pair(label + "-c2-minus-1", -1.0, measures)
		if cloud == 1:
			print("CAPTURE first frame saved")
		await _ingress_bloom_pair(label + "-c2-minus-0p5", -0.5, measures)
		if cloud == 1:
			await _ingress_bloom_pair(label + "-c2-minus-frame", -1.0 / 60.0, measures)
		await _ingress_bloom_pair(label + "-c2", 0.0, measures)
		await _ingress_bloom_pair(label + "-c3-plus-0p5", act.c3 + 0.5, measures)
	measures.close()
	var folder := output.get_base_dir()
	var status := DirAccess.copy_absolute(measure_path, folder.path_join("measures.md"))
	if status != OK:
		printerr("Could not publish %s: %s" % [measure_path, error_string(status)])
		_finish(1)
		return
	var archive := FileAccess.open(folder.path_join(".archive-pr"), FileAccess.WRITE)
	if archive == null:
		printerr("Could not write the archive marker: %s" % error_string(FileAccess.get_open_error()))
		_finish(1)
		return
	archive.store_line("1358")
	archive.close()
	_finish()


func _ingress_bloom_pair(stem: String, seconds: float, measures: FileAccess) -> void:
	var candidate := await _picture(seconds)
	var sky: ShaderMaterial = act.sky_material
	var limb: Vector2 = sky.get_shader_parameter("moon_offset")
	limb = limb.normalized() * float(sky.get_shader_parameter("sun_radius"))
	var sun: Vector3 = sky.get_shader_parameter("sun_direction")
	var east: Vector3 = sky.get_shader_parameter("celestial_east")
	var north: Vector3 = sky.get_shader_parameter("celestial_north")
	var bead := (sun - east * limb.x - north * limb.y).normalized()
	var camera := viewport.get_camera_3d()
	var centre := Vector2i(camera.unproject_position(camera.global_position + bead * 100.0))
	if seconds < 0.0:
		sky.set_shader_parameter("diamond", act.cloud_deck.effect.contact_bead.w)
		sky.set_shader_parameter("ingress_flare", Vector4.ZERO)
	var main := await _draw_picture()
	var main_name := stem + "-main"
	var candidate_name := stem + "-candidate"
	var state := "%s, Contact camera, C2 %+.3f s" % [stem, seconds]
	_save_still(main, main_name, state)
	_save_still(candidate, candidate_name, state)
	var main_levels := _ingress_levels(main, centre)
	var candidate_levels := _ingress_levels(candidate, centre)
	var delta := _ingress_frame_delta(main, candidate, centre)
	measures.store_line("| %s | [Main](<%s>) | [Candidate](<%s>) | %s | %d / %d | %d / %d | %d / %d | %d / %d | %.1f | %s | %d | %d |" % [
		stem, output.path_join(main_name + ".png"), output.path_join(candidate_name + ".png"), centre,
		main_levels.x, candidate_levels.x, main_levels.y, candidate_levels.y,
		main_levels.z, candidate_levels.z, main_levels.w, candidate_levels.w,
		sqrt(delta[0]), delta[3], delta[1], delta[2],
	])


func _ingress_levels(picture: Image, centre: Vector2i) -> Vector4i:
	var levels := Vector4i.ZERO
	for y in range(-60, 61):
		for x in range(-60, 61):
			var offset := Vector2i(x, y)
			if offset.length_squared() > 3600:
				continue
			var pixel := picture.get_pixelv(centre + offset)
			var high := maxi(pixel.r8, maxi(pixel.g8, pixel.b8))
			var low := mini(pixel.r8, mini(pixel.g8, pixel.b8))
			levels.x = maxi(levels.x, high)
			levels.y += int(low >= 250)
			levels.z += int(high > 120)
			levels.w += int(low > 120)
	return levels


func _ingress_frame_delta(main: Image, candidate: Image, centre: Vector2i) -> Array:
	main.convert(Image.FORMAT_RGB8)
	candidate.convert(Image.FORMAT_RGB8)
	var reference := main.get_data()
	var actual := candidate.get_data()
	var sky_radius_squared := 0
	var outside := 0
	var full := 0
	var rings := PackedInt32Array([0, 0, 0, 0, 0])
	var stride := 3 * SIZE.x
	for y in SIZE.y:
		var row := y * stride
		if reference.slice(row, row + stride) == actual.slice(row, row + stride):
			continue
		for x in SIZE.x:
			var channel := row + x * 3
			var delta := maxi(absi(actual[channel] - reference[channel]),
				maxi(absi(actual[channel + 1] - reference[channel + 1]),
					absi(actual[channel + 2] - reference[channel + 2])))
			full = maxi(full, delta)
			var radius_squared := Vector2i(x, y).distance_squared_to(centre)
			if radius_squared > 3600:
				outside = maxi(outside, delta)
			elif delta > 2:
				sky_radius_squared = maxi(sky_radius_squared, radius_squared)
			if radius_squared >= 225 and radius_squared < 1600:
				var ring := floori((sqrt(radius_squared) - 15.0) / 5.0)
				rings[ring] = maxi(rings[ring], delta)
	return [sky_radius_squared, outside, full, rings]


func _finish(exit_code: int = 0) -> void:
	if rig_wide_mirror_pixels > 0:
		receipt.append("")
		receipt.append("rig-wide.png · %d visible mirror-surface pixels verified against the mirror foreground pass." % rig_wide_mirror_pixels)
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
	await RenderingServer.frame_post_draw
	viewport.get_parent().free()
	await RenderingServer.frame_post_draw
	print("CAPTURE done")
	quit(exit_code)


func _picture(seconds: float) -> Image:
	act.seek(seconds)
	while Engine.get_frames_drawn() < _reflection_ready_frame:
		await RenderingServer.frame_post_draw
	return await _draw_picture()


func _draw_picture() -> Image:
	var seconds: float = act._clock
	if seconds < act.START + _caption_seconds:
		_captions.show_caption("act3.day")
	elif seconds >= act.C2 and seconds < act.C2 + _caption_seconds:
		_captions.show_caption("act3.c2")
	elif seconds >= act.c3 and seconds < act.c3 + _caption_seconds:
		_captions.show_caption("act3.c3")
	else:
		_captions.clear_caption()
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _check_transparent_pale_mask() -> bool:
	var sky: ShaderMaterial = act.sky_material
	var sea: ShaderMaterial = act.get_node("Stage/Atlantic").material_override
	var masks: Texture2D = sky.get_shader_parameter("horizon_pale_masks")
	var frames: Array[Image] = []
	act.seek(act.c3 + 2.0)
	# A mask with zero alpha cannot change the bank even if its opening and shade channels are active.
	for channels in [Color(0.0, 1.0, 0.0, 0.0), Color(0.5, 0.0, 0.0, 0.0)]:
		var texel := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		texel.fill(channels)
		var texture := ImageTexture.create_from_image(texel)
		for material in [sky, sea]:
			material.set_shader_parameter("horizon_pale_masks", texture)
		frames.append(await _draw_picture())
	for material in [sky, sea]:
		material.set_shader_parameter("horizon_pale_masks", masks)
	var passed := frames[0].get_data() == frames[1].get_data()
	var summary := "%s · Transparent pale mask leaves the rendered pixels unchanged." % ("PASS" if passed else "FAIL")
	print("CAPTURE ", summary)
	receipt.append("")
	receipt.append(summary)
	return passed


func _check_partial_pale_mask() -> bool:
	# Evaluate the shared sky/sea function in display RGB, before the scene's tonemapping.
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
#include "res://v3/acts/act3_principe/horizon_haze.gdshaderinc"

uniform float probe_air;
uniform float probe_edge_width;

void fragment() {
	float angle = (1.0 - UV.y) * radians(3.8) - 0.010;
	// Point at the centre of each mask column across the 46.5-degree strip.
	float bearing = 0.142 + (0.565 - UV.x) * radians(46.5) - 2.32;
	vec3 sight = vec3(cos(angle) * sin(bearing), sin(angle), cos(angle) * cos(bearing));
	COLOR = vec4(horizon_srgb(paint_horizon(vec3(probe_air), sight, probe_edge_width, 1.0)), 1.0);
}
"""
	var masks := [Color8(0, 96, 0, 76), Color8(255, 255, 0, 0), Color8(255, 255, 0, 64), Color8(255, 255, 0, 128),
		Color8(255, 255, 0, 255), Color8(121, 255, 0, 255), Color8(121, 255, 0, 128)]
	var texels := Image.create_empty(2, masks.size(), false, Image.FORMAT_RGBA8)
	for row in masks.size():
		texels.set_pixel(0, row, masks[row])
		texels.set_pixel(1, row, Color(1.0, 1.0, 0.0, 0.0))
	var material := ShaderMaterial.new()
	material.shader = shader
	var air := Color(0.10, 0.10, 0.10).srgb_to_linear()
	var bank_tint := Color(0.25, 0.25, 0.25).srgb_to_linear()
	var edge_width := 0.008
	material.set_shader_parameter("probe_air", air.r)
	material.set_shader_parameter("probe_edge_width", edge_width)
	material.set_shader_parameter("horizon_bank_tint", Vector3(bank_tint.r, bank_tint.g, bank_tint.b))
	material.set_shader_parameter("horizon_pale_masks", ImageTexture.create_from_image(texels))
	# Isolate the pale blend from the separate amber contribution during egress.
	var transparent_strip := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	material.set_shader_parameter("horizon_strip", ImageTexture.create_from_image(transparent_strip))
	material.set_shader_parameter("horizon_closure", 1.0)
	material.set_shader_parameter("horizon_exposure", 1.0)
	material.set_shader_parameter("horizon_opening_tint", Vector3(0.85, 0.85, 0.85))
	var probe := SubViewport.new()
	# Sample between mask texels as well as near the tapered horizon edge.
	probe.size = Vector2i(2, masks.size() * 3)
	var rect := ColorRect.new()
	rect.size = Vector2(probe.size)
	rect.material = material
	probe.add_child(rect)
	root.add_child(probe)
	var max_error := 0.0
	var samples := PackedStringArray()
	for egress_edge: float in [0.0, 0.5]:
		material.set_shader_parameter("horizon_egress_edge", egress_edge)
		for pale_opacity: float in [1.0, 0.028, 0.5]:
			# Full closure and zero strip opacity reduce pale_opacity to 1 - horizon_egress_grade.
			material.set_shader_parameter("horizon_egress_grade", 1.0 - pale_opacity)
			probe.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var image := probe.get_texture().get_image()
			var behind := air.lerp(bank_tint, pale_opacity).linear_to_srgb().r
			for row in probe.size.y:
				var v := (row + 0.5) / probe.size.y
				var texel := clampf(v * masks.size() - 0.5, 0.0, masks.size() - 1)
				var mask: Color = masks[floori(texel)].lerp(masks[ceili(texel)], fmod(texel, 1.0))
				var height := (1.0 - v) * deg_to_rad(3.8)
				var edge := smoothstep(0.0, edge_width, height)
				var taper := clampf((height / edge_width - 0.75) / 9.25, 0.0, 1.0)
				var fade := lerpf(taper, 1.0, egress_edge)
				var pale := lerpf(behind * mask.g, 0.85, mask.r)
				var expected := lerpf(behind, pale, mask.a * edge * pale_opacity * fade)
				for column in probe.size.x:
					var pixel := image.get_pixel(column, row)
					var target := expected if column == 0 else behind
					max_error = maxf(max_error, maxf(absf(pixel.r - target),
						maxf(absf(pixel.g - target), absf(pixel.b - target))))
				if row % 3 == 1:
					samples.append("edge=%.1f opacity=%.3f R=%d A=%d → %.3f" % [
						egress_edge, pale_opacity, mask.r8, mask.a8, image.get_pixel(0, row).r])
	probe.free()
	var passed := max_error <= 2.0 / 255.0
	var summary := "%s · Pale mask follows strip UV, opening, alpha, opacity and taper (max RGB error %.2f/255, limit 2/255; %s)." % [
		"PASS" if passed else "FAIL", max_error * 255.0, ", ".join(samples)]
	print("CAPTURE ", summary)
	receipt.append("")
	receipt.append(summary)
	return passed


func _contact_glint_delta(seconds: float) -> Vector2:
	var contact := _sun_crop(await _picture(seconds))
	var core := contact
	if seconds == -1.0:
		# The 10–20 px gate measures the base bead. Keep the enhanced render for peak gain.
		act.sky_material.set_shader_parameter("diamond", act.cloud_deck.effect.contact_bead.w)
		act.sky_material.set_shader_parameter("ingress_flare", Vector4.ZERO)
		core = _sun_crop(await _draw_picture())
	# Leave the clock, cloud veil and direct scene lighting at the same state.
	act.sky_material.set_shader_parameter("diamond", 0.0)
	RenderingServer.call_on_render_thread(func() -> void: act.cloud_deck.effect.contact_bead = Vector4.ZERO)
	var muted := _sun_crop(await _draw_picture())
	var peak := 0.0
	var core_peak := 0.0
	var gains := PackedFloat32Array()
	for y in range(contact.get_height()):
		for x in range(contact.get_width()):
			var background := muted.get_pixel(x, y).get_luminance()
			var increase := core.get_pixel(x, y).get_luminance() - background
			gains.append(increase)
			core_peak = maxf(core_peak, increase)
			peak = maxf(peak, contact.get_pixel(x, y).get_luminance() - background)
	var area := 0
	for gain in gains:
		if gain > 0.20 * core_peak:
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


func _wide_cloud_cover(camera: Camera3D, frame: Image, sky: Image, clear: Image) -> float:
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	var sky_pixels := 0
	var cloud_pixels := 0
	for x in range(0, SIZE.x, 4):
		for y in range(0, SIZE.y, 2):
			var ray := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5))
			var altitude := rad_to_deg(asin(ray.y))
			var pixel := frame.get_pixel(x, y)
			if altitude > 2.0 and ray.dot(sun) < cos(deg_to_rad(5.0)) and pixel.is_equal_approx(sky.get_pixel(x, y)):
				sky_pixels += 1
				if clear.get_pixel(x, y).get_luminance() - pixel.get_luminance() >= 6.0 / 255.0:
					cloud_pixels += 1
	return float(cloud_pixels) / sky_pixels


func _check_horizon_still(frame: Image, shot: String, targets: String) -> bool:
	var path := targets.path_join("act3-horizon-strip-v1-mock-%s.png" % shot)
	var mock := Image.load_from_file(path)
	if frame == null or frame.get_size() != SIZE or mock == null or mock.get_size() != SIZE:
		printerr("Expected a %s %s still and mock at %s" % [SIZE, shot, path])
		return false

	# Full-width strip rows from edd-art's mock build, excluding the sea below.
	var rows := Vector2i(282, 418) if shot == "sea" else Vector2i(843, 911)
	var limit := 3.0 if shot == "sea" else 3.5
	var difference := Vector3.ZERO
	var amber_peak := 0
	for y in range(rows.x, rows.y):
		for x in SIZE.x:
			var actual := frame.get_pixel(x, y)
			var target := mock.get_pixel(x, y)
			difference += Vector3(absf(actual.r8 - target.r8), absf(actual.g8 - target.g8),
				absf(actual.b8 - target.b8))
			if actual.r8 - actual.b8 >= 15:
				amber_peak = maxi(amber_peak, actual.r8)
	difference /= float(SIZE.x * (rows.y - rows.x))
	var mean := (difference.x + difference.y + difference.z) / 3.0
	var summary := ("%s rows %d–%d mean absolute RGB error (8-bit): %.2f / %.2f / %.2f. "
		+ "Mean %.2f, limit %.2f. Amber peak %d/255, limit 235/255.") % [
		shot, rows.x, rows.y - 1, difference.x, difference.y, difference.z, mean, limit, amber_peak]
	print("CAPTURE ", summary)
	receipt.append("")
	receipt.append(summary)
	var horizon_ok := _check_wide_horizon_peak(act.get_node("Stage/Wide"), frame) if shot == "wide" \
		else _check_sea_reflection(act.get_node("Stage/SeaGlance"), frame)
	return mean <= limit and amber_peak <= 235 and horizon_ok


func _check_wide_horizon_peak(camera: Camera3D, frame: Image) -> bool:
	var peak := 0
	var ceiling := sin(deg_to_rad(3.0))
	for x in range(0, SIZE.x, 4):
		for y in range(0, SIZE.y, 2):
			var altitude := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5)).y
			if altitude >= -0.025 and altitude <= ceiling:
				var pixel := frame.get_pixel(x, y)
				if (pixel.r - pixel.b) * 255.0 >= 15.0:
					peak = maxi(peak, pixel.r8)
	var summary := "Wide elevation-band amber peak %d/255, limit 235/255." % peak
	print("CAPTURE ", summary)
	receipt.append("")
	receipt.append(summary)
	return peak <= 235


func _check_horizon_openings(camera: Camera3D, frame: Image) -> bool:
	# Use the sky-only wide so shelter silhouettes cannot become opening edges.
	var profile: Array[Vector2i] = []
	for x in range(0, SIZE.x, 4):
		var column := Vector2i.ZERO
		for y in range(0, SIZE.y, 2):
			var altitude := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5)).y
			if altitude >= -0.010 and altitude <= 0.040:
				var pixel := frame.get_pixel(x, y)
				var chroma := pixel.r8 - pixel.b8
				column.x = maxi(column.x, chroma)
				if chroma >= OPENING_CHROMA:
					column.y = maxi(column.y, pixel.r8)
		profile.append(column)

	var peaks := PackedInt32Array()
	var shortest_fade := SIZE.x
	var first := 0
	for column in range(profile.size() + 1):
		if column < profile.size() and profile[column].x >= OPENING_CHROMA:
			continue
		if column - first >= 3:
			var peak := 0
			for i in range(first, column):
				peak = maxi(peak, profile[i].y)
			peaks.append(peak)
			shortest_fade = mini(shortest_fade, _opening_fade(profile, first, -1))
			shortest_fade = mini(shortest_fade, _opening_fade(profile, column - 1, 1))
		first = column + 1

	peaks.sort()
	var ratio := float(peaks[-1]) / peaks[0] if peaks.size() >= 2 else 0.0
	var summary := "Horizon opening red peaks %s/255, ratio %.3f (2:1, rounded to RGB levels). Shortest end fade %d px (min 8)." % [
		peaks, ratio, shortest_fade if not peaks.is_empty() else 0]
	print("CAPTURE ", summary)
	receipt.append("")
	receipt.append(summary)
	return peaks.size() >= 2 and peaks[0] <= ceili(peaks[-1] / 2.0) and shortest_fade >= 8


func _opening_fade(profile: Array[Vector2i], edge: int, step: int) -> int:
	var valley := edge
	var column := edge + step
	while column >= 0 and column < profile.size() and profile[column].x < OPENING_CHROMA:
		var chroma := profile[column].x
		var rebound := chroma - profile[valley].x
		if rebound > 2:
			break
		# Two levels can be pixel variation unless the rise takes two steps or holds.
		var next := column + step
		if rebound == 2:
			var climbed := profile[column - step].x == chroma - 1
			var held := next >= 0 and next < profile.size() and profile[next].x >= chroma
			if climbed or held:
				break
		if rebound < 0:
			valley = column
		if chroma <= 6:
			break
		column = next
	return maxi(0, absi(valley - edge) - 1) * 4


func _check_sea_reflection(camera: Camera3D, frame: Image) -> bool:
	var glints := PackedVector4Array()
	var missing_baselines := PackedInt32Array()
	var crests := PackedInt32Array()
	var brightest := 0
	var unlit_excess := 0
	var reflection_overage := 0
	var material: ShaderMaterial = act.get_node("Stage/Atlantic").material_override
	var reflection: Vector2 = material.get_shader_parameter("glow_reflection")
	# sea.gdshader ends the reflection at -asin(sight.y) - 0.010 == glow_reflection.y.
	var reflection_cutoff := -sin(0.010 + reflection.y)
	# Rays that land on the clearing see the shore, not the sea.
	var to_stage: Transform3D = act.get_node("Stage").global_transform.affine_inverse()
	for x in range(0, SIZE.x, 4):
		var near_red := Vector3i.ZERO
		var trough := Vector3i(255, 255, 255)
		var crest := Vector3i.ZERO
		var crest_bands := 0
		var sea_excess := 0
		var sky_excess := 0
		var base_red := -1
		var slit := 0
		for y in range(0, SIZE.y, 2):
			var altitude := camera.project_ray_normal(Vector2(x + 0.5, y + 0.5)).y
			if altitude < -0.013 and altitude >= -0.034:
				var band := clampi(int((-altitude - 0.013) / 0.007), 0, 2)
				var red := frame.get_pixel(x, y).r8
				near_red[band] = maxi(near_red[band], red)
				# A glint rises and falls by four red levels within its band.
				if red <= crest[band] - 4:
					crest_bands |= 1 << band
				if red >= trough[band] + 4:
					crest[band] = maxi(crest[band], red)
				trough[band] = mini(trough[band], red)
			elif altitude < -0.046:
				var at := Vector2(x + 0.5, y + 0.5)
				if _lands_on_clearing(to_stage * camera.project_ray_origin(at), to_stage.basis * camera.project_ray_normal(at)):
					continue
				var pixel := frame.get_pixel(x, y)
				var excess := pixel.r8 - pixel.b8
				if altitude <= reflection_cutoff:
					unlit_excess = maxi(unlit_excess, excess)
				if altitude > -0.085:
					sea_excess = maxi(sea_excess, excess)
				# Keep the glint baseline in its original depth band.
				elif altitude < -0.085 and altitude > -0.104:
					base_red = maxi(base_red, pixel.r8)
			elif altitude >= -0.010 and altitude <= 0.040:
				var pixel := frame.get_pixel(x, y)
				var excess := pixel.r8 - pixel.b8
				if altitude < 0.018:
					slit = maxi(slit, excess)
				if altitude >= 0.0:
					sky_excess = maxi(sky_excess, excess)
		brightest = maxi(brightest, slit)
		if base_red < 0:
			missing_baselines.append(glints.size())
			glints.append(Vector4(0, 0, 0, slit))
		else:
			glints.append(Vector4(near_red.x - base_red, near_red.y - base_red, near_red.z - base_red, slit))
		crests.append(crest_bands)
		if sky_excess > 0:
			reflection_overage = maxi(reflection_overage, sea_excess - sky_excess)
		else:
			unlit_excess = maxi(unlit_excess, sea_excess)
	var fragments := 0
	for band in range(3):
		var length := 0
		var count := 0
		for column in glints.size():
			var sample := glints[column]
			if sample.w >= 0.48 * brightest and sample[band] >= 4.0 and (crests[column] & (1 << band)) != 0:
				length += 1
			else:
				count += int(length >= 2)
				length = 0
		fragments = maxi(fragments, count + int(length >= 2))
	# The bright core sets the endpoints. Only the water contributes to gaps inside them.
	var first := glints.size()
	var last := -1
	for column in glints.size():
		if glints[column].w >= maxf(15.0, 0.60 * brightest):
			first = mini(first, column)
			last = column
	var gaps := 0
	for column in range(first, last + 1):
		var sample := glints[column]
		gaps += int(maxf(sample.x, maxf(sample.y, sample.z)) < 4.0)
	var span := maxi(0, last - first + 1)
	var missing := 0
	for column in missing_baselines:
		if (column >= first and column <= last) or (glints[column].w >= 0.48 * brightest and crests[column] != 0):
			missing += 1
	var summary := ("Near-water glint fragments %d, minimum 3. %d missing columns across %d sampled columns. "
		+ "Distant sea red excess (R−B) outside glow %d/255, must be below 4/255. "
		+ "Distant sea red excess above same-column sky glow %d/255, limit 0/255.") % [
		fragments, gaps, span, unlit_excess, reflection_overage]
	if missing > 0:
		summary += " Glint baseline missing in %d columns in the bright core or candidate crests." % missing
	print("CAPTURE ", summary)
	receipt.append("")
	receipt.append(summary)
	return fragments >= 3 and span >= 2 and gaps == 0 and unlit_excess < 4 and reflection_overage == 0


func _lands_on_clearing(origin: Vector3, direction: Vector3) -> bool:
	const SHELTER := preload("res://v3/acts/act3_principe/shelter.gd")
	if direction.y >= 0.0:
		return false
	var hit := origin + direction * ((SHELTER.CLEARING_Y - origin.y) / direction.y)
	return SHELTER.CLEARING_OUTER.has_point(Vector2(hit.x, hit.z))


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
	# The caption starts at 87% of frame height. Leave room for its text and shadow.
	var sample_height := SIZE.y * 4 / 5
	var sum := 0.0
	for y in range(0, sample_height, 8):
		for x in range(0, SIZE.x, 8):
			sum += picture.get_pixel(x, y).get_luminance()
	return sum / (SIZE.x * sample_height / 64.0)


func _crop_luma(picture: Image, box: Rect2i) -> float:
	var sum := 0.0
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			sum += picture.get_pixel(x, y).get_luminance()
	return 255.0 * sum / box.get_area()


func _sun_crop(picture: Image) -> Image:
	return picture.get_region(Rect2i(_sun_centre() - Vector2i(48, 48), Vector2i(96, 96)))


func _sun_centre() -> Vector2i:
	var camera := viewport.get_camera_3d()
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	return Vector2i(camera.unproject_position(camera.global_position + sun * 100.0))


func _still(name: String, state: String, seconds: float) -> Image:
	var picture := await _picture(seconds)
	_save_still(picture, name, state)
	return picture


func _save_still(picture: Image, name: String, state: String) -> void:
	if foreground_pass and viewport.get_camera_3d().name != &"SeaGlance":
		var centre := _sun_centre()
		eclipse_centres.append("%s %d %d" % [name, centre.x, centre.y])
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
