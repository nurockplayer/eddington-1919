extends Node3D

signal expedition_requested
signal act_picker_requested

const ASSETS := "res://v3/showcases/title_cosmos_a/"
const ECLIPSE := preload("eclipse.gdshader")
const STARS := preload("stars.gdshader")
const ORBITS := preload("orbits.gdshader")
const Overture := preload("overture.gd")

const PRESETS := [
	[Vector3(0.0, 0.24, 8.95), Vector3(-2.0, 0.02, 0.0), 42.0],
	[Vector3(3.1, 0.98, 7.75), Vector3(-1.78, 0.0, 0.0), 43.0],
	[Vector3(-2.15, 2.15, 6.90), Vector3(-1.62, 0.12, 0.0), 46.0],
	[Vector3(0.52, -0.71, 5.65), Vector3(-1.40, -0.03, 0.0), 44.0],
]
const RING_NAMES := ["Horizon", "Meridian", "Equatorial", "Declination"]
const RING_ANGLES := [
	Vector3(-0.22, 0.35, 0.17), Vector3(0.73, -0.69, -0.29),
	Vector3(-1.03, 0.41, 0.86), Vector3(0.46, 1.06, -0.60),
]
const RING_RATES := [
	Vector3(0.012, 0.028, 0.016), Vector3(-0.052, -0.066, -0.041),
	Vector3(0.061, -0.032, 0.078), Vector3(-0.072, 0.091, -0.057),
]
const LIMB_WORLD_RADIUS := 0.81
const DIVE_DURATION := 3.25
# The bright Hyades V, arranged in perspective around Gamma Tauri.
const HYADES := [
	Vector3(0.0, 0.0, -106.0), Vector3(-2.6, 1.1, -110.0),
	Vector3(-4.8, 3.5, -101.0), Vector3(-6.7, 5.9, -113.0),
	Vector3(0.8, -2.8, -109.0), Vector3(2.7, -4.2, -105.0),
	Vector3(3.0, -4.35, -108.0),
]
const LOCALES := ["zh-Hant", "en", "ja", "zh-Hans"]
const COPY := [
	["雲層之後：1919", "一九一九年廣義相對論遠征", "開始遠征", "選擇章節", "聲景", "離開",
		"劍橋", "遠征", "日全食", "返回標題", "靜音", "語言", "視角"],
	["BEYOND THE CLOUDS: 1919", "A 1919 General Relativity Expedition", "Begin Expedition",
		"Select Act", "Soundscape", "Quit", "Cambridge", "The Expedition", "Totality",
		"Return to Title", "Muted", "Language", "Views"],
	["雲の彼方：1919", "一九一九年、一般相対性理論の遠征", "遠征を始める", "幕を選ぶ", "音景", "終了",
		"ケンブリッジ", "遠征", "皆既日食", "タイトルへ戻る", "消音", "言語", "視点"],
	["云层之后：1919", "一九一九年广义相对论远征", "开始远征", "选择章节", "声景", "退出",
		"剑桥", "远征", "日全食", "返回标题", "静音", "语言", "视角"],
]

enum State { TITLE, DIVING, ARRIVED }

var state := State.TITLE
var hosted := false
var locale_index := 0
var preset_index := 0
var act_index := 0
var capture_mode := false
var elapsed := 0.0
var dive_elapsed := 0.0
var arrived_elapsed := 0.0
var dive_start := Vector3.ZERO
var dive_direction := Vector3.FORWARD
var muted := false

var armillary: Node3D
var rings: Array[Node3D] = []
var camera := Camera3D.new()
var star_camera := Camera3D.new()
var star_view := SubViewport.new()
var lens := ShaderMaterial.new()
var overture := Overture.new()

var stage := Control.new()
var menu := Control.new()
var title := Label.new()
var subtitle := Label.new()
var shortcuts := Label.new()
var act_panel := VBoxContainer.new()
var action_buttons: Array[Button] = []
var act_buttons: Array[Button] = []
var title_fonts: Array[Font] = []
var fade := ColorRect.new()
var arrival := Control.new()
var arrival_title := Label.new()
var return_button := Button.new()


