extends Node3D

const EXHIBITS := preload("res://v3/showcases/epilogue_museum/exhibits.gd")
const COPY := preload("res://v3/showcases/epilogue_museum/plaques.gd")
const INTERFACE := preload("res://v3/showcases/epilogue_museum/museum_interface.gd")
const SCORE := preload("res://v3/showcases/epilogue_museum/score.gd")
const STOPS_LONGITUDE := [.1218, -2.9916, -16.925, 7.416, -40.35, -.1276]
const FILM_NAMES := ["gallery", "voyages", "the_times", "milestones", "glass_plates"]
const GLOBE := Vector3(-2.98, 0, 0)
const NEWSPAPER := Vector3(2.98, 0, 0)
const CABINET := Vector3(-2.66, 0, -6.30)
const PLATES := Vector3(2.66, 0, -6.30)
const TOUR_SECONDS := SCORE.CHORD_SECONDS

# Position, optical axis target, vertical field of view, and half-width of focus.
const VIEWS := [
	[Vector3(0, 2.72, 6.83), Vector3(0, 2.52, -6.40), 46.0, 7.4],
	[Vector3(-1.52, 2.33, 3.00), Vector3(-2.98, 1.76, -.03), 42.0, .57],
	[Vector3(3.30, 2.85, 1.64), Vector3(2.98, 1.52, .04), 41.0, .51],
	[Vector3(-2.38, 2.15, -2.72), Vector3(-2.66, 2.00, -6.22), 35.0, .40],
	[Vector3(2.17, 1.94, -2.78), Vector3(2.66, 1.80, -6.11), 37.0, .40],
]

var camera := Camera3D.new()
var lens := CameraAttributesPractical.new()
var score := SCORE.new()
var hud := INTERFACE.new()
var preset_index := 0
var locale := "zh_TW"
var stop_index := 0
var tour_running := false
var rotor: Node3D
var markers: Array[MeshInstance3D] = []
var active_marker := StandardMaterial3D.new()
var idle_marker := StandardMaterial3D.new()

var view_target := Vector3.ZERO
var focus_width := 0.0
var target_yaw := 0.0
var drag_yaw := 0.0
var dragging := false
var drag_distance := 0.0
var drag_start_stop := 0
var tour_time := 0.0
var title_engraving: Label3D
var engravings: Array[Label3D] = []


func _ready() -> void:
	_build_room()
	_light_room()
	camera.attributes = lens
	camera.near = .07
	camera.far = 34.0
	lens.dof_blur_far_enabled = true
	lens.dof_blur_near_enabled = true
	lens.dof_blur_far_transition = 2.6
	lens.dof_blur_near_transition = 1.6
	lens.dof_blur_amount = .18
	add_child(camera)
	camera.make_current()
	add_child(score)
	add_child(hud)
	hud.preset_requested.connect(select_preset)
	hud.locale_requested.connect(cycle_locale)
	hud.tour_requested.connect(toggle_tour)
	hud.stop_requested.connect(focus_next_stop)
	select_preset(0, true)
	_select_stop(0)
	rotor.rotation.y = target_yaw


func select_preset(index: int, immediate := false) -> void:
	preset_index = index
	tour_time = 0.0
	if index != 1:
		dragging = false
	_update_camera(1.0 if immediate else 0.0)
	_refresh_plaques()


func cycle_locale() -> void:
	var index := (COPY.LOCALES.find(locale) + 1) % COPY.LOCALES.size()
	set_showcase_locale(COPY.LOCALES[index])


func set_showcase_locale(language: String) -> void:
	locale = language
	_refresh_plaques()


func focus_next_stop() -> void:
	if preset_index != 1:
		select_preset(1)
		return
	_select_stop((stop_index + 1) % markers.size())


func toggle_tour() -> void:
	tour_running = not tour_running
	tour_time = 0.0
	if tour_running:
		score.start()
		if preset_index == 1:
			_select_stop(0)
	else:
		score.stop()
	_refresh_plaques()


