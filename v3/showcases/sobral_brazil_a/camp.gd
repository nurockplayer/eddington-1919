extends Node3D

const ECLIPSE := preload("shaders/eclipse.gdshader")
const BANDS := preload("shaders/shadow_bands.gdshader")
const OPTICS := preload("shaders/eyepiece.gdshader")
const SEQUENCE_SECONDS := 45.0
const SUN := Vector3(-0.27, 0.42, -0.87)
const IVORY := Color("#faead2")
const GOLD := Color("#eac388")
const SOFT := Color("#dbcbb4")
const DAY_AMBIENT := Color("#f6c99b")
const NIGHT_AMBIENT := Color("#838fc6")
const PRESETS := [
	["Golden morning", Vector3(8.1, 2.6, 11.8), Vector3(-0.56, 2.29, -1.65), 54.0, 0.0],
	["The Cortie refractor", Vector3(0.30, 1.82, 5.88), Vector3(-2.40, 2.98, -0.55), 52.0, 0.61],
	["Shadow bands", Vector3(6.4, 2.05, 3.1), Vector3(4.65, 2.54, -6.28), 50.0, 0.89],
	["Totality", Vector3(3.4, 1.26, 10.1), Vector3(-0.45, 4.25, -2.0), 50.0, 1.0],
	["Two instruments", Vector3(-0.85, 1.12, 5.55), Vector3(0.45, 2.67, -1.94), 58.0, 1.0],
]
const SHARP := 0
const WARPED := 1

var preset := 0
var elapsed := 0.0
var playing := false

var camera: Camera3D
var environment: Environment
var key_light: DirectionalLight3D
var bounce: DirectionalLight3D
var sky_material: ShaderMaterial
var band_material: ShaderMaterial
var optics_material: ShaderMaterial
var eyepiece: ColorRect
var camp_titles: Control
var lens_titles: Control
var phase_title: Label
var observation: Label
var lens_title: Label
var lens_value: Label
var lens_note: Label
var progress: ColorRect
var lens := SHARP
var serif: SystemFont

func _ready() -> void:
	for asset: Array in [["courtyard", "Courtyard"], ["cortie_4in", "Cortie"], ["astrograph_13in", "Astrograph"]]:
		if not _add_asset(asset[0], asset[1]):
			return
	_bind_plaster($Courtyard)
	_setup_environment()
	_setup_overlay()
	camera = Camera3D.new()
	camera.current = true
	camera.near = 0.06
	camera.far = 126.0
	add_child(camera)
	select_preset(0)


func _add_asset(filename: String, scene_name: String) -> Node3D:
	var path := "res://v3/showcases/sobral_brazil_a/assets/" + filename + ".glb"
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	var error := document.append_from_file(path, state)
	if error != OK:
		push_error("Sobral could not load %s (%s)" % [path, error_string(error)])
		get_tree().quit(1)
		return null
	var model := document.generate_scene(state) as Node3D
	model.name = scene_name
	add_child(model)
	return model


func _bind_plaster(courtyard: Node3D) -> void:
	band_material = ShaderMaterial.new()
	band_material.shader = BANDS
	var first: MeshInstance3D = courtyard.get_node("Limewash")
	var limewash := first.mesh.surface_get_material(0) as BaseMaterial3D
	band_material.set_shader_parameter("limewash_color", limewash.albedo_texture)
	band_material.set_shader_parameter("limewash_normal", limewash.normal_texture)
	band_material.set_shader_parameter("limewash_roughness", limewash.roughness_texture)
	for mesh: MeshInstance3D in courtyard.find_children("Limewash*", "MeshInstance3D", true, false):
		mesh.set_surface_override_material(0, band_material)


