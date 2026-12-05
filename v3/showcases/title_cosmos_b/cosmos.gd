extends Node3D

const ASSETS := "res://v3/showcases/title_cosmos_b/assets/"
const FABRIC := preload("shaders/fabric.gdshader")
const CORONA := preload("shaders/corona.gdshader")
const BEAM := preload("shaders/beam.gdshader")
const SKY := preload("shaders/sky.gdshader")
const HYADES := preload("shaders/hyades.gdshader")
const VIGNETTE := preload("shaders/vignette.gdshader")
const Organ := preload("overture.gd")

const FRAME := Vector2i(1920, 1080)
const SUN := Vector3(0.0, 2.5, 0.0)
const WELL_DEPTH := 7.65
const WELL_SCALE := 2.8
const SUN_RADIUS := 2.09
const EINSTEIN := 1.75
const NEWTON := 0.87
const MERCURY_PRECESSION := 43.0
const SAMPLE_RATE := Organ.SAMPLE_RATE
const EYES := [
	Vector3(2.5, 9.2, 30.0), Vector3(10.0, 22.5, 16.5),
	Vector3(2.0, 5.1, 11.5), Vector3(-10.0, 3.6, 18.5),
]
const TARGETS := [
	Vector3(-6.15, 0.25, 0.3), Vector3(-5.0, -2.1, 2.1),
	Vector3(-2.45, 2.1, 0.45), Vector3(-4.9, 1.1, -1.9),
]
const LENSES := [43.0, 49.0, 40.0, 48.0]
const VIEW_NAMES := ["MERIDIAN", "POLAR TABLE", "SOLAR LIMB", "GRAZING RAYS"]
const LOCALES := ["繁體中文", "ENGLISH", "日本語", "简体中文"]
const TITLES := ["雲層之後", "BEYOND THE CLOUDS", "雲の彼方", "云层之后"]
const ACTIONS := ["下降至日冕", "DESCEND INTO TOTALITY", "コロナへ降下", "下降至日冕"]
const VIEW_HELP := ["機位", "CAMERA", "カメラ", "机位"]

var astrolabe: Node3D
var planets: Node3D
var fabric: MeshInstance3D
var beams := Node3D.new()
var environment_node := WorldEnvironment.new()
var camera := Camera3D.new()
var corona: MeshInstance3D
var audio_player := AudioStreamPlayer.new()
var overture := Organ.new()

var title_label: Label
var study_label: Label
var camera_label: Label
var action_label: Label
var keys_label: Label
var plate := Control.new()
var flash := ColorRect.new()
var serif: SystemFont
var title_fonts: Array[Font] = []

var clock := 0.0
var locale := 0
var preset := 0
var plunge_time := -1.0
var plunge_from := Vector3.ZERO
var plunge_target := Vector3.ZERO
var plunge_fov := 43.0
var sun_ward: Array[Node3D] = []
var orbit_traces: Node3D
var light_materials: Array[ShaderMaterial] = []
var stars: Array[MeshInstance3D] = []


func _ready() -> void:
	make_environment()
	add_child(camera)
	camera.current = true
	make_fabric()
	make_sun()
	make_instruments()
	make_beams()
	make_title()
	set_preset(0)
	update_shot()
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = SAMPLE_RATE
	generator.buffer_length = 0.35
	audio_player.stream = generator
	add_child(audio_player)
	audio_player.play()


func make_environment() -> void:
	var environment := Environment.new()
	var sky := Sky.new()
	sky.sky_material = material(SKY)
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.66, 0.71, 0.82)
	environment.ambient_light_energy = 0.57
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = true
	environment.glow_intensity = 0.88
	environment.glow_bloom = 0.095
	environment.glow_hdr_threshold = 0.87
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment_node.environment = environment
	add_child(environment_node)
	directional(Color(1.0, 0.77, 0.52), 2.6, Vector3(-56.0, -39.0, 0.0))
	directional(Color(0.53, 0.70, 1.0), 1.85, Vector3(-29.0, 136.0, 0.0))
	var ember := OmniLight3D.new()
	ember.position = SUN - Vector3(0.0, 0.7, 0.0)
	ember.light_color = Color(1.0, 0.51, 0.24)
	ember.light_energy = 3.2
	ember.omni_range = 13.0
	add_child(ember)