func _ready() -> void:
	_build_camera_and_environment()
	_build_instrument()
	_build_star_field()
	_build_motes()
	_build_interface()
	overture.silent = capture_mode
	add_child(overture)
	_update_pose(0.0)


func _process(delta: float) -> void:
	if capture_mode:
		return
	elapsed += delta
	if state == State.TITLE:
		_update_pose(1.0 - exp(-delta * 4.2))
	else:
		advance_dive(delta)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if hosted and not menu.visible:
		return
	match event.keycode:
		KEY_L:
			cycle_locale()
		KEY_1, KEY_2, KEY_3, KEY_4:
			if state == State.TITLE:
				select_preset(event.keycode - KEY_1)
		KEY_ENTER, KEY_KP_ENTER:
			if hosted and get_viewport().gui_get_focus_owner() in action_buttons:
				return
			if state == State.ARRIVED:
				return_to_title()
			elif state == State.TITLE:
				begin_dive()
		KEY_ESCAPE:
			if state != State.TITLE:
				return_to_title()
			else:
				act_panel.hide()
		_:
			return
	get_viewport().set_input_as_handled()


func select_preset(index: int) -> void:
	preset_index = index


func cycle_locale() -> void:
	locale_index = (locale_index + 1) % LOCALES.size()
	_refresh_copy()


func set_showcase_locale(locale: String) -> void:
	locale_index = ["zh_TW", "en", "ja", "zh_CN"].find(locale)
	_refresh_copy()


func capture_frame(index: int) -> void:
	select_preset(index)
	elapsed = 2.4 + index * 3.1
	_update_pose(1.0)


func begin_dive() -> void:
	if hosted:
		if menu.visible:
			expedition_requested.emit()
		return
	if state != State.TITLE:
		return
	state = State.DIVING
	dive_elapsed = 0.0
	dive_start = camera.position
	dive_direction = -camera.global_basis.z
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for button in action_buttons + act_buttons:
		button.disabled = true


func advance_dive(delta: float) -> void:
	if state == State.DIVING:
		dive_elapsed = minf(dive_elapsed + delta, DIVE_DURATION)
		var t := dive_elapsed / DIVE_DURATION
		menu.modulate.a = 1.0 - smoothstep(0.03, 0.29, t)
		fade.color.a = smoothstep(0.86, 0.99, t)
		lens.set_shader_parameter("dive_flash", 1.58 * smoothstep(0.42, 0.93, t))
		_update_pose(1.0)
		if dive_elapsed == DIVE_DURATION:
			state = State.ARRIVED
			arrived_elapsed = 0.0
			arrival.show()
	elif state == State.ARRIVED:
		arrived_elapsed += delta
		arrival.modulate.a = smoothstep(0.0, 1.05, arrived_elapsed)


func return_to_title() -> void:
	state = State.TITLE
	fade.color.a = 0.0
	arrival.hide()
	arrival.modulate.a = 0.0
	menu.modulate.a = 1.0
	act_panel.hide()
	for button in action_buttons + act_buttons:
		button.disabled = false
	lens.set_shader_parameter("dive_flash", 0.0)
	_update_pose(1.0)


