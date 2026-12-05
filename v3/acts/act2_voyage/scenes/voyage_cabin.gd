extends Node3D

const WOOD := preload("res://v3/acts/act2_voyage/shaders/mahogany.gdshader")
const LIMB_ARCSEC := [0.00, 0.87, 1.75]
const DETENT_TRAVEL := 0.125
const LENS_TRAVEL := 0.018
const ARCSEC_PER_CHART_UNIT := 3000.0
const SOLAR_RADIUS_UNITS := 0.314
const DISPLAY_GAIN := 400.0
# Dyson, Eddington and Davidson, Table I: x, y (50 arcminutes) and photographic magnitude.
const HYADES := [
	Vector3(0.026, -0.200, 7.0), Vector3(1.079, -0.328, 5.8), Vector3(0.348, 0.360, 5.5),
	Vector3(0.334, 0.472, 4.5), Vector3(-0.160, -1.107, 6.0), Vector3(-0.587, 1.099, 4.5),
	Vector3(-0.707, -0.864, 7.0), Vector3(-0.727, -1.040, 7.0), Vector3(-0.483, -1.303, 7.0),
	Vector3(0.860, 1.321, 5.5), Vector3(-1.261, -0.160, 5.5), Vector3(-1.311, -0.918, 5.5),
	Vector3(0.089, 1.007, 8.0),
]

@export var reduced_motion := false
var detent := 0
var _sea_time := 0.0
var _leaning := false
var _dragging := false
var _grab_offset := 0.0
var _serif := SystemFont.new()

@onready var _ship: Node3D = %Ship
@onready var _seat: Camera3D = %Seat
@onready var _comparator: Node3D = %Comparator
@onready var _selector: Node3D = get_node("%Comparator/Selector")
@onready var _carriage: Node3D = get_node("%Comparator/Carriage")
@onready var _outer: Node3D = get_node("%Lamp/OuterGimbal")
@onready var _inner: Node3D = get_node("%Lamp/OuterGimbal/InnerGimbal")
@onready var _plate: ShaderMaterial = %StarPlate.material_override
@onready var _waves: ShaderMaterial = %Atlantic.material_override
@onready var _spray: GPUParticles3D = %Spindrift


func _ready() -> void:
	var settings := ConfigFile.new()
	settings.load(GameSettings.settings_path())
	reduced_motion = reduced_motion or bool(settings.get_value("ui", "reduced_motion", false)) \
		or OS.get_cmdline_user_args().has("--reduced-motion")
	_serif.font_names = PackedStringArray(["Times New Roman", "Liberation Serif"])
	build_cabin()
	%Atlantic.mesh = build_ocean_mesh()
	%Atlantic.extra_cull_margin = 1.0
	build_lamp()
	%PortLight.look_at(Vector3(-0.32, 0.81, -0.31))
	_plate.set_shader_parameter("stars", PackedVector3Array(HYADES))
	set_detent(0)
	set_seat()
	step_motion(0.0)


func _process(delta: float) -> void:
	step_motion(delta)


func step_motion(delta: float) -> void:
	_spray.speed_scale = 0.0 if reduced_motion else 1.0
	_spray.visible = not reduced_motion
	if reduced_motion:
		_ship.rotation = Vector3.ZERO
		_outer.rotation.x = 0.0
		_inner.rotation.z = 0.0
		return
	_sea_time += delta
	var pitch := 0.019 * sin(_sea_time * 0.80 + 0.26)
	var roll := 0.039 * sin(_sea_time * 0.65) + 0.006 * sin(_sea_time * 1.28)
	_ship.rotation = Vector3(pitch, 0.0, roll)
	_outer.rotation.x = -pitch * 0.87 + 0.004 * sin(_sea_time * 1.18)
	_inner.rotation.z = -roll * 0.86 + 0.006 * sin(_sea_time * 1.12)
	_waves.set_shader_parameter("sea_time", _sea_time)


func deflection_at_radius(radius_in_solar_radii: float) -> float:
	return LIMB_ARCSEC[detent] / radius_in_solar_radii


func set_detent(index: int) -> void:
	detent = clampi(index, 0, LIMB_ARCSEC.size() - 1)
	_selector.position.x = (detent - 1) * DETENT_TRAVEL
	_carriage.position.x = (detent - 1) * LENS_TRAVEL
	_plate.set_shader_parameter("lens_center_x", _carriage.position.x)
	_plate.set_shader_parameter("scaled_deflection", deflection_at_radius(1.0)
		* DISPLAY_GAIN * SOLAR_RADIUS_UNITS / ARCSEC_PER_CHART_UNIT)


