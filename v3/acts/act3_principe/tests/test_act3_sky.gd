extends "../capture.gd"

signal late_thinning_sampled(expected: float, uploaded: float)

# The Atlantic's painted rows in the horizon-shader view.
const SEA_BOX := Rect2i(32, 101, 128, 2)

var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stills := OS.get_cmdline_user_args()
	if stills == PackedStringArray(["rendered-sky"]):
		await _check_rendered_sky()
		return
	if stills == PackedStringArray(["horizon-shader"]):
		await _check_rendered_horizon()
		return
	if stills == PackedStringArray(["pale-mask"]):
		if DisplayServer.get_name() == "headless":
			printerr("Pale-mask compositing requires a render-capable display driver.")
			quit(1)
			return
		quit(0 if await _check_partial_pale_mask() else 1)
		return

	act = Act.instantiate()
	act.playing = false
	var player_msaa := root.msaa_3d
	var player_screen_aa := root.screen_space_aa
	if stills.is_empty():
		root.add_child(act)
		_check(root.msaa_3d == Viewport.MSAA_DISABLED,
			"Act 3 player viewport selects the non-MSAA cloud pass (MSAA mode %d)" % root.msaa_3d)
		_check(root.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED,
			"Act 3 player viewport matches the capture's disabled screen-space AA")
	else:
		viewport = SubViewport.new()
		viewport.size = SIZE
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		root.add_child(viewport)
		viewport.add_child(act)
	_check(act.c3 == 302.0, "Totality must last 302 seconds")
	_check(_panel_blocks_axis_at_offset(0.15),
		"A binding edge 0.15 m above the barrel centerline blocks the clearance check")
	_check(not _canvas_luma_ok(33.8, 26.5), "Canvas brighter than holder panel fails capture")
	_check(_canvas_luma_ok(26.5, 33.8), "Canvas no brighter than holder panel passes capture")
	_check_opening_fade()
	_check_sea_reflection_gate()

	# Sample the actual shader and Environment inputs used by the scene.
	var lit := false
	for second in range(-150, 0):
		act.seek(second)
		var light := _direct_light()
		if second < -120:
			_check(light == 0.0, "Direct Sun light is off before the final 120 seconds at %d" % second)
		else:
			lit = lit or light > 0.0
	_check(lit, "Thin Sun supplies direct light")
	var ingress_bead_peak := 0.0
	var previous_cloud_state: int = act.cloud_state
	act.cloud_state = 0
	for frame in range(-60, 0):
		act.seek(frame / 60.0)
		# principe.gdshader's red bead contribution at the centre (falloff = 1).
		var diamond: float = act.sky_material.get_shader_parameter("diamond")
		ingress_bead_peak = maxf(ingress_bead_peak, 2.5 * diamond * act.environment.tonemap_exposure)
	_check(ingress_bead_peak > act.environment.glow_hdr_threshold,
		"Clear-sky ingress bead source peaks above the glow threshold (%.3f > %.3f)" % [
			ingress_bead_peak, act.environment.glow_hdr_threshold])
	act.cloud_state = 1
	for second: float in [-1.0, -0.5]:
		act.seek(second)
		var flare: Variant = act.sky_material.get_shader_parameter("ingress_flare")
		_check(flare is Vector4 and flare.x > 0.0 and
			Vector3(flare.y, flare.z, flare.w).is_equal_approx(Vector3(1.42, 2.2, 3.55)),
			"Thin-cloud C2 %+.1f s has a Gaussian flare with a tapered outer radius" % second)
	for sample: Vector2 in [Vector2(1, -2.0), Vector2(2, -0.5), Vector2(1, 0.0), Vector2(1, act.c3 + 0.5)]:
		act.cloud_state = int(sample.x)
		act.seek(sample.y)
		var flare: Variant = act.sky_material.get_shader_parameter("ingress_flare")
		_check(flare is Vector4 and flare.x == 0.0,
			"Ingress flare is off for cloud %d at C2 %+.1f s" % [act.cloud_state, sample.y])
	act.cloud_state = previous_cloud_state
	act.seek(-1.0)
	var ambient_before: float = act.environment.ambient_light_energy
	var zenith_before: Color = act.sky_colour(Vector3.UP)
	_check(_direct_light() > 0.0, "Ingress diamond ring supplies direct light")
	act.seek(0.0)
	_check(_direct_light() == 0.0, "Direct Sun light goes out at C2")
	act.seek(1.0)
	_check(ambient_before >= 10.0 * act.environment.ambient_light_energy,
		"Ambient light loses at least 10× between C2−1 and C2+1")
	var zenith: Color = act.sky_colour(Vector3.UP)
	_check(zenith_before.get_luminance() >= 10.0 * zenith.get_luminance(),
		"Zenith loses at least 10× between C2−1 and C2+1")
	_check(zenith.b > zenith.r and zenith.b > 0.0, "Totality zenith is indigo")
	var sky_horizon: Vector3 = act.sky_material.get_shader_parameter("sky_horizon")
	_check(sky_horizon.x > sky_horizon.y and sky_horizon.y > sky_horizon.z,
		"Totality sky horizon is amber (linear RGB %.4f / %.4f / %.4f)" % [
			sky_horizon.x, sky_horizon.y, sky_horizon.z])
	var sea_material: ShaderMaterial = act.get_node("Stage/Atlantic").material_override
	var horizon_light: Vector3 = sea_material.get_shader_parameter("horizon_fill")
	_check(horizon_light.x > horizon_light.z, "Totality sea horizon lighting is amber")
	_check_totality_water(sea_material)
	for second in range(1, int(act.c3)):
		act.seek(second)
		_check(_direct_light() == 0.0, "Direct Sun light is off during totality at C2+%d s" % second)
	act.seek(act.c3)
	_check(_direct_light() > 0.0, "Egress diamond ring supplies direct light")
	act.seek(act.c3 + 3.0)
	_check(_direct_light() == 0.0, "Direct Sun light ends after the egress diamond ring")

	for sample in [[-1.0, 0.0], [0.0, 0.0], [1.0, 1.0 / 9.0], [3.0, 3.0 / 9.0],
			[9.0, 1.0], [act.c3 - 0.2, 1.0], [act.c3 + 0.2, 0.0]]:
		act.seek(sample[0])
		var opacity: Variant = act.sky_material.get_shader_parameter("horizon_strip_opacity")
		_check(opacity is float and is_equal_approx(opacity, sample[1])
			and opacity == sea_material.get_shader_parameter("horizon_strip_opacity"),
			"Sky and sea strip opacity is %.3f at C2 %+.1f s" % [sample[1], sample[0]])

	_check_contact_horizon(sea_material)
	_check_c2_arrival()
	_check_c3_return()
	_check_shelter_sky()

	_check_reference()
	_check_volumetric_clouds()
	_check_corona_rays()
	if stills.size() == 3 and stills[0] == "row-b":
		_check_horizon_stills(stills[1], stills[2])
	elif not stills.is_empty():
		_check_ray_stills(stills[0])
	if stills.is_empty():
		_prepare_foreground_pass(false)
		for part in act.get_node("Stage").find_children("Canvas*", "MeshInstance3D", false, false):
			_check(part.material_override.cull_mode == BaseMaterial3D.CULL_DISABLED,
				"%s stays visible from inside the plain foreground mask" % part.name)
		var cartridge := act.get_node("Stage/PrincipeRig").find_child("Plate cartridge", true, false) as MeshInstance3D
		for surface in range(cartridge.mesh.get_surface_count()):
			_check(cartridge.get_surface_override_material(surface) == null,
				"The foreground mask clears the cartridge's hidden surface override %d before teardown" % surface)
	if stills.is_empty():
		root.remove_child(act)
		_check(root.msaa_3d == player_msaa and root.screen_space_aa == player_screen_aa,
			"Leaving Act 3 restores the player's previous AA settings")
	act.queue_free()
	print("Act 3 sky: %d/%d checks passed (%d failures)" % [checks - failures, checks, failures])
	quit(0 if failures == 0 else 1)


