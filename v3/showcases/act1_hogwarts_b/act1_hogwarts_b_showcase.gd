extends SceneTree

const ASSETS := "res://v3/showcases/act1_hogwarts_b/assets/"
const SKY := "res://v3/showcases/act1_hogwarts_b/winter_sky.gdshader"
const CAPTURE_SIZE := Vector2i(1920, 1080)
const CAPTURE_NAMES := ["01-nave", "02-orrery", "03-refractor", "04-scholar", "05-oculus"]


static func make_stage() -> TowerStage:
	return TowerStage.new()


func _initialize() -> void:
	_launch.call_deferred()


func _launch() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		root.title = "Cambridge Observatory · Winter 1915"
		root.add_child(make_stage())
		return
	if args.size() != 2 or args[0] != "--capture-dir" or args[1].is_empty():
		printerr("Usage: play.sh [--capture-dir <path>]")
		quit(2)
		return
	await _capture(args[1])


func _capture(directory: String) -> void:
	var path_from_project := directory if directory.is_absolute_path() else "res://" + directory
	var absolute := ProjectSettings.globalize_path(path_from_project)
	var folder := DirAccess.open(absolute)
	for capture_name: String in CAPTURE_NAMES:
		var filename := capture_name + ".png"
		var output := absolute.path_join(filename)
		if FileAccess.file_exists(output) or DirAccess.dir_exists_absolute(output) \
				or (folder != null and folder.is_link(filename)):
			printerr("Capture would overwrite %s. Choose a fresh capture directory." % output)
			quit(1)
			return
	if DisplayServer.get_name() == "headless":
		printerr("A Forward+ display is required for PNG capture.")
		quit(2)
		return
	var error := DirAccess.make_dir_recursive_absolute(absolute)
	if error != OK:
		printerr("Cannot create capture directory %s (%s)" % [absolute, error_string(error)])
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = CAPTURE_SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)
	var stage := make_stage()
	stage.show_controls = false
	viewport.add_child(stage)

	print("CAPTURE staging")
	print("CAPTURE draw expected")
	for preset in range(CAPTURE_NAMES.size()):
		stage.select_preset(preset)
		for frame in range(24):
			await RenderingServer.frame_post_draw
		var path := absolute.path_join(CAPTURE_NAMES[preset] + ".png")
		error = viewport.get_texture().get_image().save_png(path)
		if error != OK:
			printerr("Cannot save %s (%s)" % [path, error_string(error)])
			quit(1)
			return
		if preset == 0:
			print("CAPTURE first frame saved")
		print(path)
	print("CAPTURE done")
	quit()