func _update_pose(blend: float) -> void:
	for i in rings.size():
		rings[i].rotation = RING_ANGLES[i] + RING_RATES[i] * elapsed
	if state == State.ARRIVED:
		return
	var view: Array = PRESETS[preset_index]
	var eye: Vector3 = view[0]
	var aim: Vector3 = view[1]
	if state == State.DIVING:
		var t := dive_elapsed / DIVE_DURATION
		camera.position = dive_start.lerp(Vector3(0.0, 0.0, -1.36), pow(t, 2.65))
		var direction := dive_direction.slerp(Vector3.FORWARD, smoothstep(0.0, 0.6, t))
		camera.look_at(camera.position + direction)
		camera.fov = lerpf(view[2], 52.0, t * t)
	else:
		if not capture_mode and DisplayServer.get_name() != "headless":
			var mouse := get_viewport().get_mouse_position() / get_viewport().get_visible_rect().size
			var parallax := (mouse.clamp(Vector2.ZERO, Vector2.ONE) - Vector2.ONE * 0.5)
			eye += Vector3(parallax.x * 0.43, -parallax.y * 0.26, 0.0)
		eye += Vector3(sin(elapsed * 0.19) * 0.12, cos(elapsed * 0.23) * 0.085, 0.0)
		var pose := Transform3D(Basis.IDENTITY, eye).looking_at(aim)
		camera.transform = camera.transform.interpolate_with(pose, blend)
		camera.fov = lerpf(camera.fov, view[2], blend)
	star_camera.transform = camera.transform
	star_camera.fov = camera.fov
	lens.set_shader_parameter("clock_seconds", elapsed)
	if camera.is_position_behind(Vector3.ZERO):
		lens.set_shader_parameter("eclipse_gain", 0.0)
		return
	var dimensions := get_viewport().get_visible_rect().size
	var center := camera.unproject_position(Vector3.ZERO)
	var limb := camera.unproject_position(camera.global_basis.x * LIMB_WORLD_RADIUS)
	lens.set_shader_parameter("eclipse_gain", smoothstep(0.0, 0.5, camera.position.z))
	lens.set_shader_parameter("eclipse_center", center / dimensions)
	lens.set_shader_parameter("limb_radius", clampf(center.distance_to(limb) / dimensions.y, 0.015, 3.0))


func _build_camera_and_environment() -> void:
	camera.near = 0.045
	camera.far = 280.0
	camera.fov = PRESETS[0][2]
	camera.transform = Transform3D(Basis.IDENTITY, PRESETS[0][0]).looking_at(PRESETS[0][1])
	add_child(camera)
	camera.make_current()

	var sky := Sky.new()
	var studio := ProceduralSkyMaterial.new()
	studio.sky_top_color = Color("#35475e")
	studio.sky_horizon_color = Color("#62554b")
	studio.ground_horizon_color = Color("#161129")
	studio.ground_bottom_color = Color("#06080e")
	sky.sky_material = studio
	var environment := Environment.new()
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a3826b")
	environment.ambient_light_energy = 0.38
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = true
	environment.glow_intensity = 0.58
	environment.glow_bloom = 0.025
	environment.glow_mix = 0.13
	environment.glow_hdr_threshold = 0.83
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	_light(Vector3(-2.5, 3.3, 3.0), Color("#ffe4b5"), 4.7, 10.0)
	_light(Vector3(3.5, 1.6, -2.4), Color("#ffac52"), 9.0, 10.0)
	_light(Vector3(0.0, -1.5, 2.7), Color("#9daed8"), 1.9, 8.0)
	_light(Vector3(0.0, 0.0, -0.42), Color("#ffcc81"), 3.3, 5.0)


func _light(place: Vector3, tint: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = place
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)


func _build_instrument() -> void:
	# Load the source GLB directly so the launcher works from a fresh checkout.
	var document := GLTFDocument.new()
	var gltf := GLTFState.new()
	var result := document.append_from_file(ASSETS + "armillary.glb", gltf)
	assert(result == OK, "Could not load packed armillary GLB: %s" % error_string(result))
	armillary = document.generate_scene(gltf) as Node3D
	add_child(armillary)
	for ring_name: String in RING_NAMES:
		rings.append(armillary.find_child(ring_name, true, false) as Node3D)