func _check_opening_fade() -> void:
	var profile: Array[Vector2i] = []
	for chroma: int in [24, 14, 8, 10, 10, 7, 5]:
		profile.append(Vector2i(chroma, 0))
	var fade := _opening_fade(profile, 0, 1)
	_check(fade == 4, "A two-level horizon rebound ends the fade at 4 px, got %d px" % fade)
	profile.remove_at(4)
	fade = _opening_fade(profile, 0, 1)
	_check(fade == 16, "An isolated two-level variation allows a 16 px fade, got %d px" % fade)
	profile.clear()
	for chroma: int in [24, 14, 8, 9, 10, 9, 7, 5]:
		profile.append(Vector2i(chroma, 0))
	fade = _opening_fade(profile, 0, 1)
	_check(fade == 4, "A two-step horizon rebound ends the fade at 4 px, got %d px" % fade)


func _check_sea_reflection_gate() -> void:
	var view := SubViewport.new()
	view.size = SIZE
	root.add_child(view)
	var camera := Camera3D.new()
	camera.fov = 30.0
	view.add_child(camera)
	# Look out from beyond the clearing so every downward ray lands on water.
	camera.global_position = act.get_node("Stage").to_global(Vector3(0.0, 0.0, -100.0))
	var frame := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	frame.fill(Color8(20, 20, 20))
	frame.fill_rect(Rect2i(560, 500, 160, 40), Color8(90, 60, 30))
	# One continuous band covers the bright core. A shallower band contains three crests.
	frame.fill_rect(Rect2i(560, 585, 160, 16), Color8(25, 25, 25))
	for x in [576, 624, 672]:
		frame.fill_rect(Rect2i(x, 572, 16, 4), Color8(40, 25, 20))
	_check(_check_sea_reflection(camera, frame), "Glints over a neutral distant sea pass")
	var tinted := frame.duplicate() as Image
	tinted.fill_rect(Rect2i(0, 630, SIZE.x, SIZE.y - 630), Color8(20, 10, 0))
	_check(not _check_sea_reflection(camera, tinted), "Tinting the entire distant sea red fails even with the same base red channel")
	frame.fill_rect(Rect2i(560, 656, 160, 44), Color8(64, 50, 30))
	_check(_check_sea_reflection(camera, frame), "A weaker reflection under the glow passes")
	tinted = frame.duplicate() as Image
	# These rows are below the shader's reflection cutoff, even under the lit sky columns.
	tinted.fill_rect(Rect2i(560, 732, 160, 16), Color8(20, 16, 16))
	_check(not _check_sea_reflection(camera, tinted), "Four red levels below the reflection fail even under lit sky")
	tinted = frame.duplicate() as Image
	# Near the bottom of the frame the rays are below the old -0.104 cutoff.
	tinted.fill_rect(Rect2i(560, SIZE.y - 16, 160, 16), Color8(20, 16, 16))
	_check(not _check_sea_reflection(camera, tinted), "Four red levels in lower distant water fail")
	# The lowest rows hit warm mud, but the bright core still samples water in the baseline band.
	camera.global_transform = act.get_node("Stage").global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.0))
	_check(_check_sea_reflection(camera, tinted), "Warm shore below the sea is not read as tinted water")
	# The clearing covers the baseline band while the glints still lie over water.
	camera.global_transform = Transform3D(Basis.IDENTITY, act.get_node("Stage").to_global(Vector3(0.0, 0.5, 0.0)))
	_check(not _check_sea_reflection(camera, frame), "Glints without a water baseline fail")
	_check(receipt[-1].contains("Glint baseline missing in 40 columns"), "Report the missing bright-column baselines")
	camera.global_position = act.get_node("Stage").to_global(Vector3(0.0, 0.0, -100.0))
	frame.fill_rect(Rect2i(560, 656, 160, 44), Color8(91, 60, 30))
	_check(not _check_sea_reflection(camera, frame), "A reflection one red level stronger than its sky column fails")
	view.free()


func _check_totality_water(sea: ShaderMaterial) -> void:
	act.seek(act.c3 * 0.5)
	var gain: Variant = sea.get_shader_parameter("totality_water_gain")
	var twilight: Vector3 = sea.get_shader_parameter("horizon_twilight")
	# Use the open-water base and the clear sky bank near the horizon, before exposure.
	var water := Color(twilight.x * 0.323, twilight.y * 0.407, twilight.z * 0.484).get_luminance()
	var bank := Color(0.0051, 0.0057, 0.00775).get_luminance()
	_check(gain is Vector2 and water * (gain.x + gain.y) < bank,
		"Mid-totality open-water crests stay darker than the sky bank")
	_check(gain is Vector2 and gain.y >= 0.18 and gain.y < gain.x,
		"Mid-totality open water has swell contrast above a positive trough level")
	var reflection: Variant = sea.get_shader_parameter("glow_reflection")
	_check(reflection is Vector2 and reflection.x > 0.0 and reflection.x < 1.0,
		"The sea reflects a fraction of the painted glow")
	_check(reflection is Vector2 and reflection.y >= 0.055 and reflection.y <= 0.095,
		"The glow reflection is confined to the horizon (angular reach in radians)")


func _hide_captions() -> void:
	# Captions cover the sea in these views, and their text changes would read as light steps.
	_captions = act.get_node("Soundscape/CinemaCaptions")
	_captions.hide()


