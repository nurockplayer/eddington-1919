extends Node3D

const BASE := "res://v3/showcases/act4_darkroom_a/"
const EMULSION := preload("emulsion.gdshader")
const DEVELOPER := preload("developer.gdshader")
const DEVELOP_SECONDS := 8.0
const MIX_RATE := 24000.0
const CAPTURE_SIZE := Vector2i(1920, 1080)
const MODEL_NAMES := ["darkroom", "comparator", "developer_tray", "telegraph"]
const MODEL_POSITIONS := [Vector3.ZERO, Vector3(0.14, 0.94, -1.91),
	Vector3(-2.12, 0.94, -1.91), Vector3(2.07, 0.94, -1.84)]
const VIEWS := [
	["01 · The red room", Vector3(0.53, 1.87, 1.74), Vector3(-0.12, 1.53, -2.22), 53.0],
	["02 · Developer bath", Vector3(-2.75, 1.91, -0.52), Vector3(-2.12, 1.14, -1.91), 32.0],
	["03 · Blink comparator", Vector3(1.00, 1.97, -0.55), Vector3(0.16, 1.44, -1.91), 35.0],
	["04 · Telegraph register", Vector3(2.74, 1.71, -0.49), Vector3(2.11, 1.19, -1.83), 32.0],
	["05 · Drying line", Vector3(-3.06, 1.67, -0.78), Vector3(0.18, 1.99, -2.85), 45.0],
]
const CAPTURE_FILES := ["01-red-room", "02-developed-plate", "03-comparator",
	"04-telegraph", "05-drying-line"]

var camera := Camera3D.new()
var view := 0
var bath: MeshInstance3D
var developing_plate: MeshInstance3D
var stage: MeshInstance3D
var drum: Node3D
var lever: Node3D
var spool: Node3D
var spark: OmniLight3D
var detail := Label.new()

var drum_target := 0.0
var oxford := false
var elapsed := -1.0
var key_down := false
var key_duration := 0.0
var spark_remaining := 0.0
var tape_marks := ""
var tape_feed := 0.0
var ink_marks: Array[MeshInstance3D] = []

var telegraph: Node3D
var discharge: MeshInstance3D
var view_title := Label.new()
var tone: AudioStreamGeneratorPlayback
var tone_phase := 0.0
var tone_level := 0.0
var ink := StandardMaterial3D.new()


func _ready() -> void:
	var models := Node3D.new()
	models.name = "Models"
	add_child(models)
	for i: int in range(MODEL_NAMES.size()):
		var model_name: String = MODEL_NAMES[i]
		var source := BASE + "assets/" + model_name + ".glb"
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		# Load the authored GLB in both desktop and headless runs. The showcase
		# can launch independently of the rest of the game's editor imports.
		var result := document.append_from_file(ProjectSettings.globalize_path(source), state)
		if result != OK:
			push_error("Cannot load %s: %s" % [source, error_string(result)])
			get_tree().quit(1)
			return
		var model := document.generate_scene(state) as Node3D
		model.name = model_name
		model.position = MODEL_POSITIONS[i]
		models.add_child(model)

	var comparator := models.get_node("comparator") as Node3D
	telegraph = models.get_node("telegraph") as Node3D
	drum = comparator.find_child("Micrometer", true, false) as Node3D
	lever = telegraph.find_child("Lever", true, false) as Node3D
	spool = telegraph.find_child("Spool", true, false) as Node3D
	_build_plates(models.get_node("developer_tray") as Node3D, comparator)
	_build_register()
	_light_room()
	_build_interface()
	add_child(camera)
	camera.current = true
	camera.near = 0.055
	_set_view(0)
	_move_camera(1.0)
	if DisplayServer.get_name() != "headless":
		_start_tone()
	var arguments := OS.get_cmdline_user_args()
	var capture_arg := arguments.find("--capture-dir")
	if capture_arg == arguments.size() - 1 and capture_arg != -1:
		_capture_error("--capture-dir needs an output directory")
	elif capture_arg != -1:
		_capture.call_deferred(arguments[capture_arg + 1])
	elif OS.has_environment("EDD_CAPTURE_DIR"):
		_capture.call_deferred(OS.get_environment("EDD_CAPTURE_DIR"))