func directional(color: Color, energy: float, angles: Vector3) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.rotation_degrees = angles
	add_child(light)


func material(shader: Shader) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = shader
	return result


func mesh_node(parent: Node3D, shape: Mesh, surface: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = surface
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func indexed_mesh(vertices: PackedVector3Array, uv: PackedVector2Array,
		indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


func well_height(radius: float, time := 0.0) -> float:
	var bowl := -0.45 - WELL_DEPTH / (1.0 + pow(radius / WELL_SCALE, 1.8))
	return bowl + 0.065 * sin(3.6 * radius - 1.8 * time) * smoothstep(0.0, 0.9, radius)


func make_fabric() -> void:
	const ROWS := 112
	const SIDES := 128
	const STRIDE := SIDES + 1
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in ROWS + 1:
		var fraction := float(row) / ROWS
		var radius := lerpf(0.055, 9.16, fraction)
		for side in SIDES + 1:
			var a := float(side) / SIDES
			vertices.append(Vector3(radius * cos(TAU * a), 0.0, radius * sin(TAU * a)))
			uv.append(Vector2(fraction, a))
			var i := row * STRIDE + side
			if row < ROWS and side < SIDES:
				indices.append_array([i, i + 1, i + STRIDE, i + 1, i + STRIDE + 1, i + STRIDE])
	var surface := material(FABRIC)
	surface.set_shader_parameter("well_depth", WELL_DEPTH)
	surface.set_shader_parameter("well_scale", WELL_SCALE)
	fabric = mesh_node(self, indexed_mesh(vertices, uv, indices), surface)
	fabric.custom_aabb = AABB(Vector3(-9.2, -8.25, -9.2), Vector3(18.4, 8.3, 18.4))


func make_sun() -> void:
	var cutout := StandardMaterial3D.new()
	cutout.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cutout.albedo_color = Color(0.0010, 0.0012, 0.0027)
	var sphere := SphereMesh.new()
	sphere.radius = SUN_RADIUS
	sphere.height = SUN_RADIUS * 2.0
	sphere.radial_segments = 96
	sphere.rings = 48
	mesh_node(self, sphere, cutout).position = SUN
	var disc := QuadMesh.new()
	disc.size = Vector2(13.5, 13.5)
	var surface := material(CORONA)
	surface.render_priority = 5
	corona = mesh_node(self, disc, surface)
	corona.position = SUN


func tube(points: PackedVector3Array, radius: float, closed := false) -> ArrayMesh:
	const SIDES := 6
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var end := points.size() - 1
	for i in points.size():
		var behind := posmod(i - 1, end) if closed else maxi(0, i - 1)
		var ahead := posmod(i + 1, end) if closed else mini(i + 1, end)
		var tangent := (points[ahead] - points[behind]).normalized()
		var normal := tangent.cross(Vector3.UP).normalized()
		var binormal := normal.cross(tangent)
		for side in SIDES:
			var a := float(side) * TAU / SIDES
			vertices.append(points[i] + radius * (normal * cos(a) + binormal * sin(a)))
			uv.append(Vector2(float(i) / end, float(side) / SIDES))
			if i < end:
				var s := i * SIDES + side
				var next := i * SIDES + (side + 1) % SIDES
				indices.append_array([s, next, s + SIDES, next, next + SIDES, s + SIDES])
	return indexed_mesh(vertices, uv, indices)


func orbit_point(orbit: int, anomaly: float, time: float) -> Vector3:
	var apsis := time * MERCURY_PRECESSION * 0.006 if orbit == 0 else 0.0
	var semilatus: float = [3.09, 5.15, 7.29][orbit]
	var eccentricity: float = [0.23, 0.045, 0.035][orbit]
	var radius := semilatus / (1.0 + eccentricity * cos(anomaly))
	var longitude := anomaly + apsis
	return Vector3(radius * cos(longitude), well_height(radius) + 0.14, radius * sin(longitude))


func instrument(filename: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	var result := document.append_from_file(ASSETS + filename, state)
	assert(result == OK, "Could not load %s: %s" % [filename, error_string(result)])
	return document.generate_scene(state)


func make_instruments() -> void:
	astrolabe = instrument("astrolabe.glb")
	astrolabe.position.y = -1.13
	add_child(astrolabe)
	planets = instrument("orrery.glb")
	add_child(planets)
	for body in ["Mercury", "Venus", "Earth", "Moon"]:
		sun_ward.append(planets.get_node(body))
	orbit_traces = Node3D.new()
	add_child(orbit_traces)
	for i in 3:
		var surface := material(BEAM)
		surface.set_shader_parameter("ring", true)
		surface.set_shader_parameter("tint", [Color(1.0, 0.62, 0.29), Color(0.95, 0.78, 0.42),
			Color(0.39, 0.69, 0.87)][i])
		surface.set_shader_parameter("energy", 0.79)
		light_materials.append(surface)
		for j in (6 if i == 0 else 1):
			var points := PackedVector3Array()
			for point in 145:
				points.append(orbit_point(i, TAU * point / 144.0, j * 3.9))
			var trace := mesh_node(orbit_traces if i == 0 and j == 0 else self,
				tube(points, 0.027 if j == 0 else 0.011, true), surface)
			if j > 0:
				var faint := surface.duplicate() as ShaderMaterial
				faint.set_shader_parameter("energy", 0.15)
				trace.material_override = faint


func light_point(x: float, impact: float, arcseconds: float, lane := 0.0) -> Vector3:
	# A softened thin-lens bend with a shared incoming direction for both predictions.
	var turn := 0.5 * (x + sqrt(x * x + 1.40))
	var offset := -signf(impact) * turn * arcseconds * 0.111
	return SUN + Vector3(x, impact - 0.13 * x + offset, lane)


func make_beams() -> void:
	add_child(beams)
	var impacts := [2.90, 3.26, -2.74, -3.07]
	for i in impacts.size():
		var impact: float = impacts[i]
		var lane := -0.91 + i * 0.41
		for arc in ([EINSTEIN, NEWTON] if i == 0 else [EINSTEIN]):
			var points := PackedVector3Array()
			for step in 193:
				points.append(light_point(lerpf(-11.6 + i * 0.38, 11.1, step / 192.0),
					impact, arc, lane))
			var surface := material(BEAM)
			surface.render_priority = 2
			surface.set_shader_parameter("tint", Color(0.52, 0.70, 0.93, 0.57) if arc == NEWTON
				else Color(1.0, 0.77, 0.44) if i % 2 == 0 else Color(0.72, 0.83, 1.0, 0.8))
			surface.set_shader_parameter("energy", 0.85 if arc == NEWTON or i == 0 else 0.46)
			surface.set_shader_parameter("dashed", arc == NEWTON)
			light_materials.append(surface)
			mesh_node(beams, tube(points, 0.017 if arc == NEWTON else 0.024), surface)
		make_star(light_point(-11.6 + i * 0.38, impact, EINSTEIN, lane), 1.36 if i == 0 else 0.86)
	make_star(Vector3(-10.28, 7.42, -1.7), 0.64)
	make_star(Vector3(-12.38, 5.16, -2.2), 0.59)


func make_star(location: Vector3, size: float) -> void:
	var sprite := QuadMesh.new()
	sprite.size = Vector2.ONE * size
	var surface := material(HYADES)
	surface.render_priority = 3
	var star := mesh_node(self, sprite, surface)
	star.position = location
	stars.append(star)


func _process(delta: float) -> void:
	advance(delta)
	var playback := audio_player.get_stream_playback() as AudioStreamGeneratorPlayback
	var available := playback.get_frames_available()
	if available >= 256:
		playback.push_buffer(compose(available))


func compose(count: int) -> PackedVector2Array:
	return overture.compose(count)


func advance(delta: float) -> void:
	clock += delta
	if plunge_time >= 0.0:
		plunge_time += delta
		update_descent()
	update_shot()


func update_shot() -> void:
	fabric.material_override.set_shader_parameter("clock", clock)
	corona.material_override.set_shader_parameter("clock", clock)
	corona.look_at(camera.position)
	for star in stars:
		star.look_at(camera.position)
	for glow in light_materials:
		glow.set_shader_parameter("clock", clock)
	orbit_traces.rotation.y = -clock * MERCURY_PRECESSION * 0.006
	for i in 3:
		sun_ward[i].position = orbit_point(i, clock * [0.49, 0.28, 0.18][i] + [0.57, 1.23, 2.21][i], clock)
		sun_ward[i].rotation.y = clock * [0.17, -0.12, 0.42][i]
	var lunar := Vector3(cos(clock * 1.37), 0.34 * sin(clock * 1.37), sin(clock * 1.37))
	sun_ward[3].position = sun_ward[2].position + lunar * 0.72


func set_preset(index: int) -> void:
	preset = index
	plunge_time = -1.0
	camera.position = EYES[index]
	camera.fov = LENSES[index]
	camera.look_at(TARGETS[index])
	camera_label.text = "%02d / 04    %s" % [index + 1, VIEW_NAMES[index]]
	plate.modulate.a = 1.0
	flash.color.a = 0.0


func start_descent() -> void:
	plunge_from = camera.position
	plunge_target = TARGETS[preset]
	plunge_fov = camera.fov
	plunge_time = 0.0


func update_descent() -> void:
	if plunge_time >= 6.0:
		set_preset(2)
		return
	var first := clampf(plunge_time / 3.55, 0.0, 1.0)
	var last := smoothstep(3.55, 5.80, plunge_time)
	var altitude := 1.0 - pow(1.0 - first, 1.65)
	var azimuth := atan2(plunge_from.z, plunge_from.x) - 5.25 * first - 1.42 * last
	var radius := lerpf(Vector2(plunge_from.x, plunge_from.z).length(), 2.96, altitude) - 0.46 * last
	var height := lerpf(plunge_from.y, -5.26, smoothstep(0.0, 1.0, first)) + 8.42 * last
	camera.position = Vector3(cos(azimuth) * radius, height, sin(azimuth) * radius)
	var target := plunge_target.lerp(Vector3(0.0, -3.95, 0.0), smoothstep(0.0, 0.56, first))
	camera.look_at(target.lerp(SUN + Vector3(0.27, 0.82, 0.0), last))
	camera.fov = lerpf(plunge_fov, 64.0, sin(first * PI * 0.5)) - 15.0 * last
	plate.modulate.a = 1.0 - smoothstep(0.0, 0.7, plunge_time)
	flash.color.a = 0.96 * smoothstep(4.95, 5.84, plunge_time)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_L:
			locale = (locale + 1) % TITLES.size()
			update_locale()
		KEY_1, KEY_2, KEY_3, KEY_4:
			set_preset(event.keycode - KEY_1)
			update_shot()
		KEY_ENTER, KEY_KP_ENTER:
			if plunge_time < 0.0:
				start_descent()
		KEY_ESCAPE:
			get_tree().quit()


func full_title() -> String:
	return TITLES[locale] + (": " if locale == 1 else "：") + "1919"


func system_serif(names: PackedStringArray) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = names
	return font


func game_font(path: String) -> FontFile:
	var font := FontFile.new()
	var result := font.load_dynamic_font(path)
	assert(result == OK, "Could not load %s: %s" % [path, error_string(result)])
	return font


func line(at: Vector2, length: float, tint: Color) -> void:
	var mark := ColorRect.new()
	mark.position = at
	mark.size = Vector2(length, 1.0)
	mark.color = tint
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(mark)


func label(copy: String, at: Vector2, width: float, font: Font, points: int, tint: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var text := Label.new()
	text.text = copy
	text.position = at
	text.custom_minimum_size.x = width
	text.horizontal_alignment = align
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var settings := LabelSettings.new()
	settings.font_size = points
	settings.font = font
	settings.font_color = tint
	settings.shadow_color = Color(0.006, 0.013, 0.033, 0.87)
	settings.shadow_offset = Vector2(0.0, 1.0)
	text.label_settings = settings
	plate.add_child(text)
	return text


func make_title() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var shading := ColorRect.new()
	layer.add_child(shading)
	shading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shading.material = material(VIGNETTE)
	layer.add_child(plate)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.size = Vector2(FRAME)
	layer.add_child(flash)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1.0, 0.87, 0.65, 0.0)
	get_viewport().size_changed.connect(layout_title)
	layout_title()

	var sans := game_font("res://assets/fonts/DejaVuSansMono.ttf")
	serif = system_serif(["Baskerville", "Bodoni 72", "Georgia", "Times New Roman"])
	title_fonts = [
		game_font("res://assets/fonts/NotoSerifTC-Game.otf"), serif,
		game_font("res://assets/fonts/NotoSerifJP-Game.otf"),
		game_font("res://v3/showcases/title_cosmos_a/fonts/NotoSerifSC-Showcase.ttf"),
	]
	var gilt := Color(1.0, 0.894, 0.729)
	var copper := Color(0.83, 0.65, 0.43)
	var pale := Color(0.79, 0.77, 0.71)
	var silver := Color(0.67, 0.74, 0.84)
	var rule := Color(0.74, 0.57, 0.36, 0.52)
	label("TOTAL ECLIPSE EXPEDITION", Vector2(110, 55), 680, sans, 21, gilt)
	label("29 MAY 1919  /  PRÍNCIPE", Vector2(110, 89), 680, sans, 17, copper)
	camera_label = label("", Vector2(1160, 55), 650, sans, 19, pale, HORIZONTAL_ALIGNMENT_RIGHT)
	line(Vector2(110, 130), 1700, rule)
	study_label = label("A STUDY IN GRAVITATION", Vector2(110, 315), 620, sans, 18, copper)
	title_label = label("", Vector2(105, 358), 720, serif, 90, gilt)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.label_settings.line_spacing = -8.0
	label("1919", Vector2(99, 495), 630, serif, 174, gilt)
	line(Vector2(111, 726), 76, rule)
	action_label = label("", Vector2(110, 750), 650, sans, 23, gilt)

	label("HYADES  /  LIMB DEFLECTION", Vector2(1350, 790), 460, sans, 18, pale,
		HORIZONTAL_ALIGNMENT_RIGHT)
	line(Vector2(1527, 841), 25, Color(0.96, 0.68, 0.32))
	for x in [1527, 1537, 1547]:
		line(Vector2(x, 874), 5, silver)
	label("EINSTEIN   %.2f″" % EINSTEIN, Vector2(1548, 827), 262, sans, 20, gilt,
		HORIZONTAL_ALIGNMENT_RIGHT)
	label("NEWTON     %.2f″" % NEWTON, Vector2(1548, 860), 262, sans, 20, silver,
		HORIZONTAL_ALIGNMENT_RIGHT)
	label("MERCURY   +%.0f″ / CENTURY" % MERCURY_PRECESSION, Vector2(1390, 905), 420,
		sans, 17, copper, HORIZONTAL_ALIGNMENT_RIGHT)
	line(Vector2(110, 972), 1700, rule)
	keys_label = label("", Vector2(110, 995), 870, sans, 18, pale)
	label("ANGLES EXAGGERATED", Vector2(1390, 995), 420, sans, 16, silver,
		HORIZONTAL_ALIGNMENT_RIGHT)
	update_locale()


func layout_title() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var factor := minf(viewport_size.x / FRAME.x, viewport_size.y / FRAME.y)
	plate.scale = Vector2.ONE * factor
	plate.position = (viewport_size - Vector2(FRAME) * factor) * 0.5


func set_showcase_locale(locale_code: String) -> void:
	locale = ["zh_TW", "en", "ja", "zh_CN"].find(locale_code)
	update_locale()


func update_locale() -> void:
	title_label.text = TITLES[locale] + (":" if locale == 1 else "：")
	title_label.label_settings.font = title_fonts[locale]
	title_label.label_settings.font_size = 85 if locale == 1 else 98
	title_label.position.y = 341.0 if locale == 1 else 383.0
	study_label.position.y = 305.0 if locale == 1 else 333.0
	action_label.text = "ENTER   " + ACTIONS[locale]
	keys_label.text = "1–4   %s        L   %s" % [VIEW_HELP[locale], LOCALES[locale]]