func set_seat() -> void:
	if _leaning:
		_seat.position = Vector3(0.251, 1.207, -0.189)
		_seat.look_at(_ship.to_global(Vector3(0.294, 0.895, -0.698)))
	else:
		_seat.position = Vector3(-0.065, 1.376, 0.587)
		_seat.look_at(_ship.to_global(Vector3(-0.073, 1.146, -1.145)))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_SPACE and event.pressed and not event.echo:
		_leaning = not _leaning
		_dragging = false
		set_seat()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_dragging = false
		return
	var mouse := event as InputEventMouse
	if mouse == null or (mouse is InputEventMouseMotion and not _dragging):
		return

	var inverse := _comparator.global_transform.affine_inverse()
	var origin: Vector3 = inverse * _seat.project_ray_origin(mouse.position)
	var direction: Vector3 = inverse.basis * _seat.project_ray_normal(mouse.position)
	var hit: Variant = Plane(Vector3.UP, 0.12).intersects_ray(origin, direction)
	if hit == null:
		return
	var point: Vector3 = hit
	if mouse is InputEventMouseMotion:
		set_detent(roundi((point.x - _grab_offset) / DETENT_TRAVEL) + 1)
	elif mouse is InputEventMouseButton and mouse.pressed and absf(point.x) < 0.25 and absf(point.z) < 0.26:
		match mouse.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				set_detent(detent + 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				set_detent(detent - 1)
			MOUSE_BUTTON_LEFT:
				if Vector2(point.x - _selector.position.x, point.z - 0.218).length() < 0.036:
					_dragging = true
					_grab_offset = point.x - _selector.position.x


func build_ocean_mesh() -> ArrayMesh:
	# A dense patch under the window grows into wide quads beyond the swells.
	const SIDE := 161
	var points := PackedVector3Array()
	points.resize(SIDE * SIDE)
	var indices := PackedInt32Array()
	for row in SIDE:
		var z := 2.8 * sinh((row - 80) * 6.65 / 80.0)
		for column in SIDE:
			var x := 2.8 * sinh((column - 80) * 6.65 / 80.0)
			var i := row * SIDE + column
			points[i] = Vector3(x, 0.0, z)
			if row < SIDE - 1 and column < SIDE - 1:
				indices.append_array(PackedInt32Array([i, i + 1, i + SIDE, i + 1, i + SIDE + 1, i + SIDE]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func build_cabin() -> void:
	var mahogany := wood(Color(0.29, 0.172, 0.116), false)
	var rail := wood(Color(0.229, 0.132, 0.088), false)
	var panel := wood(Color(0.273, 0.194, 0.148), true)
	var dark_panel := wood(Color(0.236, 0.156, 0.112), true)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.57, 0.43, 0.25)
	brass.metallic = 0.64
	brass.roughness = 0.37
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color(0.238, 0.211, 0.168)
	enamel.roughness = 0.63

	var port: Node3D = %Porthole
	var reveal := MeshInstance3D.new()
	reveal.name = "Bored bulkhead"
	reveal.mesh = bored_panel()
	reveal.material_override = panel
	_ship.add_child(reveal)
	reveal.position = Vector3(port.position.x, port.position.y, -1.157)
	box("Plank below porthole", Vector3(-0.49, 0.501, -1.19), Vector3(0.84, 1.002, 0.066), panel)
	box("Plank above porthole", Vector3(-0.49, 2.16, -1.19), Vector3(0.84, 0.62, 0.066), panel)
	box("Port bulkhead", Vector3(-1.20, 1.23, -1.19), Vector3(0.58, 2.46, 0.066), dark_panel)
	for i in 5:
		var width := 0.314
		var x := -0.07 + width * i
		box("Bulkhead board", Vector3(x + width * 0.5, 1.23, -1.19),
			Vector3(width, 2.46, 0.066), panel if i % 2 == 0 else dark_panel)
		box("Vertical bead", Vector3(x, 1.23, -1.151), Vector3(0.019, 2.46, 0.019), rail)
	box("Port return", Vector3(-1.47, 1.23, 0.23), Vector3(0.08, 2.46, 2.86), dark_panel)
	box("Starboard return", Vector3(1.48, 1.23, 0.23), Vector3(0.08, 2.46, 2.86), panel)
	box("Deckhead", Vector3(0.0, 2.44, 0.23), Vector3(3.03, 0.08, 2.86), dark_panel)
	box("Deck", Vector3(0.0, -0.08, 0.23), Vector3(3.03, 0.15, 2.86), dark_panel)
	box("Upper bulkhead trim", Vector3(0.0, 2.10, -1.14), Vector3(2.96, 0.052, 0.044), rail)

	box("Desk top", Vector3(-0.087, 0.787, -0.729), Vector3(1.83, 0.073, 0.841), mahogany)
	box("Front molding", Vector3(-0.087, 0.805, -0.301), Vector3(1.83, 0.032, 0.022), rail)
	box("Back fiddle", Vector3(-0.087, 0.862, -1.122), Vector3(1.83, 0.085, 0.034), rail)
	for x in [-0.985, 0.811]:
		box("Side fiddle", Vector3(x, 0.850, -0.72), Vector3(0.033, 0.053, 0.81), rail)
		box("Desk end", Vector3(x, 0.380, -0.73), Vector3(0.049, 0.746, 0.78), mahogany)
	box("Drawer apron", Vector3(-0.087, 0.699, -0.333), Vector3(1.79, 0.117, 0.041), rail)
	for x in [-0.67, -0.085, 0.50]:
		box("Drawer face", Vector3(x, 0.700, -0.308), Vector3(0.556, 0.092, 0.024), mahogany)
		box("Drawer pull", Vector3(x, 0.698, -0.286), Vector3(0.082, 0.013, 0.021), brass)

	box("Ship plaque", Vector3(0.385, 1.595, -1.138), Vector3(0.401, 0.113, 0.024), enamel)
	engrave(_ship, "R.M.S. ANSELM", Vector3(0.385, 1.615, -1.124), 0.00084)
	engrave(_ship, "LIVERPOOL  ·  MARCH 1919", Vector3(0.385, 1.573, -1.124), 0.00051)
	for i in LIMB_ARCSEC.size():
		var names := ["FLAT", "NEWTON", "EINSTEIN"]
		engrave(_comparator, "%s  %.2f″" % [names[i], LIMB_ARCSEC[i]],
			Vector3((i - 1) * DETENT_TRAVEL, 0.039, 0.237), 0.00047)
	engrave(_comparator, "HYADES  /  LIMB DEFLECTION  /  SHIFTS ×400",
		Vector3(0, 0.016, 0.237), 0.00040)
	box("Instructions slip", Vector3(-0.39, 0.826, -0.515), Vector3(0.317, 0.003, 0.135), enamel)
	engrave(_ship, "RECONSTRUCTION", Vector3(-0.39, 0.828, -0.548), 0.00041, true)
	engrave(_ship, "DRAG LEVER OR SCROLL · SPACE TO LEAN", Vector3(-0.39, 0.828, -0.516), 0.00039, true)
	engrave(_ship, "0.87″  NEWTONIAN-STYLE PREDICTION", Vector3(-0.39, 0.828, -0.484), 0.00039, true)


func build_lamp() -> void:
	var filament := SphereMesh.new()
	filament.radius = 0.007
	filament.height = 0.038
	var warm_glass := StandardMaterial3D.new()
	warm_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warm_glass.albedo_color = Color(1.0, 0.72, 0.31)
	warm_glass.emission_enabled = true
	warm_glass.emission = Color(1.0, 0.45, 0.12)
	warm_glass.emission_energy_multiplier = 2.6
	filament.material = warm_glass
	var wick := MeshInstance3D.new()
	wick.mesh = filament
	wick.position.y = 0.050
	wick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inner.add_child(wick)
	var light := OmniLight3D.new()
	light.position = Vector3(0.012, 0.050, 0.022)
	light.light_color = Color(1.0, 0.74, 0.48)
	light.light_energy = 1.35
	light.omni_range = 1.72
	light.omni_attenuation = 1.5
	light.shadow_enabled = true
	_inner.add_child(light)


func bored_panel() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 96:
		var a := Vector2.from_angle(TAU * i / 96.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 96.0)
		var outside_a := a * (0.42 / maxf(absf(a.x), absf(a.y)))
		var outside_b := b * (0.42 / maxf(absf(b.x), absf(b.y)))
		var inside_a := a * 0.315
		var inside_b := b * 0.315
		for point in [outside_a, inside_a, inside_b, outside_a, inside_b, outside_b]:
			surface.set_normal(Vector3.BACK)
			surface.add_vertex(Vector3(point.x, point.y, 0.0))
	return surface.commit()


func wood(color: Color, upright: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WOOD
	material.set_shader_parameter("varnish", color)
	material.set_shader_parameter("upright", upright)
	return material


func box(label: String, at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	piece.material_override = material
	piece.position = at
	_ship.add_child(piece)


func engrave(parent: Node3D, words: String, at: Vector3, size: float, flat := false) -> void:
	var inscription := Label3D.new()
	inscription.text = words
	inscription.font = _serif
	inscription.font_size = 32
	inscription.pixel_size = size
	inscription.position = at
	inscription.outline_size = 0
	inscription.modulate = Color(0.68, 0.61, 0.48)
	inscription.double_sided = false
	if flat:
		inscription.rotation.x = -PI / 2.0
	parent.add_child(inscription)