func _setup_environment() -> void:
	sky_material = ShaderMaterial.new()
	sky_material.shader = ECLIPSE
	sky_material.set_shader_parameter("sun_direction", SUN)
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.sky_material = sky_material

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.1
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = 0.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.32
	environment.glow_bloom = 0.055
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	key_light = DirectionalLight3D.new()
	key_light.shadow_enabled = true
	key_light.directional_shadow_max_distance = 38.0
	key_light.shadow_bias = 0.045
	add_child(key_light)
	key_light.look_at_from_position(SUN * 20.0, Vector3.ZERO)
	bounce = DirectionalLight3D.new()
	add_child(bounce)
	bounce.look_at_from_position(Vector3(4, 7, 9), Vector3.ZERO)


func _setup_overlay() -> void:
	serif = SystemFont.new()
	serif.font_names = PackedStringArray(["Baskerville", "Georgia", "Times New Roman"])
	var overlay := CanvasLayer.new()
	overlay.name = "Overlay"
	add_child(overlay)

	eyepiece = ColorRect.new()
	eyepiece.name = "Eyepiece"
	eyepiece.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eyepiece.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	optics_material = ShaderMaterial.new()
	optics_material.shader = OPTICS
	eyepiece.material = optics_material
	overlay.add_child(eyepiece)

	camp_titles = Control.new()
	camp_titles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camp_titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(camp_titles)
	_add_fade(camp_titles, false)
	_add_fade(camp_titles, true)
	_title(camp_titles, "29 MAY 1919   /   SOBRAL, CEARÁ", Vector2.ZERO, Vector2(44, 31), 16, GOLD)
	_title(camp_titles, "The Sobral eclipse", Vector2.ZERO, Vector2(42, 51), 48, IVORY, true)
	_title(camp_titles, "JOCKEY CLUB\nCROMMELIN & DAVIDSON", Vector2(1, 0), Vector2(-44, 34), 16, SOFT)
	phase_title = _title(camp_titles, "", Vector2(0, 1), Vector2(43, -95), 37, IVORY, true)
	observation = _title(camp_titles, "", Vector2(0, 1), Vector2(46, -48), 16, GOLD)
	_title(camp_titles, "1–5  Cameras       Space  Eclipse       V  Eyepiece", Vector2.ONE, Vector2(-44, -48), 16, IVORY)
	progress = ColorRect.new()
	progress.color = GOLD
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.set_anchor(SIDE_TOP, 1.0)
	progress.set_anchor(SIDE_BOTTOM, 1.0)
	progress.offset_top = -4.0
	camp_titles.add_child(progress)

	lens_titles = Control.new()
	lens_titles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens_titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(lens_titles)
	_title(lens_titles, "SOBRAL   /   OPTICAL COMPARISON", Vector2.ZERO, Vector2(44, 33), 16, GOLD)
	lens_title = _title(lens_titles, "", Vector2.ZERO, Vector2(43, 54), 36, IVORY, true)
	lens_value = _title(lens_titles, "", Vector2(0, 1), Vector2(44, -92), 37, IVORY, true)
	lens_note = _title(lens_titles, "", Vector2(0, 1), Vector2(47, -46), 16, SOFT)
	_title(lens_titles, "V  Switch instrument     Esc  Courtyard", Vector2.ONE, Vector2(-44, -46), 16, IVORY)


func _title(parent: Control, text: String, anchor: Vector2, offset: Vector2, points: int, color: Color, display := false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.anchor_left = anchor.x
	label.anchor_right = anchor.x
	label.anchor_top = anchor.y
	label.anchor_bottom = anchor.y
	if anchor.x == 1.0:
		label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.offset_left = offset.x
	label.offset_right = offset.x
	label.offset_top = offset.y
	label.offset_bottom = offset.y
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	if display:
		label.add_theme_font_override("font", serif)
	parent.add_child(label)
	return label


func _add_fade(parent: Control, bottom: bool) -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.014, 0.011, 0.019, 0.84), Color(0.014, 0.011, 0.019, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.5, float(bottom))
	texture.fill_to = Vector2(0.5, float(not bottom))
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.anchor_right = 1.0
	rect.anchor_top = float(bottom)
	rect.anchor_bottom = float(bottom)
	rect.offset_top = -134.0 if bottom else 0.0
	rect.offset_bottom = 0.0 if bottom else 138.0
	parent.add_child(rect)


