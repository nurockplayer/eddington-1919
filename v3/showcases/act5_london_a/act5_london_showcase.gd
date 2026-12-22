extends Node3D

const ASSETS := "res://v3/showcases/act5_london_a/assets/"
const MODELS := ["burlington_hall", "newton_portrait", "brass_lantern", "linen_screen"]
const Plates := preload("res://v3/showcases/act5_london_a/plates.gd")
const BEAM_SHADER := preload("res://v3/showcases/act5_london_a/lantern_beam.gdshader")
const DUST_SHADER := preload("res://v3/showcases/act5_london_a/lantern_dust.gdshader")
const LINEN_SHADER := preload("res://v3/showcases/act5_london_a/linen_projection.gdshader")
const SKY_SHADER := preload("res://v3/showcases/act5_london_a/lensed_sky.gdshader")
const MATTE_SHADER := preload("res://v3/showcases/act5_london_a/cinema_matte.gdshader")

const GATE := Vector3(4.72, 2.68, -7.94)
const LANTERN := Vector3(1.10, 0.19, 3.65)
const PRESETS := [
	[Vector3(-1.20, 3.5, 11.6), Vector3(0.15, 5.1, -7.2), 57.0, "The hall"],
	[Vector3(-1.19, 1.87, 5.02), Vector3(1.86, 2.49, 0.05), 40.0, "The lantern"],
	[Vector3(4.46, 2.92, 1.37), Vector3(4.58, 2.90, -7.96), 37.0, "The glass plate"],
	[Vector3(-0.75, 4.52, -0.94), Vector3(0.0, 6.95, -9.36), 39.0, "Newton’s portrait"],
	[Vector3(-3.1, 6.5, 4.57), Vector3(0.8, 11.18, -6.4), 60.0, "The vault"],
]
const TITLES := ["Newton’s prediction", "Príncipe plate", "Sobral confirmation", "The verdict"]
const EPILOGUE_SECONDS := 7.6

var models: Dictionary[String, Node3D] = {}
var ceiling: Array[MeshInstance3D] = []
var slide_index := 0
var camera_index := 0
var ceiling_reveal := 0.0
var epilogue_time := 0.0
var epilogue_camera := false
var epilogue_start: Transform3D
var camera: Camera3D
var beam: ShaderMaterial
var sky: ShaderMaterial
var projection: ShaderMaterial
var dust: GPUParticles3D
var portrait_spot: SpotLight3D
var plates: Plates
var plate_view: SubViewport
var aperture: Vector3
var title_label: Label
var shot_label: Label
var camera_move: Tween
var plate_cut := 1.0


func _ready() -> void:
	for model: String in MODELS:
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var path := ASSETS + model + ".glb"
		var error := document.append_from_file(path, state)
		if error != OK:
			push_error("Could not load %s (%s)" % [path, error_string(error)])
			get_tree().quit(1)
			return
		var instance := document.generate_scene(state) as Node3D
		add_child(instance)
		models[model] = instance

	for node in models["burlington_hall"].find_child("Ceiling", true, false).get_children():
		ceiling.append(node as MeshInstance3D)
	var screen := models["linen_screen"]
	screen.position = Vector3(GATE.x, GATE.y - 2.015, GATE.z - 0.045)
	var lantern := models["brass_lantern"]
	lantern.position = LANTERN
	var direction := GATE - LANTERN
	lantern.rotation.y = atan2(-direction.x, -direction.z)
	aperture = lantern.to_global(Vector3(0.0, 2.18, -0.93))

	build_light()
	build_projection()
	build_beam()
	build_titles()
	camera = Camera3D.new()
	camera.near = 0.12
	camera.far = 110.0
	add_child(camera)
	camera.make_current()
	select_camera(0, true)
	select_slide(0)
	plate_cut = 1.0