func _plane(parent: Node3D, position: Vector3, size: Vector2, material: Material) -> MeshInstance3D:
	var surface := PlaneMesh.new()
	surface.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = surface
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


func _build_plates(tray: Node3D, comparator: Node3D) -> void:
	var liquid := ShaderMaterial.new()
	liquid.shader = DEVELOPER
	bath = _plane(tray, Vector3(0, 0.157, 0), Vector2(1.099, 0.783), liquid)
	var latent := ShaderMaterial.new()
	latent.shader = EMULSION
	latent.set_shader_parameter("reveal", 0.0)
	developing_plate = _plane(tray, Vector3(0, 0.452, 0.023), Vector2(0.84, 0.57), latent)
	developing_plate.rotation.x = -0.32

	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#333940")
	glass.roughness = 0.12
	var edge := BoxMesh.new()
	edge.size = Vector3(0.84, 0.012, 0.57)
	var backing := MeshInstance3D.new()
	backing.mesh = edge
	backing.material_override = glass
	backing.position.y = -0.007
	developing_plate.add_child(backing)

	var optical := ShaderMaterial.new()
	optical.shader = EMULSION
	optical.set_shader_parameter("reveal", 1.0)
	optical.set_shader_parameter("backlit", true)
	stage = _plane(comparator, Vector3(0, 0.323, 0.074), Vector2(0.69, 0.46), optical)
	_inscription(comparator, Vector3(0, 0.128, 0.463), "ROÇA SUNDY  •  Nº 04", 0.0010)


func _build_register() -> void:
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("#e2cb9c")
	paper.roughness = 0.75
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.albedo_color = Color("#251517")
	ink.roughness = 0.90
	var guide := SurfaceTool.new()
	guide.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path := PackedVector2Array([Vector2(0.477, -0.153), Vector2(0.361, -0.081),
		Vector2(0.271, 0.009), Vector2(0.255, 0.072), Vector2(0.255, 0.482),
		Vector2(0.237, 0.562), Vector2(0.202, 0.628)])
	for i: int in range(path.size() - 1):
		var a := path[i]
		var b := path[i + 1]
		for point: Vector3 in [Vector3(0.287, a.x, a.y), Vector3(0.287, b.x, b.y),
			Vector3(0.481, a.x, a.y), Vector3(0.481, a.x, a.y),
			Vector3(0.287, b.x, b.y), Vector3(0.481, b.x, b.y)]:
			guide.add_vertex(point)
	guide.generate_normals()
	var ribbon := MeshInstance3D.new()
	ribbon.mesh = guide.commit()
	ribbon.material_override = paper
	telegraph.add_child(ribbon)
	_inscription(telegraph, Vector3(0.37, 0.151, 0.448), "ATLANTIC  •  MORSE", 0.00095)

	spark = _omni(telegraph, Vector3(-0.293, 0.249, 0.19), Color("#72bfff"), 0.0, 0.63, false)
	var lines := ImmediateMesh.new()
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color("#badbff")
	hot.emission_enabled = true
	hot.emission = Color("#aed6ff")
	hot.emission_energy_multiplier = 3.4
	lines.surface_begin(Mesh.PRIMITIVE_LINES, hot)
	for point: Vector3 in [Vector3.ZERO, Vector3(0.015, 0.018, 0.009),
		Vector3(0.015, 0.018, 0.009), Vector3(0.008, 0.026, 0.029),
		Vector3(0.008, 0.026, 0.029), Vector3(0.031, 0.048, 0.041),
		Vector3(0.015, 0.018, 0.009), Vector3(-0.022, 0.029, 0.026)]:
		lines.surface_add_vertex(point)
	lines.surface_end()
	discharge = MeshInstance3D.new()
	discharge.mesh = lines
	discharge.visible = false
	spark.add_child(discharge)


