extends Node3D

const MODELS := [
	preload("assets/cellar.glb"), preload("assets/inspection_rack.glb"),
	preload("assets/blink_comparator.glb"), preload("assets/telegraph.glb"),
]
const VENT_SHADER := preload("storm_vent.gdshader")
const BED_SHADER := preload("comparator.gdshader")
const Hud := preload("darkroom_hud.gd")
const PRESETS := ["1   CELLAR", "2   INSPECTION RACK", "3   PLATE CLOSE-UP", "4   BLINK COMPARATOR", "5   TELEGRAPH"]
const CAPTURE_NAMES := ["01-cellar", "02-inspection-rack", "03-hyades-plate", "04-comparator", "05-telegraph"]
const MIX_RATE := 22050.0

var selected_plate := 14
var plate_nodes: Array[Node3D] = []
var highlight := Node3D.new()
var camera := Camera3D.new()
var camera_preset := 0
var blink_on := false
var blink_reference := false
var blink_surface: MeshInstance3D
var key_down := false
var key_audio := AudioStreamPlayer.new()
var lever: Node3D

var _hud := Hud.new()
var _sky: ShaderMaterial
var _bed: ShaderMaterial
var _storm: SpotLight3D
var _angle_light: SpotLight3D
var _ruby: OmniLight3D
var _sound: AudioStreamGeneratorPlayback
var _clock := 0.0
var _blink_time := 0.0
var _phase := 0.0
var _tone := 0.0
var _contact := 0.0
var _contact_phase := 0.0
var _contact_step := 0.0
var _camera_position := Vector3.ZERO
var _camera_target := Vector3.ZERO
var _camera_fov := 40.0
var _capture := false


func _ready() -> void:
	for model: PackedScene in MODELS:
		add_child(model.instantiate())
	for plate in range(1, 17):
		plate_nodes.append(find_child("Negative_%02d" % plate, true, false) as Node3D)
	lever = find_child("MorseLever", true, false) as Node3D
	_make_lighting()
	_make_highlight()
	_make_comparator()
	_make_telegraph()
	add_child(camera)
	camera.current = true
	camera.near = 0.04
	camera.far = 30.0
	add_child(_hud)
	_select_plate(selected_plate)
	set_camera_preset(0, true)

	var args := OS.get_cmdline_user_args()
	var index := args.find("--capture-dir")
	if index >= 0:
		if index + 1 == args.size():
			push_error("--capture-dir requires a destination and a Forward+ window")
			get_tree().quit(1)
			return
		_capture_views.call_deferred(args[index + 1])


func _exit_tree() -> void:
	key_audio.stop()
	_sound = null


func _make_lighting() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.010, 0.018)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8e7c98")
	env.ambient_light_energy = 0.23
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = 0.46
	env.glow_strength = 0.78
	env.glow_bloom = 0.08
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color("#9596a0")
	env.volumetric_fog_length = 21.0
	world.environment = env
	add_child(world)

	_sky = ShaderMaterial.new()
	_sky.shader = VENT_SHADER
	_quad(Vector2(1.83, 1.19), Vector3(3.71, 3.49, -4.62), _sky)
	_storm = _spot(Vector3(3.72, 3.59, -4.69), Vector3(1.02, 0.55, 0.53), Color("#71acff"),
		1.1, 9.0, 32.0)
	_storm.light_volumetric_fog_energy = 2.7
	_angle_light = _spot(Vector3(3.65, 3.47, -3.97), Vector3(0.9, 1.5, -1.6), Color("#6f9cff"),
		0.25, 5.8, 49.0)
	_angle_light.light_volumetric_fog_energy = 0.55

	_ruby = _omni(Vector3(-3.71, 1.64, -1.94), Color("#ff291f"), 3.2, 6.0)
	_ruby.light_volumetric_fog_energy = 0.82
	_spot(Vector3(-4.42, 3.5, 0.28), Vector3(-3.25, 1.41, -2.57), Color("#f85b35"),
		2.7, 8.0, 45.0)
	_omni(Vector3(-3.19, 2.77, -3.04), Color("#ffb96f"), 0.82, 3.5)
	_omni(Vector3(0.68, 2.61, -3.02), Color("#ffe2af"), 1.14, 4.1)
	_spot(Vector3(0.70, 3.74, 0.24), Vector3(1.80, 1.31, -1.67), Color("#ffb978"),
		3.25, 6.1, 36.0)
	_spot(Vector3(-1.39, 3.07, -0.15), Vector3(-1.92, 1.07, -1.66), Color("#ffc294"),
		1.64, 5.0, 39.0)