func build_light() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	var env := world.environment
	var backdrop := Sky.new()
	backdrop.radiance_size = Sky.RADIANCE_SIZE_128
	backdrop.process_mode = Sky.PROCESS_MODE_REALTIME
	sky = ShaderMaterial.new()
	sky.shader = SKY_SHADER
	backdrop.sky_material = sky
	env.sky = backdrop
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#af9b83")
	env.ambient_light_energy = 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.0
	env.glow_enabled = true
	env.glow_intensity = 0.36
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.96
	env.ssao_enabled = true
	env.ssao_radius = 0.64
	env.ssao_intensity = 1.5
	add_child(world)

	portrait_spot = spotlight(Vector3(-2.9, 9.24, -5.9), Vector3(0, 7.05, -9.38),
		Color("#ffd09a"), 5.2, 13.0, 41.0)
	spotlight(Vector3(-5.0, 7.2, -3.2), Vector3(-2.1, 0.7, -7.0),
		Color("#ffc58b"), 4.1, 15.0, 49.0)
	spotlight(Vector3(7.4, 7.4, -3.5), Vector3(5.2, 4.3, -9.4),
		Color("#bed9f6"), 2.1, 14.0, 42.0)
	spotlight(Vector3(0.3, 7.9, 5.7), Vector3(-1, 13.5, -3),
		Color("#91b5df"), 2.5, 19.0, 57.0)
	spotlight(Vector3(-6.5, 7.0, 9.9), Vector3(-7.1, 5.1, -6.3),
		Color("#e4a56f"), 4.2, 23.0, 42.0)
	spotlight(Vector3(2.5, 5.0, 3.4), LANTERN + Vector3(0, 1.7, 0),
		Color("#ffdca9"), 4.1, 8.0, 33.0)
	for y in [-8.0, -1.0, 6.0]:
		for x in [-7.65, 7.65]:
			var bounce := OmniLight3D.new()
			bounce.position = Vector3(x, 5.8, y)
			bounce.light_color = Color("#ffba76")
			bounce.light_energy = 1.25
			bounce.omni_range = 5.4
			add_child(bounce)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 7.1, -0.8)
	fill.light_color = Color("#a8bfdf")
	fill.light_energy = 1.05
	fill.omni_range = 16.0
	add_child(fill)


func spotlight(at: Vector3, target: Vector3, color: Color, energy: float,
		reach: float, angle: float) -> SpotLight3D:
	var spot := SpotLight3D.new()
	add_child(spot)
	spot.position = at
	spot.look_at(target)
	spot.light_color = color
	spot.light_energy = energy
	spot.spot_range = reach
	spot.spot_angle = angle
	spot.spot_angle_attenuation = 1.25
	spot.shadow_enabled = true
	return spot


func build_projection() -> void:
	plate_view = SubViewport.new()
	plate_view.size = Vector2i(Plates.WIDTH, Plates.HEIGHT)
	plate_view.disable_3d = true
	plate_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(plate_view)
	plates = Plates.new()
	plate_view.add_child(plates)
	var surface := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(5.25, 2.72)
	surface.mesh = quad
	surface.position = GATE
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	projection = ShaderMaterial.new()
	projection.shader = LINEN_SHADER
	projection.set_shader_parameter("plate", plate_view.get_texture())
	surface.material_override = projection
	add_child(surface)


func build_beam() -> void:
	var bound_min := Vector3(minf(aperture.x - 0.15, GATE.x - 2.64),
		minf(aperture.y - 0.14, GATE.y - 1.37), GATE.z - 0.01)
	var bound_max := Vector3(maxf(aperture.x + 0.15, GATE.x + 2.64),
		maxf(aperture.y + 0.14, GATE.y + 1.37), aperture.z + 0.01)
	var hull := MeshInstance3D.new()
	hull.name = "LanternLightCone"
	var bounds := BoxMesh.new()
	bounds.size = bound_max - bound_min
	hull.mesh = bounds
	hull.position = (bound_min + bound_max) * 0.5
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam = ShaderMaterial.new()
	beam.shader = BEAM_SHADER
	beam.set_shader_parameter("aperture", aperture)
	beam.set_shader_parameter("gate", GATE)
	hull.material_override = beam
	add_child(hull)

	dust = GPUParticles3D.new()
	dust.name = "LanternDust"
	dust.amount = 430
	dust.lifetime = 28.0
	dust.preprocess = 0.8
	dust.explosiveness = 1.0
	dust.local_coords = true
	dust.visibility_aabb = AABB(bound_min, bound_max - bound_min)
	var motion := ShaderMaterial.new()
	motion.shader = DUST_SHADER
	motion.set_shader_parameter("aperture", aperture)
	motion.set_shader_parameter("gate", GATE)
	dust.process_material = motion
	var mote := SphereMesh.new()
	mote.radius = 0.011
	mote.height = 0.022
	mote.radial_segments = 6
	mote.rings = 3
	var glint := StandardMaterial3D.new()
	glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glint.vertex_color_use_as_albedo = true
	mote.material = glint
	dust.draw_pass_1 = mote
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)