func _build_star_field() -> void:
	star_view.own_world_3d = true
	star_view.use_hdr_2d = true
	star_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(star_view)
	star_camera.far = camera.far
	var black_sky := Environment.new()
	black_sky.background_mode = Environment.BG_COLOR
	black_sky.background_color = Color.BLACK
	star_camera.environment = black_sky
	star_view.add_child(star_camera)
	star_camera.make_current()

	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.use_colors = true
	var sprite := QuadMesh.new()
	var star_material := ShaderMaterial.new()
	star_material.shader = STARS
	sprite.material = star_material
	field.mesh = sprite
	field.instance_count = 5700 + HYADES.size()
	field.custom_aabb = AABB(Vector3(-150, -100, -200), Vector3(300, 200, 195))
	var rng := RandomNumberGenerator.new()
	rng.seed = 19190529
	for i in field.instance_count:
		var z := rng.randf_range(32.0, 172.0)
		var x := rng.randf_range(-1.22, 0.98)
		var y := rng.randf_range(-0.64, 0.64)
		var position_in_sky := Vector3(x * z, y * z, -z)
		var size := z * rng.randf_range(0.0011, 0.00255)
		var brightness := rng.randf_range(0.025, 0.27) * (1.35 if x > -0.15 else 0.58)
		var tint := Color(0.70, 0.83, 1.0).lerp(Color(1.0, 0.70, 0.45), rng.randf())
		if i < HYADES.size():
			position_in_sky = HYADES[i]
			size = 1.05 if i == 0 else 0.57
			brightness = 1.0 if i == 0 else 0.76
		elif i < 92:
			size *= 2.05
			brightness = rng.randf_range(0.28, 0.74)
		field.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), position_in_sky))
		field.set_instance_color(i, Color(tint, brightness))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = field
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star_view.add_child(stars)

	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	lens.shader = ECLIPSE
	lens.set_shader_parameter("star_field", star_view.get_texture())
	var background := MeshInstance3D.new()
	background.mesh = quad
	background.material_override = lens
	background.extra_cull_margin = 1024.0
	background.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(background)
	get_viewport().size_changed.connect(_resize_star_buffer)
	_resize_star_buffer()


func _resize_star_buffer() -> void:
	star_view.size = Vector2i(get_viewport().get_visible_rect().size)


func _build_motes() -> void:
	var particles := GPUParticles3D.new()
	particles.amount = 560
	particles.explosiveness = 1.0
	particles.lifetime = 52.0
	particles.preprocess = 1.0
	particles.local_coords = true
	particles.visibility_aabb = AABB(Vector3(-10, -10, -10), Vector3(20, 20, 20))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process_shader := ShaderMaterial.new()
	process_shader.shader = ORBITS
	particles.process_material = process_shader
	var mote := QuadMesh.new()
	mote.size = Vector2(0.037, 0.037)
	var light := ShaderMaterial.new()
	light.shader = STARS
	mote.material = light
	particles.draw_pass_1 = mote
	add_child(particles)