func _omni(at: Vector3, color: Color, energy: float, radius: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = radius
	lamp.omni_attenuation = 0.90
	add_child(lamp)
	return lamp


func _spot(at: Vector3, toward: Vector3, color: Color, energy: float, radius: float,
		cone: float) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.spot_range = radius
	lamp.spot_angle = cone
	lamp.spot_attenuation = 0.72
	lamp.shadow_enabled = true
	add_child(lamp)
	lamp.look_at(toward)
	return lamp


func _quad(dimensions: Vector2, at: Vector3, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = dimensions
	item.mesh = plane
	item.material_override = material
	item.position = at
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item


func _make_highlight() -> void:
	add_child(highlight)
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color("#ffd180")
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for horizontal: bool in [true, false]:
				var item := MeshInstance3D.new()
				var edge := BoxMesh.new()
				edge.size = Vector3(0.105, 0.012, 0.007) if horizontal else Vector3(0.012, 0.105, 0.007)
				item.mesh = edge
				item.position = Vector3(x * (0.315 if horizontal else 0.363),
					y * (0.443 if horizontal else 0.396), 0.0)
				item.material_override = gold
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				highlight.add_child(item)


func _make_comparator() -> void:
	_bed = ShaderMaterial.new()
	_bed.shader = BED_SHADER
	blink_surface = _quad(Vector2(0.71, 0.45), Vector3(1.83, 1.395, -1.61), _bed)
	blink_surface.rotation.x = -PI / 2
	blink_surface.hide()


func _make_telegraph() -> void:
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = MIX_RATE
	generator.buffer_length = 0.065
	key_audio.stream = generator
	add_child(key_audio)
	key_audio.play()
	_sound = key_audio.get_stream_playback() as AudioStreamGeneratorPlayback


func is_usable(plate: int) -> bool:
	return plate == 14 or plate == 15


func plate_center(plate: int) -> Vector3:
	return to_local(plate_nodes[plate - 1].global_position) + Vector3(0.0, 0.0, 0.051)


func _select_plate(plate: int) -> void:
	selected_plate = wrapi(plate, 1, 17)
	highlight.position = plate_center(selected_plate)
	if camera_preset == 2:
		set_camera_preset(2)
	_update_hud()


func set_camera_preset(index: int, snap := false) -> void:
	camera_preset = index
	match index:
		0:
			_camera_position = Vector3(2.02, 2.34, 5.30)
			_camera_target = Vector3(-0.32, 2.64, -3.16)
			_camera_fov = 39.0
		1:
			_camera_position = Vector3(-0.99, 2.87, 2.75)
			_camera_target = Vector3(-1.30, 2.82, -3.47)
			_camera_fov = 39.0
		2:
			var plate := plate_center(selected_plate)
			_camera_position = plate + Vector3(0.18, 0.07, 1.65)
			_camera_target = plate + Vector3(-0.02, -0.065, 0.0)
			_camera_fov = 40.0
		3:
			_camera_position = Vector3(3.53, 2.82, 0.02)
			_camera_target = Vector3(1.79, 1.53, -1.74)
			_camera_fov = 36.0
		4:
			_camera_position = Vector3(-1.00, 2.73, 0.22)
			_camera_target = Vector3(-2.00, 1.22, -1.74)
			_camera_fov = 36.0
	if snap:
		_move_camera(1.0)
	_update_hud()


func _move_camera(weight: float) -> void:
	camera.position = camera.position.lerp(_camera_position, weight)
	var view := camera.transform.looking_at(_camera_target)
	camera.basis = camera.basis.slerp(view.basis, weight)
	camera.fov = lerpf(camera.fov, _camera_fov, weight)


func _set_blink(enabled: bool) -> void:
	blink_on = enabled
	blink_surface.visible = enabled
	_blink_time = 0.0
	blink_reference = false
	_bed.set_shader_parameter("reference", false)
	_update_hud()


func _set_key(pressed: bool) -> void:
	key_down = pressed
	lever.rotation.x = 0.15 if pressed else 0.0
	_contact = 0.32 if pressed else 0.23
	_contact_phase = 0.0
	_contact_step = TAU * (1040.0 if pressed else 730.0) / MIX_RATE
	_update_hud()


func generate_morse_frames(count: int) -> PackedVector2Array:
	var frames := PackedVector2Array()
	frames.resize(count)
	var target := 0.12 if key_down else 0.0
	for i in range(count):
		_phase = fmod(_phase + TAU * 535.0 / MIX_RATE, TAU)
		_tone = lerpf(_tone, target, 0.014)
		_contact_phase += _contact_step
		_contact *= 0.992
		var sample := _tone * (sin(_phase) + 0.10 * sin(3.0 * _phase))
		sample += _contact * (sin(_contact_phase) + 0.26 * sin(1.59 * _contact_phase))
		frames[i] = Vector2(sample, sample)
	return frames


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.echo or _capture:
		return
	if key.keycode == KEY_SPACE:
		_set_key(key.pressed)
	elif key.pressed:
		match key.keycode:
			KEY_LEFT:
				_select_plate(selected_plate - 1)
			KEY_RIGHT, KEY_P:
				_select_plate(selected_plate + 1)
			KEY_B:
				_set_blink(not blink_on)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				set_camera_preset(key.keycode - KEY_1)
			KEY_ESCAPE:
				get_tree().quit()


func _process(delta: float) -> void:
	if not _capture:
		_clock += delta
		_move_camera(1.0 - exp(-delta * 9.0))
		var strike := fposmod(_clock + 3.8, 9.7)
		var flash := exp(-pow((strike - 0.10) / 0.10, 2.0))
		flash += 0.52 * exp(-pow((strike - 0.40) / 0.16, 2.0))
		_set_storm(flash)
		if blink_on:
			_blink_time += delta
			var reference := fmod(_blink_time, 1.28) >= 0.64
			if reference != blink_reference:
				blink_reference = reference
				_bed.set_shader_parameter("reference", reference)
				_update_hud()
	var count := _sound.get_frames_available()
	if count > 0:
		_sound.push_buffer(generate_morse_frames(count))


func _set_storm(flash: float) -> void:
	_sky.set_shader_parameter("clock", _clock)
	_sky.set_shader_parameter("flash", flash)
	_storm.light_energy = 1.0 + flash * 7.3
	_angle_light.light_energy = 0.20 + flash * 2.0
	_ruby.light_energy = 3.2 + 0.16 * sin(_clock * 2.7)


func _update_hud() -> void:
	_hud.update_readout(selected_plate, is_usable(selected_plate), PRESETS[camera_preset],
		blink_on, blink_reference, key_down)


func _capture_views(directory: String) -> void:
	_capture = true
	var path := ProjectSettings.globalize_path(directory)
	if not path.is_absolute_path():
		path = ProjectSettings.globalize_path("res://").path_join(path)
	var folder := DirAccess.open(path)
	for capture_name: String in CAPTURE_NAMES:
		var filename := capture_name + ".png"
		var output := path.path_join(filename)
		if FileAccess.file_exists(output) or DirAccess.dir_exists_absolute(output) \
				or (folder != null and folder.is_link(filename)):
			printerr("Capture would overwrite %s. Choose a fresh capture directory." % output)
			get_tree().quit(1)
			return
	if DisplayServer.get_name() == "headless":
		push_error("PNG capture requires a windowed Forward+ renderer.")
		get_tree().quit(1)
		return
	var error := DirAccess.make_dir_recursive_absolute(path)
	if error != OK:
		push_error("Could not create capture directory %s: %s" % [path, error_string(error)])
		get_tree().quit(1)
		return

	var window := get_window()
	print("CAPTURE staging ", path)
	window.content_scale_size = Vector2i(1920, 1080)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	print("CAPTURE draw expected")
	for index in range(PRESETS.size()):
		_set_blink(index == 3)
		set_camera_preset(index, true)
		_clock = 5.9 + index
		_set_storm(0.92 if index == 0 else 0.21)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := window.get_texture().get_image()
		var file := path.path_join(CAPTURE_NAMES[index] + ".png")
		error = image.save_png(file)
		if error != OK or image.get_size() != Vector2i(1920, 1080):
			push_error("Capture %s returned %s at %s" % [file, error_string(error), image.get_size()])
			get_tree().quit(1)
			return
		if index == 0:
			print("CAPTURE first frame saved")
		print("Saved ", file)
	print("CAPTURE done")
	get_tree().quit()