func _check_rendered_sky() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Act 3 rendered sky checks require a render-capable display driver.")
		quit(1)
		return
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
	_hide_captions()
	if not act.cloud_deck.effect.enabled:
		await act.cloud_deck.textures_ready
	await RenderingServer.frame_post_draw
	print("CAPTURE draw expected")
	receipt.append_array([
		"# Act 3 rendered sky checks",
		"",
		"Launcher: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"),
		"Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"),
		"",
		"| Still | State | Locale | Text scale | Reduced motion | Size | Time |",
		"| --- | --- | --- | --- | --- | --- | --- |",
	])
	await _check_rendered_c3()
	_check(await _check_partial_pale_mask(), "Rendered pale-mask compositing")
	await _check_rendered_shelter()
	var status := _write_receipt(output.path_join("index.md"))
	_check(status == OK, "Write rendered sky receipt: %s" % error_string(status))
	print("CAPTURE done")
	quit(0 if failures == 0 else 1)


func _check_rendered_horizon() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Act 3 horizon shader checks require a render-capable display driver.")
		quit(1)
		return
	print("CAPTURE staging")
	if settings.load(OS.get_environment("EDD_SETTINGS_PATH")) != OK:
		printerr("Could not read isolated Act 3 capture settings")
		quit(1)
		return
	viewport = SubViewport.new()
	viewport.size = Vector2i(192, 192)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	root.add_child(viewport)
	act = Act.instantiate()
	act.playing = false
	viewport.add_child(act)
	_hide_captions()
	var world := act.get_node("WorldEnvironment") as WorldEnvironment
	var compositor := world.compositor
	world.compositor = null
	var water := act.get_node("Stage/Atlantic") as MeshInstance3D
	water.layers = 1 << 19
	var camera := Camera3D.new()
	camera.cull_mask = water.layers
	camera.fov = 14.0
	camera.far = 24000.0
	viewport.add_child(camera)
	# Level view toward the painted opening, with its lowest rows on the actual Atlantic mesh.
	var bearing := 0.142 - 2.32
	camera.look_at(Vector3(sin(bearing), 0.0, cos(bearing)))
	camera.make_current()
	receipt.append_array([
		"# Act 3 horizon shader checks", "",
		"Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"), "",
		"| Still | State | Locale | Text scale | Reduced motion | Size | Time |",
		"| --- | --- | --- | --- | --- | --- | --- |",
	])
	print("CAPTURE draw expected")
	await _check_horizon_opacity(act.sky_material, water.material_override)
	receipt.append("")
	await _check_horizon_shadow_steps()
	world.compositor = compositor
	await _check_late_thinning_upload()
	var status := _write_receipt(output.path_join("index.md"))
	_check(status == OK, "Write horizon shader receipt: %s" % error_string(status))
	print("Act 3 horizon shader: %d/%d checks passed (%d failures)" % [checks - failures, checks, failures])
	print("CAPTURE done")
	quit(0 if failures == 0 else 1)


func _check_late_thinning_upload() -> void:
	var clouds: SunshineCloudsGD = act.cloud_deck.effect
	if not clouds.enabled:
		await act.cloud_deck.textures_ready
	await RenderingServer.frame_post_draw
	await _picture(act.c3 * 0.95)
	RenderingServer.call_on_render_thread(func() -> void:
		# GenericData in CloudsInc.comp places horizon_light.w at std140 byte 284.
		var weather := clouds.rd.buffer_get_data(clouds.general_data_buffer, 284, 4)
		call_deferred("emit_signal", &"late_thinning_sampled", clouds.late_thinning, weather.decode_float(0))
	)
	var sample: Array = await late_thinning_sampled
	var summary := "Late-thinning GPU uniform %.6f (compositor %.6f)" % [sample[1], sample[0]]
	print(summary)
	receipt.append(summary)
	_check(sample[0] > 0.8 and is_equal_approx(sample[1], sample[0]), summary)


func _check_horizon_opacity(sky: ShaderMaterial, sea: ShaderMaterial) -> void:
	await _picture(9.0)
	var strip: Texture2D = sky.get_shader_parameter("horizon_strip")
	var sky_box := Rect2i(32, 62, 128, 24)
	var previous_response := {}
	# Change only the paint colour at each opacity so bank and pale-mask changes cannot pass the check.
	for opacity: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var pictures: Array[Image] = []
		for colour in [Color.BLUE, Color.RED]:
			var texel := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
			texel.fill(colour)
			var paint := ImageTexture.create_from_image(texel)
			for material in [sky, sea]:
				material.set_shader_parameter("horizon_strip", paint)
				material.set_shader_parameter("horizon_strip_opacity", opacity)
			pictures.append(await _draw_picture())
		if opacity == 0.0:
			_save_still(pictures[1], "horizon-opacity-off", "C2 +9 s, red probe paint at zero opacity")
			print("CAPTURE first frame saved")
		elif opacity == 1.0:
			_save_still(pictures[1], "horizon-opacity-on", "C2 +9 s, red probe paint at full opacity")
		for sample in [["sky", sky_box], ["sea", SEA_BOX]]:
			var blue := _sample_rgb(pictures[0], sample[1], Vector2i(-100, -100))
			var red := _sample_rgb(pictures[1], sample[1], Vector2i(-100, -100))
			var response := red.x - blue.x
			var summary := "%s strip opacity %.2f: red-channel response %.2f RGB levels" % [
				sample[0], opacity, response]
			print(summary)
			if opacity == 0.0:
				_check(absf(response) <= 1.0, summary + " (expected within ±1)")
			else:
				var rise := response - float(previous_response[sample[0]])
				_check(rise >= 1.0, "%s (rise %.2f, minimum 1)" % [summary, rise])
			if opacity == 1.0:
				_check(response >= 8.0, summary + " (expected at least 8)")
			previous_response[sample[0]] = response
	for material in [sky, sea]:
		material.set_shader_parameter("horizon_strip", strip)


func _check_horizon_shadow_steps() -> void:
	var sky_box := Rect2i(32, 4, 128, 84)
	# Cover the first and last fade frames and the immediately adjacent frames at both contacts.
	for contact in ["C2", "C3"]:
		var first := -61 if contact == "C2" else int(act.c3 * 60.0) - 1
		var last := 9 * 60 + 1 if contact == "C2" else int(act.c3 * 60.0) + 151
		# The edge of the glow gives way over 12 frames after C3, by up to 12 levels a frame.
		var limits := {"sky": 10.0, "sea": 10.0 if contact == "C2" else 16.0}
		var largest := {"sky": 0.0, "sea": 0.0}
		var previous := await _picture(first / 60.0)
		for frame in range(first + 1, last + 1):
			var picture := await _picture(frame / 60.0)
			for sample in [["sky", sky_box, 4], ["sea", SEA_BOX, 1]]:
				var box: Rect2i = sample[1]
				for y in range(box.position.y, box.end.y, sample[2]):
					for x in range(box.position.x, box.end.x, 4):
						var delta := picture.get_pixel(x, y) - previous.get_pixel(x, y)
						var step := maxf(absf(delta.r), maxf(absf(delta.g), absf(delta.b))) * 255.0
						largest[sample[0]] = maxf(largest[sample[0]], step)
			previous = picture
		for part: String in limits:
			var summary := "%s rendered %s shadow step %.2f RGB levels at 60 fps (maximum %d)" % [
				contact, part, largest[part], limits[part]]
			print(summary)
			receipt.append(summary)
			_check(largest[part] <= limits[part], summary)


