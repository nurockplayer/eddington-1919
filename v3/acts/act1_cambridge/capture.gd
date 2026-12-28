extends SceneTree

const DOME := preload("act1_dome.tscn")
const Settings := preload("res://scripts/settings.gd")
const SIZE := Vector2i(1920, 1080)

var viewport := SubViewport.new()
var output := OS.get_environment("EDD_CAPTURE_DIR")
var receipt: FileAccess
var failed := false


static func receipt_path_for_attempt(attempt_dir: String) -> String:
	return attempt_dir.path_join("index.md")


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	print("CAPTURE staging")
	var receipt_path := receipt_path_for_attempt(output)
	DirAccess.make_dir_recursive_absolute(receipt_path.get_base_dir())
	receipt = FileAccess.open(receipt_path, FileAccess.WRITE)
	if receipt == null:
		printerr("Cannot write capture receipt: ", receipt_path)
		quit(1)
		return
	Settings.load_settings()
	TranslationServer.set_locale(Settings.language)
	receipt.store_line("# Act 1 Cambridge dome")
	receipt.store_line("")
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty():
		receipt.store_line("Commit: `%s`" % arguments[0])
		receipt.store_line("")
	receipt.store_line("Command: `%s`" % OS.get_environment("EDD_CAPTURE_COMMAND"))
	receipt.store_line("")
	receipt.store_line("Godot: `%s`" % OS.get_environment("EDD_CAPTURE_GODOT_COMMAND"))
	receipt.store_line("")
	if arguments.has("receipt-test"):
		await _save("wide-a-moonless-on", "receipt test")
		_finish()
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var container := SubViewportContainer.new()
	root.add_child(container)
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)

	var dome = DOME.instantiate()
	viewport.add_child(dome)
	var animator := dome.get_node("ShutterAnimation") as AnimationPlayer
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.seek(dome.OPEN_SECONDS, true)
	print("CAPTURE draw expected")
	# An UPDATE_ONCE reflection probe renders its cubemap over six frames.
	for frame in 6:
		await RenderingServer.frame_post_draw
	await _save("wide-a-moonless-on", "1918-01-12 20:45 GMT, establishing, open, lamp on")
	if not failed:
		print("CAPTURE first frame saved")
	if arguments.has("brass-finish"):
		await _brass_finish_mask(dome)
		_finish()
		return
	if arguments.has("instrument-metal"):
		(dome.get_node("InstrumentReflections") as ReflectionProbe).hide()
		await _save("wide-a-moonless-before", "Same Frame A with instrument reflections disabled")
		await _placement_masks(dome)
		_finish()
		return
	dome.show_pose("Seat")
	await _save("seat-moonless-on", "January, telescope from the seat, slit open, lamp on")
	dome.show_pose("ArmLength")
	await _save("desk-arm-length", "January, desk and ledger at arm's length, lamp on")
	dome.show_pose("Slit")
	await _save("c-hyades-slit", "January, standing between the trusses, slit on the Hyades, lamp on")
	dome.show_pose("Establishing")
	for second in range(0, dome.OPEN_SECONDS + 1, 2):
		animator.seek(second, true)
		await _save("d-opening-%02ds" % second,
			"January, establishing, lamp on, shutters opening at %d s" % second)
	var adaptation: Tween = dome.dim_lamp()
	adaptation.pause()
	for second in [0, 2, 4, 6]:
		if second > 0:
			adaptation.custom_step(2.0)
		await _save("wide-b-moonless-down-%02ds" % second,
			"1918-01-12 20:45 GMT, establishing, lamp down for %d s, exposure %.3f" %
			[second, dome.environment.tonemap_exposure])
	dome.show_pose("Slit")
	await _save("c-hyades-slit-down-06s", "January, slit on the Hyades, lamp down for 6 s")
	dome.show_pose("ArmLength")
	await _save("desk-arm-length-down-06s", "January, desk and ledger at arm's length, lamp down for 6 s")
	await _placement_masks(dome)
	_finish()


func _finish() -> void:
	receipt.close()
	if not failed:
		print("CAPTURE done")
	quit(int(failed))