func build_titles() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var frame := Control.new()
	layer.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var finish := ColorRect.new()
	frame.add_child(finish)
	finish.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	finish.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var matte := ShaderMaterial.new()
	matte.shader = MATTE_SHADER
	finish.material = matte

	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Baskerville", "Georgia", "Liberation Serif"])
	add_title(frame, serif, "BURLINGTON HOUSE", 21, false, Vector2(36, 13), Color("#ebd5a9"))
	add_title(frame, serif, "London  ·  6 November 1919", 18, false, Vector2(36, 39), Color("#b6a48d"))
	shot_label = add_title(frame, serif, "", 20, false, Vector2(-36, 24), Color("#d5c19f"))
	title_label = add_title(frame, serif, "", 26, true, Vector2(36, -58), Color("#f1d8a9"))
	add_title(frame, serif, "← / →  Plates     SPACE  Next     1–5  Cameras     E  Verdict",
		19, true, Vector2(-36, -53), Color("#d5c19f"))


func add_title(parent: Control, font: Font, description: String, height: int, bottom: bool,
		offset: Vector2, color: Color) -> Label:
	var label := Label.new()
	label.text = description
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", height)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	var right := offset.x < 0
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT if bottom else Control.PRESET_TOP_LEFT)
	if right:
		label.anchor_left = 0
		label.anchor_right = 1
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.offset_left = 36.0 if right else offset.x
	label.offset_right = offset.x if right else offset.x + 580.0
	label.offset_top = offset.y
	label.offset_bottom = offset.y + height + 9
	return label


func select_slide(index: int) -> void:
	var was_verdict := slide_index == 3
	slide_index = posmod(index, TITLES.size())
	plates.slide = slide_index
	plates.queue_redraw()
	plate_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	title_label.text = "%02d  /  %s" % [slide_index + 1, TITLES[slide_index]]
	portrait_spot.light_energy = 5.2 if slide_index == 0 else 3.5
	plate_cut = 0.28
	epilogue_time = 0.0
	epilogue_camera = slide_index == 3
	set_ceiling_reveal(0.0)
	if epilogue_camera:
		if camera_move:
			camera_move.kill()
		epilogue_start = camera.transform
	elif was_verdict:
		select_camera(camera_index, true)


func preset_transform(index: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, PRESETS[index][0]).looking_at(PRESETS[index][1])


func select_camera(index: int, instant := false) -> void:
	camera_index = index
	epilogue_camera = false
	shot_label.text = PRESETS[index][3]
	if camera_move:
		camera_move.kill()
	var shot := preset_transform(index)
	if instant:
		camera.transform = shot
		camera.fov = PRESETS[index][2]
	else:
		camera_move = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		camera_move.tween_property(camera, "transform", shot, 0.75)
		camera_move.tween_property(camera, "fov", PRESETS[index][2], 0.75)


func set_ceiling_reveal(value: float) -> void:
	ceiling_reveal = value
	sky.set_shader_parameter("reveal", value)
	for surface: MeshInstance3D in ceiling:
		surface.transparency = value
		surface.visible = value < 1.0


func advance_epilogue(delta: float) -> void:
	epilogue_time = minf(EPILOGUE_SECONDS, epilogue_time + delta)
	set_ceiling_reveal(smoothstep(2.55, 6.25, epilogue_time))
	if not epilogue_camera:
		return
	var portrait := Transform3D(Basis.IDENTITY, Vector3(0.60, 6.55, -4.6)).looking_at(
		Vector3(0.05, 7.42, -9.4))
	var cosmos := Transform3D(Basis.IDENTITY, Vector3(0.50, 14.25, -6.7)).looking_at(
		Vector3(0.18, 24.85, -18.1))
	if epilogue_time < 4.05:
		camera.transform = epilogue_start.interpolate_with(portrait, smoothstep(1.65, 4.05, epilogue_time))
	else:
		camera.transform = portrait.interpolate_with(cosmos, smoothstep(4.05, EPILOGUE_SECONDS, epilogue_time))
	camera.fov = lerpf(PRESETS[camera_index][2], 57.0, smoothstep(2.4, 7.2, epilogue_time))
	if ceiling_reveal > 0.75:
		shot_label.text = "Curved spacetime"


func _process(delta: float) -> void:
	if slide_index == 3 and epilogue_time < EPILOGUE_SECONDS:
		advance_epilogue(delta)
	plate_cut = move_toward(plate_cut, 1.0, delta * 4.0)
	projection.set_shader_parameter("lamp", plate_cut)
	beam.set_shader_parameter("strength", plate_cut * (1.0 - ceiling_reveal * 0.72))
	dust.visible = ceiling_reveal < 0.9


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_RIGHT, KEY_SPACE:
			select_slide(slide_index + 1)
		KEY_LEFT:
			select_slide(slide_index - 1)
		KEY_E:
			select_slide(3)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			select_camera(event.keycode - KEY_1)
		KEY_ESCAPE:
			get_tree().quit()