func _check_rendered_c3() -> void:
	var frame_jump := 0.0
	var sky_jump := 0.0
	var sea_jump := 0.0
	for shot in ["Wide", "SeaGlance"]:
		act.get_node("Stage/" + shot).make_current()
		var previous := Vector3.ZERO
		# Include the step into contact and both steps adjacent to C3 +1 s.
		for frame in range(-1, 62):
			var picture := await _picture(act.c3 + frame / 60.0)
			var levels: Vector3
			if shot == "Wide":
				var sun := _sun_centre()
				levels.x = _sample_rgb(picture, Rect2i(Vector2i.ZERO, SIZE), sun).dot(Vector3.ONE / 3.0)
				levels.y = _sample_rgb(picture, Rect2i(800, 150, 300, 200), sun).dot(Vector3.ONE / 3.0)
			else:
				levels = _sample_rgb(picture, Rect2i(820, 590, 280, 80), Vector2i(-100, -100))
			if frame == 60:
				_save_still(picture, "c3-plus-one-" + shot.to_snake_case(), "C3 +1 s, " + shot)
				if shot == "Wide":
					print("CAPTURE first frame saved")
			if frame > -1:
				var jump := (levels - previous).abs()
				if shot == "Wide":
					frame_jump = maxf(frame_jump, jump.x)
					sky_jump = maxf(sky_jump, jump.y)
				else:
					sea_jump = maxf(sea_jump, maxf(jump.x, maxf(jump.y, jump.z)))
			previous = levels
	var summary := "C3 steps at 60 fps, frame %.2f / 1.0, sky box %.2f / 1.5, open-water RGB %.2f / 3.0." % [
		frame_jump, sky_jump, sea_jump]
	print("CAPTURE ", summary)
	receipt.append_array(["", summary])
	_check(frame_jump <= 1.0, "C3 rendered frame mean step exceeds 1.0")
	_check(sky_jump <= 1.5, "C3 rendered sky box mean step exceeds 1.5")
	_check(sea_jump <= 3.0, "C3 rendered open-water step exceeds 3 RGB levels")


func _sample_rgb(image: Image, box: Rect2i, sun: Vector2i) -> Vector3:
	var total := Vector3.ZERO
	var count := 0
	for y in range(box.position.y, box.end.y, 4):
		for x in range(box.position.x, box.end.x, 4):
			if (Vector2i(x, y) - sun).length_squared() > 40 * 40:
				var pixel := image.get_pixel(x, y)
				total += Vector3(pixel.r, pixel.g, pixel.b)
				count += 1
	return total * (255.0 / count)


func _check_rendered_shelter() -> void:
	var rig := act.get_node("Stage/PrincipeRig") as Node3D
	var camera := Camera3D.new()
	camera.far = 24000.0
	camera.near = 0.02
	rig.add_child(camera)
	camera.make_current()
	# Match the plate-light capture pose that defines BRASS_PULL.
	camera.position = Vector3(-0.420, 1.660, 0.620)
	camera.look_at(rig.to_global(Vector3(0.230, 1.250, 0.200)))
	camera.fov = 38.5
	var mid: float = act.c3 * 0.5
	await _picture(-150.0)
	var probe_on := await _still("shelter-probe-on", "C2 +151 s, brass slide pull with shelter reflections", mid)
	var probe := act.get_node("Stage/ShelterReflections") as ReflectionProbe
	var intensity := probe.intensity
	# Keep the probe's diffuse ambient override active in both pictures.
	probe.intensity = 0.0
	var probe_off := await _still("shelter-probe-off", "C2 +151 s, brass slide pull without shelter reflections", mid)
	probe.intensity = intensity
	_check_shelter_reflection_pixels(probe_on, probe_off)


func _check_shelter_reflection_pixels(probe_on: Image, probe_off: Image) -> void:
	var gain := _crop_luma(probe_on, BRASS_PULL) - _crop_luma(probe_off, BRASS_PULL)
	var summary := "Totality brass slide pull probe luma gain %.3f/255 (minimum 3/255)" % gain
	print("CAPTURE ", summary)
	receipt.append_array(["", summary])
	_check(gain >= 3.0, summary)


