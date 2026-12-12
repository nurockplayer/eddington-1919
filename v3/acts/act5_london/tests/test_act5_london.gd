extends SceneTree

const TITLE := preload("res://v3/director/scenes/title_cosmos.tscn")
const SaveState := preload("res://v3/director/scripts/save_state.gd")
const Capture := preload("../capture.gd")
const HALL := "res://v3/acts/act5_london/scenes/burlington_hall.tscn"
const READINGS := {
	"en": "Your measurement (plate W)  1.57″",
	"ja": "あなたの測定（乾板W）  1.57″",
	"zh_TW": "你的測量（底片 W）  1.57″",
	"ko": "당신의 측정 (건판 W)  1.57″",
}
const PLATE_DATA := preload("res://slice3d/assets/plates/principe_oxford.json")

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_expect(Capture._receipt_state("Slide change at 1 s", "Final seated pose", false)
		== "Slide change at 1 s", "normal-motion capture keeps the intermediate label")
	_expect(Capture._receipt_state("Slide change at 1 s", "Final seated pose", true)
		== "Final seated pose", "reduced-motion capture labels the seated pose as final")
	_expect(Capture._zero_second_state()
		== "Slide change 0 s, blank lantern field with slide in hand",
		"reduced-motion 00s receipt describes the captured wide still")
	_expect(Capture._receipt_state("slide enters carrier at 0.56 s", "Final seated pose", true)
		== "Final seated pose", "reduced-motion close frame is labeled as final")
	var path := "user://act5_london_test_%d.cfg" % OS.get_process_id()
	var director := TITLE.instantiate()
	director.save_path = path
	director.fade_seconds = 0.01
	director.card_seconds = 0.01
	root.add_child(director)
	director.state.unlock_act(4)

	var captions: Array[String] = []
	# First view the board with no reading, then measure Plate W and check all four locales.
	var measured := false
	for locale: String in ["en"] + SaveState.LOCALES:
		director.set_locale(locale)
		director.set_reduced_motion(locale == "en")
		await director.enter_act(4)
		var hall: Node = director.active_scene
		_expect(director.phase == director.Phase.ACT and hall != null and hall.scene_file_path == HALL
			and not director.get_node("%PreviewCard").visible, "director mounts Burlington Hall in " + locale)
		if hall == null:
			break

		var board := hall.get_node("Board/Results") as Label3D
		var action := hall.get_node("HUD/BoardAction") as Button
		var caption := hall.get_node("HUD/Caption") as Label
		var slide := hall.get_node_or_null("SlideRig/Slide") as Node3D
		var glass := hall.get_node("Lantern/FrontGlass") as MeshInstance3D
		var screen := hall.get_node("Projection") as MeshInstance3D
		var projection := screen.material_override as ShaderMaterial
		if not measured or locale != "en":
			_expect(not caption.text.is_empty() and caption.text not in captions, "localized caption in " + locale)
			captions.append(caption.text)
		if locale == "en":
			_test_screen_spill(hall, screen)
			_test_hall_light_positions(hall, screen)
			_expect(director._act_next.disabled and board.text.is_empty(),
				"the board starts blank and Continue waits for the slide on each visit")
			_expect(director.state.journey_completed == measured,
				"the journey starts incomplete and retains completion on the English revisit")
			_expect(slide != null and slide.position.x > 0.08, "the lantern slide starts in the hand")
			var lantern := hall.get_node("Lantern") as Node3D
			_expect(lantern.scene_file_path.ends_with("/projection_lantern.glb"),
				"the foreground lantern is an imported Blender scene")
			var primitives: Array[String] = []
			for part: MeshInstance3D in lantern.find_children("*", "MeshInstance3D", true, false):
				if part.mesh is PrimitiveMesh:
					primitives.append(str(lantern.get_path_to(part)))
			_expect(primitives.is_empty(), "the lantern contains no primitive meshes: %s" % [primitives])
			var louvre := lantern.get_node_or_null("LouvreHousing/Louvre1") as MeshInstance3D
			var arc := lantern.get_node_or_null("LouvreHousing/Arc") as MeshInstance3D
			_expect(louvre != null and arc != null and absf(louvre.rotation.x) > 0.15
				and louvre.position.z - arc.position.z > 0.03
				and not (louvre.get_active_material(0) as StandardMaterial3D).emission_enabled
				and (arc.get_active_material(0) as StandardMaterial3D).emission_enabled,
				"the warm arc is recessed behind angled, unlit metal louvres")
			_expect(lantern.position.is_equal_approx(Vector3(-0.065, 1.386, 5.39))
				and (-lantern.global_basis.z).is_equal_approx(
					(screen.global_position - lantern.global_position).normalized()),
				"the foreground lantern keeps its position and optical axis toward the screen")
			_expect(is_zero_approx(glass.get_aabb().position.z)
				and glass.position.is_equal_approx(Vector3(0, 0, -0.313)),
				"the front glass stays at the lantern aperture")
		_expect(root.gui_get_focus_owner() == action, "board is ready for keyboard input")
		_expect(is_zero_approx(projection.get_shader_parameter("projection")),
			"the lit screen shows only the blank field with the slide in hand")
		_press_accept()
		if locale != "en":
			var change: Tween = hall.slide_change
			change.pause()
			change.custom_step(1.0)
			_expect(slide.position.x > 0.0 and director._act_next.disabled
				and root.gui_get_focus_owner() != director._act_next
				and is_zero_approx(projection.get_shader_parameter("projection")),
				"the screen stays blank and Continue stays locked as the slide moves")
			change.custom_step(0.71)
			_expect(is_zero_approx(slide.position.x)
				and is_equal_approx(projection.get_shader_parameter("projection"), 1.0),
				"the plate appears as the slide seats")
			change.custom_step(1.13)
			_expect(hall._hand.visible and director._act_next.disabled
				and root.gui_get_focus_owner() != director._act_next,
				"Continue stays disabled and unfocused through the slide change")
			change.custom_step(0.02)
			_expect(not hall._hand.visible, "the hand has finished withdrawing")
		if locale == "en":
			_expect(not hall.has_node("ProjectionBeam"), "no projection beam is drawn after the slide seats")
			_expect(hall.slide_change == null and slide != null and is_zero_approx(slide.position.x) and screen != null
				and is_equal_approx(screen.material_override.get_shader_parameter("projection"), 1.0),
				"reduced motion seats the slide and restores the projection immediately")
			var negative: Texture2D = projection.get_shader_parameter("negative")
			_test_plate_picture(negative.get_image())
		_expect("0.87″" in board.text and "1.75″" in board.text
			and "1.98″ ± 0.12″" in board.text and "1.61″ ± 0.30″" in board.text,
			"board displays the published predictions and measurements")
		_expect(("1.57″" in board.text) == measured, "board includes the Act 4 reading when saved")
		var previous_scale := GameSettings.text_scale
		var camera := hall.get_node("Seat") as Camera3D
		var barrel := hall.get_node("Lantern/Lacquered objective and draw tube") as MeshInstance3D
		var optics_right := 0.0
		for optics: MeshInstance3D in [glass, barrel]:
			for corner in 8:
				optics_right = maxf(optics_right, camera.unproject_position(
					optics.to_global(optics.get_aabb().get_endpoint(corner))).x)
		for text_scale in [1.0, GameSettings.TEXT_SCALES.back()]:
			GameSettings.text_scale = text_scale
			GameSettings.refresh_fonts(self)
			await process_frame
			var viewport := root.get_visible_rect()
			var result_rect := caption.get_global_rect()
			_expect(result_rect.position.x >= viewport.size.x * 0.36
				and viewport.encloses(result_rect)
				and caption.get_visible_line_count() == caption.get_line_count(),
				"%s result clears the optics and fits at text scale %.2f" % [locale, text_scale])
			_expect(optics_right < result_rect.position.x,
				"%s caption starts beyond the glass and barrel at text scale %.2f" % [locale, text_scale])
		GameSettings.text_scale = previous_scale
		GameSettings.refresh_fonts(self)
		if measured:
			var reading: String = READINGS[locale]
			_expect(reading in board.text, "board names plate W in " + locale)
			for forbidden: String in ["Act 4", "第4幕", "第四幕", "4막"]:
				_expect(forbidden not in board.text, "result card omits %s in %s" % [forbidden, locale])
			_expect(hall._results.get_aabb().size.x * 1.2 < 8.0,
				"result card reading fits board at text_scale 1.0 and 1.2 in " + locale)
		_expect(not director._act_next.disabled and SaveState.new(path).journey_completed
			and root.gui_get_focus_owner() == director._act_next
			and director.state.unlocked_act == 4, "board saves journey completion and enables Continue")
		_press_accept()
		while director.phase == director.Phase.INTERLUDE:
			await process_frame
		_expect(director.phase == director.Phase.TITLE and director.active_scene == null,
			"Continue returns the completed journey to the title")
		if not measured:
			await _measure_plate_w(director)
			measured = true

	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path.get_basename() + "_progress.cfg")
	print("Act 5 London: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _measure_plate_w(director: Node) -> void:
	await director.enter_act(3)
	for seconds: float in [0.6, 1.4, 0.9]: # Pick up, seat, and look through the eyepiece.
		_press_key(KEY_TAB)
		_press_key(KEY_ENTER)
		await create_timer(seconds).timeout
	for division in 8:
		_press_key(KEY_RIGHT)
	_press_key(KEY_TAB)
	_press_key(KEY_ENTER)
	for division in 15:
		_press_key(KEY_LEFT)
	await director.show_title()


func _press_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _test_hall_light_positions(hall: Node, screen: MeshInstance3D) -> void:
	var lantern := hall.get_node("Lantern") as Node3D
	var housing := lantern.get_node("LouvreHousing") as Node3D
	# Local bounds of the vent cowl and sill in the model.
	var housing_bounds := AABB(Vector3(-0.089, -0.04, -0.072), Vector3(0.178, 0.08, 0.128))
	var screen_half_size := (screen.mesh as QuadMesh).size * 0.5
	var outside: Array[String] = []
	var screen_lights := 0
	for light: Light3D in hall.find_children("*", "Light3D", true, false):
		var offset := screen.to_local(light.global_position)
		var at_screen := absf(offset.x) <= screen_half_size.x and absf(offset.y) <= screen_half_size.y \
			and offset.z >= 0.0 and offset.z <= 0.5
		var in_housing := lantern.is_ancestor_of(light) \
			and housing_bounds.has_point(housing.to_local(light.global_position))
		if not lantern.is_ancestor_of(light) and at_screen:
			screen_lights += 1
		elif not in_housing:
			outside.append("%s at %s" % [hall.get_path_to(light), light.global_position])
	_expect(outside.is_empty(), "hall lights stand at the screen or in the lamp house: %s" % [outside])
	_expect(screen_lights == 3, "the three screen lights are the only lights outside the lantern")


func _test_screen_spill(hall: Node, screen: MeshInstance3D) -> void:
	var audience := hall.get_node("Audience")
	var seats := {}
	var nearest_rows: Array[Vector3] = []
	for figure: Dictionary in audience.figures:
		if figure.has("seat") and figure.has("variant"):
			seats[figure.seat] = figure.variant
		if figure.row <= 3:
			nearest_rows.append(figure.rim)
	var different: bool = seats.size() == audience.figures.size()
	for seat: Vector2i in seats:
		for offset in [Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
			different = different and seats.get(seat + offset) != seats[seat]
	_expect(different, "neighboring audience seats have different appearance variants")

	var spill := hall.get_node_or_null("ScreenSpill") as OmniLight3D
	var reaches_rows := spill != null and spill.light_energy > 0.0 and not nearest_rows.is_empty()
	if spill != null:
		var offset := spill.global_position - screen.global_position
		reaches_rows = reaches_rows and spill.light_color.b > spill.light_color.r and spill.omni_attenuation > 0.0 \
			and absf(offset.x) <= screen.mesh.size.x / 2.0 \
			and absf(offset.y) <= screen.mesh.size.y / 2.0 and offset.z > 0.0 and offset.z < 0.5
		for head: Vector3 in nearest_rows:
			reaches_rows = reaches_rows and spill.global_position.distance_to(head) < spill.omni_range
		for batch: MultiMeshInstance3D in audience.get_children():
			reaches_rows = reaches_rows and (batch.layers & spill.light_cull_mask) != 0
	_expect(reaches_rows, "cool spill from the screen reaches audience rows 1–3")

	var fittings := hall.get_node_or_null("CeilingFittings")
	var cast_no_shadows := fittings != null and fittings.get_child_count() == 16
	if fittings != null:
		for part: MeshInstance3D in fittings.get_children():
			cast_no_shadows = cast_no_shadows and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_expect(cast_no_shadows, "unlit ceiling fittings cast no spot-shaped shadows")


func _test_plate_picture(image: Image) -> void:
	var calibration: Dictionary = PLATE_DATA.data.calibration
	var scale := image.get_width() / float(calibration.plate_span_px)
	var center := Vector2(calibration.solar_center_px[0], calibration.solar_center_px[1]) * scale
	var radius := float(calibration.solar_radius_px) * scale
	var field_dark := _patch_level(image, center + Vector2.RIGHT * radius * 2.65)
	var field_light := _patch_level(image, center + Vector2.ONE * radius * 4.2)
	_expect(field_light - field_dark >= 14.0 and field_light - field_dark <= 28.0,
		"the negative's encoded field gradually lightens away from the corona")
	var grain := 0.0
	for y in range(24):
		for x in range(24):
			var p := Vector2i(40 + x, 40 + y)
			grain += absf(image.get_pixelv(p).r - image.get_pixelv(p + Vector2i(3, 0)).r)
	_expect(grain * 255.0 / (24 * 24) >= 0.6, "the clear field contains fine grain")

	var deepest := INF
	var lightest := -INF
	var strongest := 0.0
	var outer_difference := 0.0
	for i in range(32):
		var ray := Vector2.from_angle(TAU * i / 32.0) * radius
		var inner := _patch_level(image, center + ray * 1.07)
		var middle := _patch_level(image, center + ray * 1.58)
		deepest = minf(deepest, middle)
		lightest = maxf(lightest, middle)
		strongest = maxf(strongest, field_dark - inner)
		outer_difference = maxf(outer_difference, absf(_patch_level(image, center + ray * 2.5)
			- _patch_level(image, center + ray * 2.65)))
	_expect(strongest >= 100.0 and strongest <= 145.0,
		"the encoded corona is deepest at the lunar limb (%.1f levels)" % strongest)
	_expect(lightest - deepest >= 18.0 and outer_difference <= 6.0,
		"the corona has uneven streamers and falls into the field by 2.5 disc radii")
	var outer_field: Array[float] = []
	for i in range(120):
		var ray := Vector2.from_angle(TAU * i / 120.0) * radius
		outer_field.append(_patch_level(image, center + ray * 3.05))
	var sorted_field := outer_field.duplicate()
	sorted_field.sort()
	var field_level: float = sorted_field[60]
	var streamer_count := 0
	for i in range(outer_field.size()):
		if field_level - outer_field[i] >= 4.0 and field_level - outer_field[i - 1] < 4.0:
			streamer_count += 1
	_expect(streamer_count >= 2 and streamer_count <= 3,
		"two or three streamers pass three disc radii (%d at 3.05R)" % streamer_count)
	for direction: float in [-2.68, -2.01, 0.59]:
		var tail := 0.0
		for offset: float in [-0.06, -0.03, 0.0, 0.03, 0.06]:
			var ray := Vector2.from_angle(direction + offset) * radius * 4.0
			var field_ray := ray.rotated(0.32)
			tail += _patch_level(image, center + field_ray) - _patch_level(image, center + ray)
		_expect(absf(tail / 5.0) <= 3.0, "the streamer at %.2f rad fades by four disc radii" % direction)
	for xy: Array in PLATE_DATA.data.eclipse_centroids_px:
		var star := Vector2(xy[0], xy[1]) * scale
		_expect(_patch_level(image, star + Vector2(4.0 * scale, 0.0)) - _patch_level(image, star) > 35.0,
			"the projected negative registers a star at plate coordinates %s" % [xy])


func _patch_level(image: Image, center: Vector2) -> float:
	var sum := 0.0
	for y in range(-2, 3):
		for x in range(-2, 3):
			sum += image.get_pixelv(Vector2i(center) + Vector2i(x, y)).r
	return sum * 255.0 / 25.0


func _press_accept() -> void:
	var event := InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + description)