func _process(delta: float) -> void:
	var damp := 1.0 - exp(-delta * 2.7)
	_update_camera(damp)
	rotor.rotation.y = lerp_angle(rotor.rotation.y, target_yaw + drag_yaw, damp)
	if tour_running:
		var previous := tour_time
		tour_time += delta
		if tour_time >= TOUR_SECONDS:
			select_preset((preset_index + 1) % VIEWS.size())
			if preset_index == 1:
				_select_stop(0)
		elif preset_index == 1 and floori(previous / 1.8) != floori(tour_time / 1.8):
			_select_stop(mini(floori(tour_time / 1.8), markers.size() - 1))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				select_preset(event.keycode - KEY_1)
			KEY_G:
				focus_next_stop()
			KEY_L:
				cycle_locale()
			KEY_SPACE:
				toggle_tour()
			KEY_ESCAPE:
				get_tree().quit()

	if preset_index != 1:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if get_viewport().gui_get_hovered_control() is Button:
				return
			dragging = true
			drag_distance = 0.0
			drag_start_stop = stop_index
		elif dragging:
			dragging = false
			target_yaw += drag_yaw
			drag_yaw = 0.0
			if drag_start_stop != stop_index:
				_orient_to_stop()
	if dragging and event is InputEventMouseMotion:
		drag_yaw += event.relative.x * .009
		drag_distance += absf(event.relative.x)
		while drag_distance >= 92.0:
			drag_distance -= 92.0
			_select_stop((stop_index + 1) % markers.size())


func _update_camera(weight: float) -> void:
	var view: Array = VIEWS[preset_index]
	camera.position = camera.position.lerp(view[0], weight)
	view_target = view_target.lerp(view[1], weight)
	if weight > 0.0:
		camera.look_at(view_target, Vector3.UP)
	camera.fov = lerpf(camera.fov, view[2], weight)
	focus_width = lerpf(focus_width, view[3], weight)
	var distance := camera.position.distance_to(view_target)
	lens.dof_blur_near_distance = maxf(camera.near, distance - focus_width)
	lens.dof_blur_far_distance = distance + focus_width


func _select_stop(index: int) -> void:
	markers[stop_index].material_override = idle_marker
	markers[stop_index].scale = Vector3.ONE
	stop_index = index
	markers[index].material_override = active_marker
	markers[index].scale = Vector3.ONE * 1.85
	if not dragging:
		_orient_to_stop()
	_refresh_plaques()


func _orient_to_stop() -> void:
	var viewer: Vector3 = VIEWS[1][0] - GLOBE
	target_yaw = atan2(viewer.x, viewer.z) - deg_to_rad(STOPS_LONGITUDE[stop_index])
	drag_yaw = 0.0


func _refresh_plaques() -> void:
	hud.update_copy(locale, preset_index, stop_index, tour_running)
	var entries: Array = COPY.ENTRIES[locale]
	title_engraving.text = entries[0][1]
	for i in range(engravings.size()):
		engravings[i].text = entries[i + 1][0]