func _inscription(parent: Node3D, position: Vector3, words: String, pixel_size: float) -> void:
	var stamp := Label3D.new()
	stamp.text = words
	stamp.position = position
	stamp.pixel_size = pixel_size
	stamp.font_size = 29
	stamp.outline_size = 0
	stamp.modulate = Color("#382a20")
	parent.add_child(stamp)


func _omni(parent: Node3D, position: Vector3, color: Color, energy: float,
		reach: float, shadows: bool) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = shadows
	parent.add_child(light)
	return light


func _light_room() -> void:
	var world_light := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#130a10")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a294a1")
	environment.ambient_light_energy = 0.25
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.20
	environment.glow_enabled = true
	environment.glow_intensity = 0.36
	environment.glow_bloom = 0.07
	environment.ssao_enabled = true
	environment.ssao_radius = 0.52
	environment.ssao_intensity = 1.60
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.076
	environment.volumetric_fog_albedo = Color("#e17b87")
	environment.volumetric_fog_emission = Color("#2b080f")
	environment.volumetric_fog_emission_energy = 0.19
	environment.volumetric_fog_anisotropy = 0.53
	environment.volumetric_fog_length = 14.0
	world_light.environment = environment
	add_child(world_light)

	# Position the shading sources under their physical diffusers.
	var ruby := _omni(self, Vector3(-1.22, 2.30, -2.05), Color("#ff2847"), 5.9, 6.9, true)
	ruby.light_size = 0.18
	ruby.light_volumetric_fog_energy = 1.3
	var amber := _omni(self, Vector3(3.04, 1.50, -2.45), Color("#ffaf56"), 4.0, 3.0, true)
	amber.light_size = 0.12
	amber.light_volumetric_fog_energy = 0.36
	var stage_light := _omni(self, Vector3(0.09, 1.36, -1.79), Color("#a3ceff"), 0.94, 1.45, false)
	stage_light.light_volumetric_fog_energy = 0.10
	var bounce := _omni(self, Vector3(-2.79, 1.42, -0.68), Color("#e9a7a2"), 1.08, 3.2, false)
	bounce.light_volumetric_fog_energy = 0.06

	var shutter := SpotLight3D.new()
	shutter.position = Vector3(2.06, 2.19, -3.70)
	shutter.light_color = Color("#8ec6f4")
	shutter.light_energy = 7.3
	shutter.light_volumetric_fog_energy = 1.75
	shutter.spot_range = 8.0
	shutter.spot_angle = 36.0
	shutter.shadow_enabled = true
	add_child(shutter)
	shutter.look_at(Vector3(0.22, 1.05, -0.52))


func _build_interface() -> void:
	var overlay := CanvasLayer.new()
	add_child(overlay)
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Baskerville", "Georgia", "Times New Roman"])
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Menlo", "DejaVu Sans Mono", "monospace"])
	var header := VBoxContainer.new()
	header.position = Vector2(46, 38)
	overlay.add_child(header)
	header.add_child(_caption("ACT IV   /   PRÍNCIPE   /   29 MAY–2 JUNE 1919", mono, 14, Color("#dfaaa0")))
	header.add_child(_caption("Roça Sundy", serif, 47, Color("#ffead6")))

	var footer := VBoxContainer.new()
	overlay.add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 47
	footer.offset_right = -47
	footer.offset_top = -107
	footer.offset_bottom = -35
	var line := ColorRect.new()
	line.color = Color("#74544e")
	line.custom_minimum_size.y = 1
	footer.add_child(line)
	var actions := HBoxContainer.new()
	footer.add_child(actions)
	_style_caption(view_title, serif, 27, Color("#ffead6"))
	actions.add_child(view_title)
	var controls := _caption("1–5  Views    D  Develop    B  Blink    Q/E or Arrows  Measure    Space  Key",
		mono, 14, Color("#ebcdb9"))
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	controls.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	actions.add_child(controls)
	_style_caption(detail, mono, 17, Color("#e6beab"))
	footer.add_child(detail)