func _check_shelter_sky() -> void:
	var opening := act.get_node_or_null("Stage/SeaOpening") as AreaLight3D
	var reflected_sky := act.get_node_or_null("Stage/ShelterReflections") as ReflectionProbe
	_check(opening != null and reflected_sky != null, "The rig receives light and reflections from the shelter opening")
	if opening == null or reflected_sky == null:
		return
	_check(opening.light_cull_mask == (1 << 18),
		"SeaOpening is confined to the dedicated shelter receiver layer")
	_check(reflected_sky.reflection_mask == opening.light_cull_mask,
		"Shelter reflections use exactly the opening's receiver layers")
	_check(reflected_sky.ambient_mode == ReflectionProbe.AMBIENT_COLOR
		and reflected_sky.ambient_color_energy == 0.0,
		"The shelter probe replaces flat ambient with zero diffuse light")
	var rig := act.get_node("Stage/PrincipeRig")
	var tube := rig.find_child("astrograph", true, false)
	var rig_mesh := tube.find_child("Tube and rivets", true, false) as MeshInstance3D
	var canvas := act.get_node("Stage/Canvas roof") as MeshInstance3D
	var cloth := canvas.get_active_material(0) as StandardMaterial3D
	_check(canvas.mesh is ArrayMesh and cloth.normal_enabled and cloth.normal_texture != null
		and cloth.roughness_texture != null,
		"The roof is a fitted panel with the linen weave")
	_check(cloth.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		"The repeating roof linen uses anisotropic mipmap filtering")
	for texture: Texture2D in [cloth.albedo_texture, cloth.normal_texture, cloth.roughness_texture]:
		var linen_import := ConfigFile.new()
		var imported := linen_import.load(texture.resource_path + ".import")
		_check(imported == OK and linen_import.get_value("params", "mipmaps/generate", false),
			"%s imports with mipmaps" % texture.resource_path.get_file())
	var corner_post := act.get_node("Stage/Corner post") as MeshInstance3D
	var pine := corner_post.get_active_material(0) as StandardMaterial3D
	_check(pine.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		and pine.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY,
		"The corner post writes depth in the ordinary opaque pass")
	var passage := act.get_node_or_null("Stage/Canvas passage binding") as MeshInstance3D
	var binding := passage.get_active_material(0) as StandardMaterial3D if passage != null else null
	_check(passage != null and passage.mesh is ArrayMesh and binding != null
		and binding.backlight_enabled and binding.normal_enabled
		and binding.normal_texture == cloth.normal_texture
		and binding.normal_scale == cloth.normal_scale
		and binding.roughness_texture == cloth.roughness_texture
		and binding.roughness_texture_channel == cloth.roughness_texture_channel
		and binding.roughness == cloth.roughness,
		"The fitted tube passage binding matches the roof's linen maps and strengths")
	_check(binding != null and binding.cull_mode == BaseMaterial3D.CULL_DISABLED,
		"The fitted tube passage binding is visible from both sides")
	var tube_axis: Vector3 = tube.global_basis.x.normalized()
	var wall := act.get_node("Stage") as Node3D
	for panel: MeshInstance3D in wall.find_children("Canvas*", "MeshInstance3D", false, false):
		_check(panel.layers == opening.light_cull_mask,
			"%s is confined to the shelter receiver layer" % panel.name)
		var faces := panel.mesh.get_faces()
		for offset in [Vector3.ZERO, Vector3.UP * 0.12, Vector3.DOWN * 0.12,
				Vector3.UP * 0.15,
				tube_axis.cross(Vector3.UP) * 0.12, tube_axis.cross(Vector3.DOWN) * 0.12]:
			var start: Vector3 = panel.to_local(tube.global_position + offset)
			var direction := panel.global_basis.inverse() * tube_axis
			var blocked := false
			for index in range(0, faces.size(), 3):
				if Geometry3D.ray_intersects_triangle(start, direction, faces[index],
						faces[index + 1], faces[index + 2]) != null:
					blocked = true
					break
			_check(not blocked, "%s clears the astrograph passage" % panel.name)
	_check(act.get_node_or_null("Stage/BreechOpening") == null, "SeaOpening is the only interior light")
	var fittings := [
		tube.find_child("Breech housing and focusing fittings", true, false),
		tube.find_child("Plate cartridge", true, false), tube.find_child("Drawn blade and grip", true, false)]
	var interior := [rig_mesh, canvas, passage, corner_post, wall.get_node("Damp bench"),
		wall.get_node("Damp clearing under roof")] + fittings
	for name in ["rear_packing_case", "metronome_case"]:
		interior.append_array(rig.find_child(name, true, false).find_children("*", "MeshInstance3D", true, false))
	for part in interior:
		_check(part != null and (part.layers & opening.light_cull_mask) != 0,
			"%s receives the shared opening light" % part)
		if part == null:
			continue
		_check((part.layers & reflected_sky.reflection_mask) != 0,
			"%s receives shelter reflections" % part.name)
		for light_name in ["Sun", "CoronaFill", "HorizonRim"]:
			_check((part.layers & act.get_node(light_name).light_cull_mask) == 0,
				"%s stays outside %s receivers" % [part.name, light_name])
		if part in fittings:
			_check(part.layers == opening.light_cull_mask,
				"%s is confined to the shelter receiver layer" % part.name)
			for surface in range(part.mesh.get_surface_count()):
				var material := part.get_active_material(surface) as BaseMaterial3D
				_check(not material.disable_ambient_light and material.disable_specular_occlusion,
					"%s surface %d keeps probe specular with zero diffuse ambient" % [part.name, surface])
		else:
			_check(part.get_active_material(0).disable_ambient_light,
				"%s stays outside flat ambient" % part.name)
	var mirror_cell := rig.find_child("mirror_cell", true, false)
	var excluded := [wall.get_node("Damp clearing"), wall.get_node("Atlantic")]
	excluded.append_array(mirror_cell.find_children("*", "MeshInstance3D", false, false))
	for part: MeshInstance3D in excluded:
		_check((part.layers & opening.light_cull_mask) == 0,
			"%s stays outside the opening light" % part.name)
	act.seek(-150.0)
	var daylight_energy := opening.light_energy
	act.seek(151.0)
	_check(daylight_energy > opening.light_energy and opening.light_energy > 0.0,
		"The opening dims through totality while still supplying skylight")
	var probe_core := AABB(-reflected_sky.size / 2.0, reflected_sky.size).grow(-reflected_sky.blend_distance)
	for part: MeshInstance3D in fittings:
		var to_probe := reflected_sky.global_transform.affine_inverse() * part.global_transform
		_check(probe_core.encloses(to_probe * part.get_aabb()),
			"%s stays inside the probe's full ambient override at C2+151 s" % part.name)
	act.seek(act.c3 + 30.0)
	_check(opening.light_energy > daylight_energy * 0.5, "Opening light returns after totality")


func _check_c2_arrival() -> void:
	var clouds: CompositorEffect = act.cloud_deck.effect
	var rim: DirectionalLight3D = act.get_node("HorizonRim")
	var crossed := true
	var previous := Vector2.ZERO
	for second in [-1.25, -1.0, -0.5, 0.0, 0.5, 1.0, 1.25]:
		act.seek(second)
		var cloud_light: Vector3 = clouds.get("horizon_light")
		var light := Vector2(cloud_light.x, rim.light_energy)
		if second == -1.25:
			crossed = light == Vector2.ZERO
		else:
			crossed = crossed and light.x > previous.x and light.y > previous.y
		previous = light
	_check(crossed and previous.is_equal_approx(Vector2(0.34 * 0.62, 0.018)),
		"Cloud and foreground shading cross over throughout the 2.5 s centred on C2")
	act.seek(0.0)
	var initial: Variant = act.sky_material.get_shader_parameter("corona_scale")
	act.seek(1.5)
	var growing: Variant = act.sky_material.get_shader_parameter("corona_scale")
	act.seek(2.0)
	var at_two: Variant = act.sky_material.get_shader_parameter("corona_scale")
	act.seek(2.5)
	var full: Variant = act.sky_material.get_shader_parameter("corona_scale")
	_check(initial is float and growing is float and at_two is float and full is float
		and initial > 0.0 and initial <= at_two / 3.0
		and initial < growing and growing < at_two and at_two < full and full == 1.0,
		"Outer corona and cloud scattering grow to full size at C2+2.5 s")
	for cloud in [0, 1, 2]:
		act.cloud_state = cloud
		for second: float in [-1.0 / 60.0, 0.0, 1.0, 3.0, 9.0, act.c3 + 0.5]:
			act.seek(second)
			var gain: Variant = act.sky_material.get_shader_parameter("inner_corona_gain")
			var expected := 1.0
			if cloud < 2 and second >= 0.0 and second < 9.0:
				expected = 4.2 / act.environment.tonemap_exposure
			_check(gain is float and is_equal_approx(gain, expected),
				"Inner corona uses settled exposure during arrival, cloud %d at C2 %+.3f s" % [cloud, second])
	act.cloud_state = 1