class TowerStage extends Node3D:
	const TOUR_SECONDS := 7.5
	const SHOTS := [
		["The nave", Vector3(0.30, 2.97, 7.18), Vector3(0.03, 8.79, -1.15), 65.0],
		["The celestial clock", Vector3(-5.64, 6.12, 4.64), Vector3(0.10, 9.24, -0.38), 59.0],
		["The brass refractor", Vector3(6.80, 1.72, 4.52), Vector3(2.32, 4.52, -0.30), 55.0],
		["The scholar’s balcony", Vector3(-6.52, 6.47, 4.54), Vector3(-4.21, 5.45, 4.62), 60.0],
		["The open oculus", Vector3(5.65, 10.38, 4.00), Vector3(0.0, 12.35, -0.73), 70.0],
	]

	var camera := Camera3D.new()
	var rig: Node3D
	var show_controls := true
	var preset := 0
	var spinning := true
	var touring := false
	var shot_time := 0.0
	var caption: Label
	var controls: Label


	func _ready() -> void:
		_add_ambience()
		_add_models()
		_add_lighting()
		_add_snow()
		camera.name = "CinematicCamera"
		camera.near = 0.045
		camera.far = 116.0
		add_child(camera)
		camera.current = true
		if show_controls:
			_add_controls()
		select_preset(0)


	func _add_models() -> void:
		for stem: String in ["tower", "refractor", "scholars_desk", "orrery"]:
			var document := GLTFDocument.new()
			var state := GLTFState.new()
			var path := ASSETS + stem + ".glb"
			var error := document.append_from_file(path, state, GLTFDocument.IMPORT_FLAG_GENERATE_TANGENT_ARRAYS)
			assert(error == OK, "Cannot load %s (%s)" % [path, error_string(error)])
			var model := document.generate_scene(state) as Node3D
			model.name = stem.capitalize().replace(" ", "")
			add_child(model)
			if stem == "orrery":
				rig = model
				rig.position = Vector3(0, 8.79, 0)
				rig.rotation.y = -0.16


	func _add_ambience() -> void:
		var sky_material := ShaderMaterial.new()
		sky_material.shader = load(SKY)
		var sky := Sky.new()
		sky.sky_material = sky_material
		sky.radiance_size = Sky.RADIANCE_SIZE_128

		var env := Environment.new()
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#809bc7")
		env.ambient_light_energy = 0.55
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.20
		env.tonemap_white = 4.5
		env.glow_enabled = true
		env.glow_intensity = 0.47
		env.glow_bloom = 0.07
		env.glow_hdr_threshold = 1.18
		env.ssao_enabled = true
		env.ssao_radius = 1.12
		env.ssao_intensity = 1.16
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.024
		env.volumetric_fog_albedo = Color("#a8bee4")
		env.volumetric_fog_emission = Color("#435575")
		env.volumetric_fog_emission_energy = 0.11
		env.volumetric_fog_anisotropy = 0.48
		env.volumetric_fog_length = 51.0
		env.volumetric_fog_ambient_inject = 0.05
		env.volumetric_fog_sky_affect = 0.16

		var atmosphere := WorldEnvironment.new()
		atmosphere.name = "Atmosphere"
		atmosphere.environment = env
		add_child(atmosphere)


	func _add_lighting() -> void:
		var moon := DirectionalLight3D.new()
		moon.name = "WinterMoon"
		moon.light_color = Color("#b6cdff")
		moon.light_energy = 0.55
		moon.light_volumetric_fog_energy = 0.12
		moon.shadow_enabled = true
		moon.directional_shadow_max_distance = 37.0
		add_child(moon)
		moon.look_at(Vector3(0.49, -0.78, 0.39), Vector3.UP)

		var beams := Node3D.new()
		beams.name = "Moonbeams"
		add_child(beams)
		_shaft(beams, "OculusShaft", Vector3(-1.52, 18.25, -1.32),
			Vector3(3.27, 3.0, 2.54), 12.4, 8.25, 1.60, 31.0)
		_shaft(beams, "OculusEdge", Vector3(0.44, 17.98, -1.43),
			Vector3(-3.0, 3.78, 2.8), 6.0, 5.8, 1.32, 24.0)
		_shaft(beams, "NorthLancet", Vector3(-1.48, 10.52, -8.04),
			Vector3(4.00, 4.24, 2.36), 5.4, 8.3, 1.27, 22.0)
		_shaft(beams, "EastLancet", Vector3(8.01, 10.80, -1.48),
			Vector3(-4.1, 4.6, 4.1), 4.6, 8.0, 1.02, 21.0)

		_lantern("SolarCoreLight", Vector3(0, 8.79, 0), Color("#ffa53c"), 4.4, 7.65)
		_lantern("GreenShadeLamp", Vector3(-5.62, 5.99, 4.77), Color("#ffd69a"), 3.3, 4.83, true)
		_lantern("InstrumentBounce", Vector3(3.14, 3.12, 3.20), Color("#f4b260"), 2.25, 7.78)
		_lantern("LimestoneFill", Vector3(-3.1, 10.6, 3.43), Color("#99bafa"), 1.54, 11.5)
		for bay in [1, 3, 5, 7]:
			var angle: float = bay * TAU / 8.0
			for height in [2.69, 6.76]:
				var position := Vector3(sin(angle) * 7.73, height, cos(angle) * 7.73)
				_lantern("BalconyOil", position, Color("#ffc078"), 1.65, 4.25)


	func _shaft(parent: Node3D, label: String, origin: Vector3, aim: Vector3,
			energy: float, angle: float, scatter: float, reach: float) -> void:
		var beam := SpotLight3D.new()
		beam.name = label
		beam.position = origin
		beam.light_color = Color("#abc8ff")
		beam.light_energy = energy
		beam.light_volumetric_fog_energy = scatter
		beam.spot_range = reach
		beam.spot_angle = angle
		beam.spot_angle_attenuation = 0.58
		beam.spot_attenuation = 0.74
		beam.shadow_enabled = true
		parent.add_child(beam)
		beam.look_at(aim)


	func _lantern(label: String, position: Vector3, color: Color, energy: float, reach: float,
			shadows := false) -> void:
		var lamp := OmniLight3D.new()
		lamp.name = label
		lamp.position = position
		lamp.light_color = color
		lamp.light_energy = energy
		lamp.light_volumetric_fog_energy = 0.37
		lamp.omni_range = reach
		lamp.omni_attenuation = 0.89
		lamp.shadow_enabled = shadows
		add_child(lamp)


	func _add_snow() -> void:
		var exterior := Node3D.new()
		exterior.name = "ExteriorSnow"
		add_child(exterior)

		var snow := StandardMaterial3D.new()
		snow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		snow.albedo_color = Color("#b8d2ff")
		var flake := SphereMesh.new()
		flake.radius = 0.025
		flake.height = 0.042
		flake.radial_segments = 5
		flake.rings = 2
		flake.material = snow

		for bay in range(8):
			var angle := bay * TAU / 8.0
			var emitter := CPUParticles3D.new()
			emitter.name = "LancetSnow%d" % (bay + 1)
			emitter.position = Vector3(sin(angle) * 11.10, 14.05, cos(angle) * 11.10)
			emitter.rotation.y = angle
			emitter.local_coords = true
			emitter.amount = 220
			emitter.lifetime = 7.0
			emitter.preprocess = 7.0
			emitter.fixed_fps = 30
			emitter.visibility_aabb = AABB(Vector3(-7, -15, -3.5), Vector3(14, 20, 7))
			emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			emitter.emission_box_extents = Vector3(5.55, 3.8, 1.77)
			emitter.gravity = Vector3(0.072, -0.35, 0.037)
			emitter.direction = Vector3(0.21, -1.0, 0.10)
			emitter.spread = 20.0
			emitter.initial_velocity_min = 0.12
			emitter.initial_velocity_max = 0.48
			emitter.scale_amount_min = 0.40
			emitter.scale_amount_max = 1.36
			emitter.mesh = flake
			exterior.add_child(emitter)


	func _add_controls() -> void:
		var layer := CanvasLayer.new()
		add_child(layer)
		caption = Label.new()
		caption.add_theme_font_size_override("font_size", 25)
		caption.add_theme_color_override("font_color", Color("#f4dcac"))
		caption.add_theme_color_override("font_outline_color", Color("#171927"))
		caption.add_theme_constant_override("outline_size", 8)
		layer.add_child(caption)
		caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		caption.position = Vector2(32, 20)

		controls = Label.new()
		controls.add_theme_font_size_override("font_size", 16)
		controls.add_theme_color_override("font_color", Color("#e3e1dc"))
		controls.add_theme_color_override("font_outline_color", Color("#171927"))
		controls.add_theme_constant_override("outline_size", 6)
		layer.add_child(controls)
		controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		controls.offset_left = 32
		controls.offset_top = -56
		controls.offset_bottom = -28


	func select_preset(index: int) -> void:
		preset = index
		shot_time = 0.0
		_frame_shot(0.0)
		if show_controls:
			caption.text = "Cambridge Observatory · Winter 1915  /  %s" % SHOTS[preset][0]
			_label_controls()


	func _label_controls() -> void:
		if show_controls:
			controls.text = "1–5  Views     O  Orrery %s     Space  %s tour" % [
				"on" if spinning else "off", "Pause" if touring else "Start"]


	func _frame_shot(progress: float) -> void:
		var location: Vector3 = SHOTS[preset][1]
		var target: Vector3 = SHOTS[preset][2]
		camera.position = location.lerp(target, progress * 0.045)
		camera.look_at(target)
		camera.fov = SHOTS[preset][3] - 1.2 * progress


	func _process(delta: float) -> void:
		if spinning:
			rig.rotation.y = fposmod(rig.rotation.y + delta * 0.142, TAU)
		if touring:
			shot_time += delta
			if shot_time >= TOUR_SECONDS:
				select_preset((preset + 1) % SHOTS.size())
			_frame_shot(shot_time / TOUR_SECONDS)


	func _unhandled_key_input(event: InputEvent) -> void:
		if not event is InputEventKey or not event.pressed or event.echo:
			return
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			touring = false
			select_preset(event.keycode - KEY_1)
		elif event.keycode == KEY_O:
			spinning = not spinning
			_label_controls()
		elif event.keycode == KEY_SPACE:
			touring = not touring
			_label_controls()
		else:
			return
		get_viewport().set_input_as_handled()