func _caption(words: String, font: Font, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = words
	_style_caption(label, font, size, tint)
	return label


func _style_caption(label: Label, font: Font, size: int, tint: Color) -> void:
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color("#10080d"))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if event.keycode == KEY_SPACE and not event.echo:
		if event.pressed:
			_press_key()
		elif key_down:
			_release_key()
		return
	if not event.pressed:
		return
	match event.keycode:
		KEY_Q, KEY_LEFT, KEY_DOWN:
			_adjust_drum(-1.0)
		KEY_E, KEY_RIGHT, KEY_UP:
			_adjust_drum(1.0)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			if not event.echo:
				_set_view(event.keycode - KEY_1)
		KEY_D:
			if not event.echo:
				_set_view(1)
				if elapsed < 0.0:
					elapsed = 0.0
		KEY_B:
			if not event.echo:
				_set_view(2)
				oxford = not oxford
				stage.material_override.set_shader_parameter("comparison", oxford)
				_refresh_detail()


func _set_view(index: int) -> void:
	view = index
	view_title.text = VIEWS[view][0]
	_refresh_detail()


func _move_camera(weight: float) -> void:
	var eye: Vector3 = VIEWS[view][1]
	var target: Vector3 = VIEWS[view][2]
	var angle: float = VIEWS[view][3]
	var orientation := Basis.looking_at(target - eye).get_rotation_quaternion()
	camera.position = camera.position.lerp(eye, weight)
	camera.quaternion = camera.quaternion.slerp(orientation, weight)
	camera.fov = lerpf(camera.fov, angle, weight)


func _process(delta: float) -> void:
	_move_camera(1.0 - exp(-8.0 * delta))
	if elapsed >= 0.0:
		_update_development(delta)
	drum.rotation.x = lerpf(drum.rotation.x, drum_target, 1.0 - exp(-13.0 * delta))
	stage.material_override.set_shader_parameter("offset", drum.rotation.x * 0.013)
	_update_key(delta)
	_refresh_detail()


func _update_development(delta: float) -> void:
	elapsed += delta
	var lowering := smoothstep(0.0, 0.78, elapsed)
	developing_plate.position.y = lerpf(0.452, 0.125, lowering)
	developing_plate.rotation.x = lerpf(-0.32, 0.0, lowering)
	bath.material_override.set_shader_parameter("agitation", smoothstep(0.08, 0.60, elapsed) * exp(-elapsed * 0.53))
	developing_plate.material_override.set_shader_parameter("reveal", minf(elapsed / DEVELOP_SECONDS, 1.0))


func _adjust_drum(direction: float) -> void:
	_set_view(2)
	drum_target = clampf(drum_target + direction * 0.21, -2.0, 2.0)


func _press_key() -> void:
	_set_view(3)
	key_down = true
	key_duration = 0.0
	spark_remaining = 0.15
	discharge.visible = true
	spark.light_energy = 1.50


func _release_key() -> void:
	key_down = false
	var dash := key_duration >= 0.21
	tape_marks = (tape_marks + ("-" if dash else ".")).right(29)
	var distance := 0.068 if dash else 0.039
	tape_feed += distance
	spool.rotation.x += distance / 0.131
	for previous: MeshInstance3D in ink_marks.duplicate():
		previous.position.z += distance
		if previous.position.z > 0.49:
			ink_marks.erase(previous)
			previous.queue_free()
	ink_marks.append(_plane(telegraph, Vector3(0.384, 0.256, 0.252),
		Vector2(0.017, 0.044 if dash else 0.015), ink))
	_refresh_detail()