func _build_interface() -> void:
	var latin_serif := SystemFont.new()
	latin_serif.font_names = PackedStringArray(["Baskerville", "Georgia", "Liberation Serif", "Noto Serif"])
	title_fonts = [
		_read_font("res://assets/fonts/NotoSerifTC-Game.otf"),
		latin_serif,
		_read_font("res://assets/fonts/NotoSerifJP-Game.otf"),
		_read_font(ASSETS + "fonts/NotoSerifSC-Showcase.ttf"),
	]

	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(stage)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(menu)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_place_label(title, menu, Vector2(115, 211), 87, Color("#f4e6cf"))
	title.add_theme_constant_override("line_spacing", -12)
	_place_label(subtitle, menu, Vector2(120, 434), 28, Color("#e1c7a4"))
	_place_label(shortcuts, menu, Vector2(121, 820), 18, Color("#a8947e"))

	var rule := ColorRect.new()
	rule.color = Color("#ac82558c")
	rule.position = Vector2(121, 492)
	rule.size = Vector2(173, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(rule)

	var actions: Array[Callable] = [
		begin_dive, _show_act_choices,
		_toggle_sound, func() -> void: get_tree().quit(),
	]
	for i in actions.size():
		var button := Button.new()
		_style_action(button, 30 if i == 0 else 24)
		button.position = Vector2(120, 518 + i * 52)
		button.size = Vector2(260, 46)
		button.pressed.connect(actions[i])
		menu.add_child(button)
		action_buttons.append(button)

	act_panel.position = Vector2(391, 567)
	act_panel.add_theme_constant_override("separation", 5)
	menu.add_child(act_panel)
	act_panel.hide()
	for i in 3:
		var button := Button.new()
		_style_action(button, 22)
		button.custom_minimum_size = Vector2(213, 43)
		button.pressed.connect(_choose_act.bind(i))
		act_panel.add_child(button)
		act_buttons.append(button)

	fade.color = Color("#05070d00")
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(fade)
	overlay.add_child(arrival)
	arrival.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrival.hide()
	arrival.modulate.a = 0.0
	_place_label(arrival_title, arrival, Vector2(0, 343), 75, Color("#f4e6cf"))
	arrival_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrival_title.size.x = 1600
	_style_action(return_button, 25)
	return_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	return_button.position = Vector2(665, 476)
	return_button.size = Vector2(270, 54)
	return_button.pressed.connect(return_to_title)
	arrival.add_child(return_button)

	get_viewport().size_changed.connect(_resize_interface)
	_resize_interface()
	_refresh_copy()


func _read_font(path: String) -> FontFile:
	var font := FontFile.new()
	var result := font.load_dynamic_font(path)
	assert(result == OK, "Could not load title font %s: %s" % [path, error_string(result)])
	return font


func _resize_interface() -> void:
	var dimensions := get_viewport().get_visible_rect().size
	var design := Vector2(1600, 900)
	var ratio := minf(dimensions.x / design.x, dimensions.y / design.y)
	for surface in [stage, arrival]:
		surface.scale = Vector2.ONE * ratio
		surface.position = (dimensions - design * ratio) * 0.5


func _place_label(label: Label, parent: Control, place: Vector2, points: int, ink: Color) -> void:
	label.position = place
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_shadow_color", Color("#160f10d9"))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)


func _style_action(button: Button, points: int) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", points)
	button.add_theme_color_override("font_color", Color("#d8b58a"))
	button.add_theme_color_override("font_hover_color", Color("#fff1d1"))
	button.add_theme_color_override("font_focus_color", Color("#fff1d1"))
	button.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	var empty := StyleBoxEmpty.new()
	for style in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(style, empty)
	var hairline := ColorRect.new()
	hairline.name = "Underline"
	hairline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hairline.color = Color("#cda46a72")
	button.add_child(hairline)
	button.resized.connect(_layout_underline.bind(button))
	button.mouse_entered.connect(_glow_action.bind(button, true))
	button.mouse_exited.connect(_glow_action.bind(button, false))
	button.focus_entered.connect(_glow_action.bind(button, true))
	button.focus_exited.connect(_glow_action.bind(button, false))


func _layout_underline(button: Button) -> void:
	var line := button.get_node("Underline") as ColorRect
	var font := button.get_theme_font("font")
	var width := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		button.get_theme_font_size("font_size")).x
	line.size = Vector2(width, 1)
	line.position = Vector2((button.size.x - width) * 0.5 if button == return_button else 0.0,
		button.size.y - 5.0)


func _glow_action(button: Button, active: bool) -> void:
	var line := button.get_node("Underline") as ColorRect
	var light := Color("#ffe6a8") if active else Color("#cda46a72")
	create_tween().tween_property(line, "color", light, 0.18)


func _refresh_copy() -> void:
	var strings: Array = COPY[locale_index]
	var font := title_fonts[locale_index]
	for label in [title, subtitle, shortcuts, arrival_title]:
		label.add_theme_font_override("font", font)
	for button in action_buttons + act_buttons + [return_button]:
		button.add_theme_font_override("font", font)
	title.text = strings[0].replace(" CLOUDS", "\nCLOUDS") if locale_index == 1 else strings[0].replace("：", "：\n")
	title.add_theme_font_size_override("font_size", 87 if locale_index != 1 else 81)
	subtitle.text = strings[1]
	for i in action_buttons.size():
		action_buttons[i].text = strings[i + 2]
	if muted:
		action_buttons[2].text += " · " + strings[10]
	for i in act_buttons.size():
		act_buttons[i].text = ["I", "II", "III"][i] + "   " + strings[i + 6]
	arrival_title.text = strings[act_index + 6]
	return_button.text = strings[9]
	shortcuts.text = "L  " + strings[11] + "       1–4  " + strings[12]
	for button in action_buttons + act_buttons + [return_button]:
		_layout_underline(button)


func _choose_act(index: int) -> void:
	act_index = index
	act_panel.hide()
	_refresh_copy()
	begin_dive()


func _show_act_choices() -> void:
	if hosted:
		act_picker_requested.emit()
	else:
		act_panel.visible = not act_panel.visible


func _toggle_sound() -> void:
	muted = not muted
	overture.set_muted(muted)
	_refresh_copy()