func _build_room() -> void:
	_install("hall", Vector3.ZERO)
	var globe := _install("globe", GLOBE)
	rotor = globe.find_child("Rotor", true, false) as Node3D
	idle_marker.albedo_color = Color("#e0aa5c")
	idle_marker.metallic = .62
	idle_marker.roughness = .38
	active_marker.albedo_color = Color("#ffe6a2")
	active_marker.emission_enabled = true
	active_marker.emission = Color("#ffac41")
	active_marker.emission_energy_multiplier = 4.0
	for i in range(STOPS_LONGITUDE.size()):
		var marker := rotor.find_child("Stop%d" % i, true, false) as MeshInstance3D
		marker.material_override = idle_marker
		markers.append(marker)
	_install("newspaper", NEWSPAPER)
	_install("medals", CABINET)
	_install("plates", PLATES)
	title_engraving = _engraving(Vector3(0, 3.08, -11.23), .0115)
	var wall_subtitle := _engraving(Vector3(0, 2.57, -11.22), .0058)
	wall_subtitle.text = "R O Y A L   A S T R O N O M I C A L   G A L L E R Y"
	engravings.append(_engraving(GLOBE + Vector3(0, .23, .594), .0025))
	engravings.append(_engraving(NEWSPAPER + Vector3(0, .24, .474), .0025))
	engravings.append(_engraving(CABINET + Vector3(0, 1.035, .467), .0037))
	engravings.append(_engraving(PLATES + Vector3(0, .91, .419), .0037))
	for i in range(4):
		var a := i * TAU / 4.0
		var stamp := _engraving(Vector3(sin(a) * 1.25, .055, -2.3 - 1.25 * cos(a)), .0033)
		stamp.rotation.x = -PI / 2.0
		stamp.text = ["N", "E", "S", "W"][i]


func _install(model: String, location: Vector3) -> Node3D:
	var instance := EXHIBITS.instantiate(model)
	instance.position = location
	add_child(instance)
	return instance


func _engraving(location: Vector3, scale: float) -> Label3D:
	var engraving := Label3D.new()
	engraving.font = hud.serif
	engraving.font_size = 56
	engraving.pixel_size = scale
	engraving.modulate = Color("#e2bd79")
	engraving.outline_modulate = Color("#1b1110")
	engraving.outline_size = 3
	engraving.position = location
	add_child(engraving)
	return engraving


func _light_room() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#0b1322")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a6b9d8")
	environment.ambient_light_energy = .35
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.10
	environment.ssao_enabled = true
	environment.ssao_radius = .85
	environment.ssao_intensity = 1.05
	environment.glow_enabled = true
	environment.glow_intensity = .42
	environment.glow_bloom = .04
	environment.glow_hdr_threshold = 1.18
	world.environment = environment
	add_child(world)

	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, 3.0, -2)
	probe.size = Vector3(9.5, 6.2, 18.2)
	probe.box_projection = true
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.intensity = .65
	add_child(probe)
	for z in [6.42, 2.77, -.88, -4.53, -8.18]:
		for x in [-4.22, 4.22]:
			_omni(Vector3(x, 2.81, z), Color("#ffaa5d"), 1.72, 4.0)
	for z in [.95, -2.7, -6.35, -10.00]:
		_spot(Vector3(4.55, 4.02, z), Vector3(-1.20, .25, z - 2.1),
			Color("#90b7ff"), 2.75, 9.6, 39.0)
	for z in [2.5, -4.4, -9.1]:
		_omni(Vector3(0, 5.45, z), Color("#ffd398"), 1.45, 6.8)

	_spot(Vector3(-1.16, 4.49, 1.58), GLOBE + Vector3(0, 1.56, 0), Color("#ffd4a0"), 4.5, 7.0, 34.0, true)
	_spot(Vector3(3.7, 3.95, 1.74), NEWSPAPER + Vector3(0, 1.47, 0), Color("#ffe2b3"), 3.25, 5.7, 31.0, true)
	_spot(Vector3(-2.1, 3.83, -4.78), CABINET + Vector3(0, 2.04, .28), Color("#ffcc91"), 3.7, 5.0, 40.0, true)
	_spot(Vector3(1.15, 3.85, -4.93), PLATES + Vector3(0, 1.8, .10), Color("#ffe4be"), 2.4, 6.0, 39.0)
	_spot(Vector3(0, 5.06, -8.66), Vector3(0, 3.06, -11.2), Color("#ffd7a2"), 2.9, 6.0, 35.0)


func _omni(location: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = location
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)


func _spot(location: Vector3, target: Vector3, color: Color, energy: float,
		reach: float, angle: float, shadow := false) -> void:
	var light := SpotLight3D.new()
	light.position = location
	light.light_color = color
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = angle
	light.shadow_enabled = shadow
	add_child(light)
	light.look_at(target)