func _check_c3_return() -> void:
	var sky: ShaderMaterial = act.sky_material
	var clouds: CompositorEffect = act.cloud_deck.effect
	var rim: DirectionalLight3D = act.get_node("HorizonRim")
	var corona_end := -1.0
	var overlap := 0.0
	var switch_at_contact := false
	var fade_end := -1.0
	var pre_contact := true
	var before := Vector2.ZERO
	for frame in range(-120, 181):
		var offset := frame / 60.0
		act.seek(act.c3 + offset)
		var visibility: Variant = sky.get_shader_parameter("corona_visibility")
		var corona: bool = bool(sky.get_shader_parameter("totality")) or (visibility is float and visibility > 0.0)
		var bead := float(sky.get_shader_parameter("diamond")) > 0.0
		var cloud_light: Vector3 = clouds.get("horizon_light")
		var light := Vector2(cloud_light.x, rim.light_energy)
		if frame < 0:
			pre_contact = pre_contact and corona and not bead
			before = light
		else:
			if not corona and corona_end < 0.0:
				corona_end = offset
			if corona and bead:
				overlap += 1.0 / 60.0
			if frame == 0:
				switch_at_contact = not light.is_equal_approx(before)
			if fade_end < 0.0 and light == Vector2.ZERO:
				fade_end = offset
	_check(pre_contact and overlap >= 0.5 and overlap <= 1.5 and corona_end >= 2.0 and corona_end <= 3.0,
		"Only after C3, sunlight and corona coexist for 0.5–1.5 s and corona is gone in 2–3 s")
	_check(not switch_at_contact and fade_end >= 1.0 and fade_end <= 2.5,
		"Cloud and foreground shading cross over from C3 over 1.0–2.5 s")


func _check_contact_horizon(sea: ShaderMaterial) -> void:
	var sky: ShaderMaterial = act.sky_material
	var haze = preload("res://v3/acts/act3_principe/horizon_haze.gdshaderinc")
	var masks := sky.get_shader_parameter("horizon_pale_masks") as Texture2D
	_check(masks != null and masks == sea.get_shader_parameter("horizon_pale_masks")
		and masks.resource_path.ends_with("act3-horizon-strip-v1-pale-v2-masks.png"),
		"Sky and sea bind the supplied v2 opening, shade and alpha texture")
	_check(haze.code.contains("uniform sampler2D horizon_pale_masks : filter_linear, repeat_disable;"),
		"The pale mask sampler clamps instead of wrapping around the horizon")
	var amber_image: Image = sky.get_shader_parameter("horizon_strip").get_image()
	var bright_texel := Vector2i(855, 100)
	var amber := amber_image.get_pixelv(bright_texel)
	var mask := Color(1.0, 1.0, 0.0, 1.0)
	if masks != null:
		var mask_image := masks.get_image()
		mask = mask_image.get_pixelv(bright_texel)
		var neutral := Vector2i(1200, 20)
		_check(mask_image.get_size() == amber_image.get_size() and mask.r8 == 255 and mask.a == amber.a
			and mask_image.get_pixelv(neutral) == Color8(0, 255, 0, 76),
			"The painted opening and neutral cloud keep the supplied mask values and alpha")
	else:
		_check(false, "The painted opening and neutral cloud keep the supplied mask values and alpha")
	var closing := true
	var shared := true
	for second in range(-150, int(act.c3) + 31):
		act.seek(second)
		var closure: Variant = sky.get_shader_parameter("horizon_closure")
		closing = closing and closure is float and is_equal_approx(closure, clampf((second + 150.0) / 130.0, 0.0, 1.0))
		for parameter in ["horizon_closure", "horizon_strip_opacity", "horizon_egress_grade",
				"horizon_bank_tint", "horizon_opening_tint", "horizon_exposure", "horizon_shadow"]:
			shared = shared and sky.get_shader_parameter(parameter) == sea.get_shader_parameter(parameter)
	_check(closing, "The same strip closes linearly from C2−150 to −20 and stays closed through egress")
	_check(shared, "The sky and sea share the bank closure, grade, tones and exposure")

	var grades := true
	for sample in [[-1.0, 0.0], [0.0, 0.0], [9.0, 1.0], [act.c3, 1.0], [act.c3 + 2.0, 0.0]]:
		act.seek(sample[0])
		grades = grades and _amber_grade(sky) == sample[1]
	_check(grades, "The opening is pale at C2, settled amber at C2+9, and pale again at C3+2")
	act.seek(act.c3 + 0.2)
	_check(sky.get_shader_parameter("horizon_closure") == 1.0
		and sea.get_shader_parameter("horizon_closure") == 1.0
		and is_equal_approx(_amber_grade(sky), 1.0 - smoothstep(0.0, 2.0, 0.2))
		and _amber_grade(sky) == _amber_grade(sea),
		"Sky and sea bank stay closed during the pale transition at C3+0.2")
	if not grades:
		return

	var smooth := true
	var no_dip := true
	var endpoint_change := true
	for span in [Vector2(-1.0, 9.0), Vector2(act.c3 - 0.2, act.c3 + 2.0)]:
		act.seek(span.x)
		var previous := _horizon_tones(sky, mask, amber)
		var initial_bank := previous[0]
		for frame in range(1, roundi((span.y - span.x) * 60.0) + 1):
			act.seek(span.x + frame / 60.0)
			var tones := _horizon_tones(sky, mask, amber)
			for i in range(2):
				var jump := (tones[i] - previous[i]).abs()
				smooth = smooth and maxf(jump.x, maxf(jump.y, jump.z)) <= 10.0
			if span.x < 0.0:
				no_dip = no_dip and tones[1].x >= previous[1].x - 0.001
				if frame == 120:
					var change := (tones[0] - initial_bank).abs()
					endpoint_change = maxf(change.x, maxf(change.y, change.z)) <= 10.0
			previous = tones
	_check(smooth and endpoint_change, "Bank and opening tones stay within 10 RGB levels per frame around both contacts, including the bank from C2−1 to +1")
	_check(no_dip, "Opening red never dims from C2−1 to +9")


func _amber_grade(material: ShaderMaterial) -> float:
	return maxf(smoothstep(0.0, 1.0, material.get_shader_parameter("horizon_strip_opacity")),
		material.get_shader_parameter("horizon_egress_grade"))