func _update_key(delta: float) -> void:
	if key_down:
		key_duration += delta
	lever.rotation.x = lerpf(lever.rotation.x, 0.16 if key_down else 0.0,
		1.0 - exp(-(38.0 if key_down else 29.0) * delta))
	spark_remaining = maxf(0.0, spark_remaining - delta)
	spark.light_energy = spark_remaining * 10.0
	discharge.visible = spark_remaining > 0.0
	if tone != null:
		for sample: int in range(tone.get_frames_available()):
			tone_level = lerpf(tone_level, 1.0 if key_down else 0.0, 0.025)
			tone_phase = fposmod(tone_phase + TAU * 575.0 / MIX_RATE, TAU)
			var transient := spark_remaining / 0.15
			var wave := sin(tone_phase) * 0.17 + sin(tone_phase * 2.0) * 0.038
			wave += sin(tone_phase * 13.0) * transient * transient * 0.052
			tone.push_frame(Vector2.ONE * wave * tone_level)


func _start_tone() -> void:
	var player := AudioStreamPlayer.new()
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = MIX_RATE
	generator.buffer_length = 0.05
	player.stream = generator
	add_child(player)
	player.play()
	tone = player.get_stream_playback() as AudioStreamGeneratorPlayback


func _refresh_detail() -> void:
	match view:
		0:
			detail.text = "Temporary darkroom · Eclipse expedition"
		1:
			if elapsed < 0.0:
				detail.text = "Glass plate ready · Press D to lower it into the bath"
			elif elapsed < DEVELOP_SECONDS:
				detail.text = "Emulsion developing  %04.1f / 8.0 s" % elapsed
			else:
				detail.text = "Development complete · Corona and Hyades visible"
		2:
			var plate := "JANUARY / OXFORD" if oxford else "29 MAY / PRÍNCIPE"
			detail.text = "%s     %.2f″ ± 0.30″" % [plate, 1.61 + drum.rotation.x * 0.15]
		3:
			detail.text = "OUTGOING TAPE  " + ("Tap for a dot · Hold for a dash" if tape_marks.is_empty() else tape_marks)
		4:
			detail.text = "Safelight · Drying glass plates · Louvered shutters"


func _capture_error(message: String) -> void:
	push_error(message)
	get_tree().quit(1)


func _save_capture(image: Image, path: String) -> Error:
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	var staging := path.get_base_dir().path_join(".act4-" + token)
	var result := DirAccess.make_dir_absolute(staging)
	if result != OK:
		return result
	var staged_png := staging.path_join("frame.png")
	result = image.save_png(staged_png)
	if result == OK:
		# Rename on the same filesystem so an existing link is replaced at its entry.
		result = DirAccess.rename_absolute(staged_png, path)
	if result != OK and FileAccess.file_exists(staged_png):
		DirAccess.remove_absolute(staged_png)
	var cleanup := DirAccess.remove_absolute(staging)
	return result if result != OK else cleanup


func _capture(directory: String) -> void:
	if DisplayServer.get_name() == "headless":
		_capture_error("Act 4 capture needs a desktop rendering driver")
		return
	var result := DirAccess.make_dir_recursive_absolute(directory)
	if result != OK:
		_capture_error("Cannot create capture directory %s: %s" % [directory, error_string(result)])
		return
	print("CAPTURE staging")
	set_process(false)
	set_process_input(false)
	var viewport := SubViewport.new()
	viewport.size = CAPTURE_SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().root.add_child(viewport)
	reparent(viewport)
	camera.current = true
	print("CAPTURE draw expected")
	for index: int in range(VIEWS.size()):
		match index:
			1:
				elapsed = 0.0
				_update_development(DEVELOP_SECONDS)
			3:
				_press_key()
				_update_key(0.10)
				_release_key()
				_press_key()
				_update_key(0.28)
				_release_key()
				_press_key()
				_update_key(0.055)
		_set_view(index)
		_move_camera(1.0)
		# Give Forward+ temporal fog its history after changing the frame.
		for frame: int in range(18):
			await RenderingServer.frame_post_draw
		var path := directory.path_join(CAPTURE_FILES[index] + ".png")
		var image := viewport.get_texture().get_image()
		result = _save_capture(image, path)
		if result != OK:
			_capture_error("Cannot save %s: %s" % [path, error_string(result)])
			return
		if index == 0:
			print("CAPTURE first frame saved")
	print("CAPTURE done")
	get_tree().quit()