func _brass_finish_mask(dome: Node3D) -> void:
	var environment := dome.get("environment") as Environment
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	(dome.get_node("StarField") as MeshInstance3D).hide()
	var scope := dome.get_node("Telescope")
	var masks: Dictionary[Color, StandardMaterial3D] = {}
	for color in [Color.BLACK, Color.BLUE, Color.RED, Color.GREEN, Color.YELLOW, Color.WHITE]:
		var mask := StandardMaterial3D.new()
		mask.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mask.albedo_color = color
		masks[color] = mask
	for part: MeshInstance3D in dome.find_children("*", "MeshInstance3D", true, false):
		part.material_override = null
		for index in part.mesh.get_surface_count():
			var color := Color.BLACK
			if scope.is_ancestor_of(part):
				var scan := part.mesh.surface_get_material(index) as StandardMaterial3D
				if scan.metallic > 0.0:
					color = Color.WHITE
					if part.get_active_material(index) is ShaderMaterial:
						if part.name in [&"Breech, declination arc and slow-motion controls", &"Sliding drawtube and ocular"]:
							color = Color.RED
						elif part.name in [&"Objective control rods and keeps", &"Finder and two adjustable saddles"]:
							color = Color.GREEN
					elif scan.resource_name == "Blued and turned steel" and part.name in [
							&"Split four-foot iron declination cradle", &"Two braced fir prisms and their iron end polygons"]:
						color = Color.YELLOW
				elif scan.resource_name == "Amber varnished fir":
					color = Color.BLUE
			part.set_surface_override_material(index, masks[color])
	await _save("frame-a-metal-mask", "Depth-tested instrument metal: red eye-end brass, green straps, yellow bearing steel, white other metal; blue timber reference")


func _placement_masks(dome: Node3D) -> void:
	var scope := dome.get_node("Telescope")
	var hour := scope.find_child("Hour circle", true, false)
	var lamp := dome.get_node("Desk/Lamp")
	var slot := dome.get_node("Desk/OrrerySlot")
	var environment := dome.get("environment") as Environment
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLUE
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.tonemap_exposure = 1.0
	(dome.get_node("StarField") as MeshInstance3D).hide()
	var meshes := dome.find_children("*", "MeshInstance3D", true, false)
	for part: MeshInstance3D in meshes:
		var mask := StandardMaterial3D.new()
		mask.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mask.cull_mode = BaseMaterial3D.CULL_DISABLED
		mask.albedo_color = Color.BLACK
		if scope.is_ancestor_of(part):
			mask.albedo_color = Color.RED
			if hour.is_ancestor_of(part):
				mask.albedo_color = Color(1.0, 0.5, 0.0)
			elif part.name == "Sliding drawtube and ocular":
				mask.albedo_color = Color.CYAN
			elif part.name == "Cauchoix doublet, cell and dew cap":
				mask.albedo_color = Color.MAGENTA
		elif lamp.is_ancestor_of(part) and part.name != "Lead":
			mask.albedo_color = Color.YELLOW
		elif slot.is_ancestor_of(part):
			mask.albedo_color = Color.WHITE
		elif String(part.name).begins_with("Ledger"):
			mask.albedo_color = Color.GREEN
		part.material_override = mask
	dome.call("show_pose", "Slit")
	await _save("v59-slit-mask", "January, standing slit, blue sky against depth-tested geometry")
	dome.call("show_pose", "Establishing")
	await _save("v59-layout-mask", "January, establishing, depth-tested placement colours")
	for part: MeshInstance3D in meshes:
		part.visible = hour.is_ancestor_of(part)
	await _save("v59-hour-circle-mask", "January, establishing, isolated hour circle")


func _save(label: String, state: String) -> void:
	var path := output.path_join(label + ".png")
	var time: String
	if OS.get_cmdline_user_args().has("receipt-test"):
		time = "receipt test"
	else:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		if image.get_size() != SIZE or image.save_png(path) != OK:
			failed = true
			printerr("Could not save native 1920x1080 still: ", path)
			return
		time = Time.get_datetime_string_from_system(false, true)
	_write_still_receipt(label, path, state, time)


func _write_still_receipt(label: String, path: String, state: String, time: String) -> void:
	receipt.store_line("- [%s](<%s>) — %s, 1920×1080, locale %s, text_scale %s, reduced_motion %s, %s JST" %
		[label, path, state, TranslationServer.get_locale(), Settings.text_scale, Settings.reduced_motion, time])