func _horizon_tones(sky: ShaderMaterial, mask: Color, amber: Color) -> Array[Vector3]:
	# Representative bank and bright strip texel, in display RGB. Capture checks use the full boxes.
	var grade := _amber_grade(sky)
	var closure: float = sky.get_shader_parameter("horizon_closure")
	var exposure: float = sky.get_shader_parameter("horizon_exposure")
	var shadow: Vector2 = sky.get_shader_parameter("horizon_shadow")
	var twilight: Vector3 = sky.get_shader_parameter("horizon_twilight")
	var zenith: Vector3 = sky.get_shader_parameter("sky_zenith")
	var horizon: Vector3 = sky.get_shader_parameter("sky_horizon")
	# Sample inside the far bank, using the daylight gradient for the lit air.
	var altitude := 0.03
	var day_air := zenith.lerp(horizon, exp(-altitude * 24.0))
	var shadow_air := twilight.lerp(Vector3(0.0051, 0.0057, 0.00775),
		1.0 - smoothstep(0.018, 0.080, altitude)) * shadow.y
	var air := day_air.lerp(shadow_air, shadow.x) * exposure
	var bank: Vector3 = sky.get_shader_parameter("horizon_bank_tint")
	var opening: Vector3 = sky.get_shader_parameter("horizon_opening_tint")
	bank = air.lerp(bank, closure * (1.0 - grade))
	var behind := Color(bank.x, bank.y, bank.z).linear_to_srgb()
	var pale := (behind * mask.g).lerp(Color(opening.x, opening.y, opening.z), mask.r)
	var composite := behind.lerp(pale, mask.a * (1.0 - grade)).srgb_to_linear()
	var amber_linear := amber.srgb_to_linear()
	opening = Vector3(composite.r, composite.g, composite.b) + (
		Vector3(amber_linear.r, amber_linear.g, amber_linear.b) - bank) * (amber.a * grade)
	var tones: Array[Vector3] = []
	for rgb in [bank, opening]:
		var srgb := Color(rgb.x, rgb.y, rgb.z).linear_to_srgb()
		tones.append(Vector3(srgb.r, srgb.g, srgb.b) * 255.0)
	return tones


func _check_reference() -> void:
	act.seek(act.c3 / 2.0)
	var sun: Vector3 = act.sky_material.get_shader_parameter("sun_direction")
	_check(absf(rad_to_deg(asin(sun.y)) - 44.5) < 0.1, "Sun near 44.5° altitude")
	_check(absf(wrapf(rad_to_deg(atan2(sun.x, -sun.z)), 0.0, 360.0) - 299.1) < 0.1,
		"Sun at WNW bearing")
	var axes: Vector4 = act.sky_material.get_shader_parameter("coronal_axes")
	_check(axes.is_equal_approx(Vector4(deg_to_rad(73.0), deg_to_rad(253.0),
		deg_to_rad(343.0), deg_to_rad(163.0))), "Approved corona axes")
	var prominence: float = act.sky_material.get_shader_parameter("prominence_pa")
	_check(rad_to_deg(prominence) >= 110.0 and rad_to_deg(prominence) <= 115.0,
		"Prominence root at PA 110–115°")
	_check(act.find_child("Filament", true, false) == null, "No lamp")
	var rig := act.get_node_or_null("Stage/PrincipeRig") as Node3D
	_check(rig != null, "The Príncipe rig stands in the act")
	if rig != null:
		_check(rig.find_child("metronome_case", true, false) != null, "Metronome on the rig")
		var tube := rig.find_child("astrograph", true, false) as Node3D
		_check(tube != null, "Breech seat has an astrograph")
		if tube != null:
			var tube_axis := tube.global_basis.x.slide(Vector3.UP)
			var horizontal_sun := Vector3(sun.x, 0.0, sun.z).normalized()
			_check(absf(rad_to_deg(tube_axis.angle_to(horizontal_sun)) - 130.0) < 2.0,
				"Glance reads about 130° to the left of the tube in plan")
			_check(tube_axis.cross(horizontal_sun).y > 0.0, "Sun is left of the tube")
		var wide := act.get_node("Stage/Wide") as Camera3D
		var breech := rig.find_child("wooden_breech", true, false) as Node3D
		var carrier := rig.find_child("plate_carrier", true, false) as Node3D
		_check(breech != null and wide.is_position_in_frustum(breech.global_position), "Breech in wide frame")
		_check(carrier != null and wide.is_position_in_frustum(carrier.global_position), "Carrier in wide frame")
		_check(wide.is_position_in_frustum(wide.global_position + sun * 100.0),
			"Veiled Sun in wide frame")

	_check(act.has_method("plate_star_directions"), "W and X have independent plate fields")
	if act.has_method("plate_star_directions"):
		var plate_w: Dictionary = act.call("plate_star_directions", "W")
		var plate_x: Dictionary = act.call("plate_star_directions", "X")
		_check(plate_w.keys() == [3, 4, 5, 6, 10], "Five measured stars on W")
		_check(plate_x.keys() == [3, 4, 5, 6, 11], "Five measured stars on X")
		var east: Vector3 = act.sky_material.get_shader_parameter("celestial_east")
		var north: Vector3 = act.sky_material.get_shader_parameter("celestial_north")
		var x_star: Vector3 = plate_x[11]
		_check(absf(rad_to_deg(atan2(x_star.dot(east), x_star.dot(sun))) * 60.0 + 91.0) < 0.1,
			"66 Tauri at its measured X offset")
	_check(act.sky_material.get_shader_parameter("stars") == null, "No naked-eye stellar field")

	_check(act.has_method("cloud_conditions"), "Cloud renderers share the weather timeline")
	if act.has_method("cloud_conditions"):
		for state in range(3):
			act.cloud_state = state
			act.seek(act.c3 * 0.5)
			var mid: Vector2 = act.call("cloud_conditions")
			act.seek(act.c3 * 0.95)
			var late: Vector2 = act.call("cloud_conditions")
			_check(late.x > 0.0 and late.x < mid.x and late.y == 0.0,
				"Cloud state %d thins in the last third and retains a veil" % state)
		act.seek(act.c3 + 18.0)
		var after: Vector2 = act.call("cloud_conditions")
		_check(after.y > 0.0, "Clear patch only after C3")


func _check_volumetric_clouds() -> void:
	var world := act.get_node("WorldEnvironment") as WorldEnvironment
	_check(world.compositor != null, "Act 3 mounts the volumetric cloud compositor")
	var sky := act.sky_material.shader.code as String
	_check(not sky.contains("solar_shafts") and not sky.contains("cloud_noise"),
		"Sky shader draws neither painted shafts nor procedural cloud cover")
	if world.compositor == null:
		return
	var clouds: CompositorEffect = world.compositor.compositor_effects[0]
	_check(clouds.get_script().resource_path == "res://addons/SunshineClouds2/SunshineClouds.gd",
		"Act 3 renders the pinned SunshineClouds2 effect")
	_check(clouds.get("accumulation_decay") == 0.0, "Clouds do not reuse temporal history")
	act.seek(act.c3 * 2.0 / 3.0)
	_check(clouds.get("late_thinning") == 0.0, "Local thinning starts in the last third")
	act.seek(act.c3 * 0.95)
	var late_thinning: Variant = clouds.get("late_thinning")
	_check(late_thinning != null and late_thinning > 0.8, "Late seek drives local thinning in the compositor")
	var t: float = act.c3 * 0.85
	var density := PackedFloat32Array()
	for state in range(3):
		act.cloud_state = state
		act.seek(t)
		density.append(clouds.get("clouds_density"))
	_check(density[0] < density[1] and density[1] < density[2],
		"Thinnest, thin and thick have distinct optical densities")
	var position: Vector3 = clouds.get("large_scale_clouds_position")
	act.seek(t - 10.0)
	_check(position != clouds.get("large_scale_clouds_position"), "Deck moves with the act clock")
	act.seek(t)
	_check(position == clouds.get("large_scale_clouds_position"), "Deck returns to the exact seek position")
	act.seek(act.c3)
	_check(clouds.get("late_thinning") == 0.0, "Local thinning ends at third contact")
	_check(clouds.get("point_effector_data")[1].x == 0.0,
		"Moving clear patch does not cut the deck at third contact")
	act.seek(act.c3 + 10.0)
	var first: Vector4 = clouds.get("point_effector_data")[0]
	act.seek(act.c3 + 20.0)
	var next: Vector4 = clouds.get("point_effector_data")[0]
	_check(first != next and first.y == next.y, "Clearing advects at a fixed world altitude after C3")