func select_preset(index: int) -> void:
	playing = false
	set_eyepiece(false)
	_frame_camera(index, index, 0.0)
	_set_phase(PRESETS[index][4])


func set_eyepiece(open: bool, instrument := SHARP) -> void:
	lens = instrument
	eyepiece.visible = open
	lens_titles.visible = open
	camp_titles.visible = not open
	optics_material.set_shader_parameter("astigmatism", float(lens == WARPED))
	lens_title.text = "4-inch Cortie refractor" if lens == SHARP else "13-inch Greenwich astrograph"
	lens_value.text = "1.98″ ± 0.12″" if lens == SHARP else "0.93″"
	lens_note.text = "Limb deflection from the sharp Cortie plates" if lens == SHARP else "One reduction of the blurred astrographic plates"


func _frame_camera(first: int, second: int, blend: float) -> void:
	var a: Array = PRESETS[first]
	var b: Array = PRESETS[second]
	var origin: Vector3 = a[1].lerp(b[1], blend)
	var aim: Vector3 = a[2].lerp(b[2], blend)
	camera.look_at_from_position(origin, aim)
	camera.fov = lerpf(a[3], b[3], blend)
	preset = first if blend < 0.5 else second
	phase_title.text = PRESETS[preset][0]


func _set_phase(phase: float) -> void:
	var daylight := pow(1.0 - phase, 1.56)
	var totality := smoothstep(0.965, 0.994, phase)
	var bands := smoothstep(0.77, 0.883, phase) * (1.0 - smoothstep(0.895, 0.981, phase))
	sky_material.set_shader_parameter("moon_offset", 2.52 * (1.0 - phase) * (1.0 - 0.81 * phase))
	sky_material.set_shader_parameter("daylight", daylight)
	sky_material.set_shader_parameter("totality", totality)
	band_material.set_shader_parameter("band_strength", bands)
	key_light.light_color = Color("#fff1d4").lerp(Color("#dfd9d0"), phase)
	key_light.light_energy = 2.4 * daylight + 0.20 * bands
	bounce.light_color = Color("#ffe1b8").lerp(Color("#98acd9"), phase)
	bounce.light_energy = 0.62 * daylight + 0.12 + 0.21 * bands
	environment.ambient_light_color = DAY_AMBIENT.lerp(NIGHT_AMBIENT, phase)
	environment.ambient_light_energy = 0.24 + 0.37 * daylight
	observation.text = "TOTALITY   /   HYADES STAR FIELD" if totality > 0.75 else "PARTIAL ECLIPSE" if phase > 0.16 else "SOBRAL EXPEDITION"
	progress.anchor_right = maxf(0.004, phase)


func _process(delta: float) -> void:
	if not playing:
		return
	elapsed = minf(SEQUENCE_SECONDS, elapsed + delta)
	if elapsed < 6.5:
		_frame_camera(0, 1, smoothstep(0.5, 6.5, elapsed))
	elif elapsed >= 35.3 and elapsed < 40.1:
		_frame_camera(2, 3, smoothstep(35.3, 40.1, elapsed))
	else:
		var shot := 1 if elapsed < 30.5 else 2 if elapsed < 35.3 else 3
		_frame_camera(shot, shot, 0.0)
	_set_phase(elapsed / SEQUENCE_SECONDS)
	playing = elapsed < SEQUENCE_SECONDS


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			select_preset(event.keycode - KEY_1)
		KEY_SPACE:
			select_preset(0)
			elapsed = 0.0
			playing = true
		KEY_V:
			set_eyepiece(true, 1 - lens if eyepiece.visible else SHARP)
		KEY_ESCAPE:
			if eyepiece.visible:
				set_eyepiece(false)
			else:
				get_tree().quit()