func _check_corona_rays() -> void:
	var lobes := _synthetic_ray_scores([20.0, 7.0, 0.7], func(angle: float) -> float:
		return cos(4.0 * angle))
	print("Four smooth corona lobes (expect rejection)")
	_check(not _check_rays(lobes), "Four smooth corona lobes must fail the ray gate")

	# A 4-level thin streak yields detail close to the accepted glance.
	var streaks := _synthetic_ray_scores([6.0, 4.0, 1.0], func(angle: float) -> float:
		var offset := wrapf(angle, -PI / 24.0, PI / 24.0) / deg_to_rad(2.25)
		return exp(-0.5 * offset * offset))
	print("Narrow radial streaks (expect acceptance)")
	_check(_check_rays(streaks), "Narrow radial streaks must pass the ray gate")


func _synthetic_ray_scores(amplitudes: Array[float], profile: Callable) -> PackedFloat32Array:
	var centre := Vector2(128.5, 128.5)
	var disc_radius := 30.0
	var scores := PackedFloat32Array()
	for amplitude in amplitudes:
		var annulus := Image.create_empty(256, 256, false, Image.FORMAT_RGBF)
		for y in range(256):
			for x in range(256):
				var offset := Vector2(x + 0.5, y + 0.5) - centre
				if offset.length() >= 1.7 * disc_radius and offset.length() <= 3.9 * disc_radius:
					var luma := (64.0 + amplitude * float(profile.call(offset.angle()))) / 255.0
					annulus.set_pixel(x, y, Color(luma, luma, luma))
		scores.append(_ray_contrast(annulus, centre, disc_radius))
	return scores


func _check_ray_stills(directory: String) -> void:
	act.cloud_state = 1
	for shot in ["wide", "glance", "late-wide"]:
		var filename := "totality-%s.png" % shot
		var frame := Image.load_from_file(directory.path_join(filename))
		if frame == null or frame.get_size() != SIZE:
			_check(false, "Expected a %s capture at %s" % [SIZE, filename])
			continue
		act.seek(act.c3 * (0.91 if shot == "late-wide" else 0.5))
		var camera: Camera3D = act.get_node("Stage/Contact" if shot == "glance" else "Stage/Wide")
		var score := _corona_ray_contrast(camera, frame)
		print("%s fine-ray contrast (8-bit luma RMS): %.3f" % [filename, score])
		_check(score >= MIN_RAY_CONTRAST, "%s must retain visible corona rays" % filename)


func _check_horizon_stills(directory: String, targets: String) -> void:
	for shot in ["wide", "sea"]:
		var frame := Image.load_from_file(directory.path_join("totality-%s.png" % shot))
		var matches := _check_horizon_still(frame, shot, targets)
		_check(matches, "%s still matches the painted strip mock" % shot)
		if not matches:
			continue

		var camera: Camera3D = act.get_node("Stage/Wide" if shot == "wide" else "Stage/SeaGlance")
		var forward := -camera.global_basis.z
		forward.y = 0.0
		var elevation := deg_to_rad(2.6 if shot == "wide" else -3.7)
		var ray := forward.normalized() * cos(elevation) + Vector3.UP * sin(elevation)
		var y := roundi(camera.unproject_position(camera.global_position + 100.0 * ray).y / 2.0) * 2
		if shot == "wide":
			var outside_crop := frame.duplicate() as Image
			outside_crop.set_pixel(192, 836, Color8(240, 110, 50))
			_check(not _check_horizon_still(outside_crop, shot, targets),
				"Amber at 240/255 and 2.69° outside the mock crop must fail the horizon cap")
			frame.set_pixel(SIZE.x / 2, y, Color8(240, 110, 50))
			_check(not _check_horizon_still(frame, shot, targets),
				"Amber at 240/255 and 2.6° elevation must fail the horizon cap")
		else:
			var without_glints := frame.duplicate() as Image
			for x in range(0, SIZE.x, 4):
				for row in range(0, SIZE.y, 2):
					var altitude := camera.project_ray_normal(Vector2(x + 0.5, row + 0.5)).y
					if altitude < -0.013 and altitude >= -0.034:
						without_glints.set_pixel(x, row, Color.BLACK)
			_check(not _check_sea_reflection(camera, without_glints),
				"Removing near-water glints must fail even when distant water stays dark")
			frame.set_pixel(SIZE.x / 2, y, Color8(75, 50, 43))
			_check(not _check_horizon_still(frame, shot, targets),
				"Amber in distant water below the mock crop must fail the reflection check")


func _direct_light() -> float:
	return (act.get_node("Sun") as DirectionalLight3D).light_energy


func _panel_blocks_axis_at_offset(edge_height: float) -> bool:
	var faces := PackedVector3Array([
		Vector3(1.0, edge_height - 0.005, -0.2),
		Vector3(1.0, edge_height + 0.005, -0.2),
		Vector3(1.0, edge_height + 0.005, 0.2),
		Vector3(1.0, edge_height - 0.005, -0.2),
		Vector3(1.0, edge_height + 0.005, 0.2),
		Vector3(1.0, edge_height - 0.005, 0.2),
	])
	for offset in [Vector3.ZERO, Vector3.UP * 0.12, Vector3.DOWN * 0.12,
			Vector3.UP * 0.15, Vector3(0.0, 0.0, 0.12), Vector3(0.0, 0.0, -0.12)]:
		if Geometry3D.ray_intersects_triangle(offset, Vector3.RIGHT, faces[0], faces[1], faces[2]) != null \
				or Geometry3D.ray_intersects_triangle(offset, Vector3.RIGHT, faces[3], faces[4], faces[5]) != null:
			return true
	return false


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		# Keep the red run readable even when a whole sampled band is wrong.
		if failures <= 8:
			printerr("FAIL: " + message)
