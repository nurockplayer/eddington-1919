extends Node3D

const NEGATIVE := preload("assets/eclipse_negative.png")
const PORTRAIT := preload("assets/anonymous_portrait.jpg")
const PROJECTION_SHADER := preload("screen.gdshader")
const REFLECTOR_SHADER := preload("louvre_reflector.gdshader")
const Audience := preload("audience.gd")
const PlayerHand := preload("res://v3/assets/player_hand/player_hand.tscn")
const METAL_NORMAL := preload("res://v3/acts/act2_voyage/assets/metal_nor_gl.jpg")
const METAL_ROUGHNESS := preload("res://v3/acts/act2_voyage/assets/metal_rough.jpg")
const WOOL_DIFFUSE := preload("res://v3/acts/act2_voyage/assets/wool_diffuse.jpg")
const WOOL_NORMAL := preload("res://v3/acts/act2_voyage/assets/wool_nor_gl.jpg")
const TIMBER_DIFFUSE := preload("res://slice3d/assets/wood/wood_table_large_diff_2k.jpg")
const TIMBER_NORMAL := preload("res://slice3d/assets/wood/wood_table_large_nor_gl_2k.jpg")
const TIMBER_ROUGHNESS := preload("res://slice3d/assets/wood/wood_table_large_rough_2k.jpg")

const SCREEN := Vector3(-2.53, 2.83, -5.74)
const SCREEN_SIDE := 3.62
const PORTRAIT_CENTER := Vector3(0.0, 3.21, -6.70)
const WIDE_AIM := Vector3(-0.78, 1.87, -5.74)
const SLIDE_WIDTH := 0.08255 # Two 3¼-inch glass panes and a paper binding.
const SLIDE_HELD := Vector3(0.184, 0.009, -0.066)
const SLIDE_SEATED := Vector3(0.0, 0.0, -0.084)
const PINCH := Vector3(SLIDE_WIDTH * 0.5 - 0.002, 0.003, 0)
const SEATING_SECONDS := 1.70
const CHANGE_SECONDS := 2.85
const SCREEN_ENERGY := 0.62
const SIDE_SPILL_LAYER := 1 << 2
const FLOOR_RETURN_LAYER := 1 << 3

var meter_points: Dictionary[String, Vector3] = {}
var _finishes: Dictionary[String, StandardMaterial3D]
var _projection: ShaderMaterial
var _slide: Node3D
var _hand: Node3D
var _grip_basis := Basis.looking_at(Vector3(-0.86, 0.15, -0.49), Vector3(0.0, 0.55, 1.0))


func _build_hall() -> void:
	_build_finishes()
	$Seat.look_at(WIDE_AIM)
	_build_room()
	_build_platform()
	_build_lantern()
	_show_slide_change(0.0)


func _build_finishes() -> void:
	_finishes = {
		"plaster": _finish(Color("#bdb8ad"), 0.92),
		"moulding": _finish(Color("#b3aea4"), 0.90),
		"timber": _finish(Color("#73635b"), 0.57, 0.0, TIMBER_DIFFUSE, TIMBER_NORMAL, TIMBER_ROUGHNESS),
		"rail": _finish(Color("#594b40"), 0.52, 0.0, TIMBER_DIFFUSE, TIMBER_NORMAL, TIMBER_ROUGHNESS),
		"cushion": _finish(Color("#64443b"), 0.89, 0.0, WOOL_DIFFUSE, WOOL_NORMAL),
		"iron": _finish(Color("#343738"), 0.49, 0.36, null, METAL_NORMAL, METAL_ROUGHNESS),
		"steel": _finish(Color("#545654"), 0.45, 0.45, null, METAL_NORMAL, METAL_ROUGHNESS),
		"brass": _finish(Color(0.745, 0.588, 0.333), 0.39, 0.68, null, METAL_NORMAL, METAL_ROUGHNESS),
		"gilt": _finish(Color("#8a7451"), 0.67, 0.28, null, METAL_NORMAL),
		"shade": _finish(Color("#8c897d"), 0.59),
		"paper": _finish(Color("#282827"), 0.84),
		"portrait": _finish(Color.WHITE, 0.94, 0.0, PORTRAIT),
		"cloth": _finish(Color("#a0a2a0"), 1.0),
	}
	_finishes.timber.uv1_scale = Vector3(3, 1, 1)
	_finishes.rail.clearcoat_enabled = true
	_finishes.rail.clearcoat = 0.19


func _build_room() -> void:
	# Interior dimensions from the Meeting Room plan, 45 × 36 ft.
	_box(self, Vector3(0, -0.10, 0), Vector3(11, 0.20, 13.7),
		_finishes.timber).layers |= Audience.SPILL_LAYER | FLOOR_RETURN_LAYER
	_box(self, Vector3(0, 5.14, 0), Vector3(11, 0.16, 13.7), _finishes.plaster)
	for side in [-1.0, 1.0]:
		_box(self, Vector3(0, 2.54, side * 6.86), Vector3(11, 5.08, 0.20), _finishes.plaster)
		_box(self, Vector3(side * 5.51, 2.54, 0), Vector3(0.20, 5.08, 13.7),
			_finishes.plaster).layers |= SIDE_SPILL_LAYER
		_box(self, Vector3(side * 5.37, 0.17, 0), Vector3(0.09, 0.34, 13.5), _finishes.moulding)
		_box(self, Vector3(side * 5.28, 4.88, 0), Vector3(0.42, 0.32, 13.5), _finishes.moulding)
		for z in [-4.27, -1.40, 1.47, 4.34]:
			_column(side * 4.74, z)
		for z in [-5.55, -2.84, 0.03, 2.90, 5.77]:
			_framed_portrait(Vector3(side * 5.38, 2.68, z), Vector2(0.89, 1.12), -side * PI / 2.0)

	for x in [-4.55, -1.55, 1.55, 4.55]:
		_box(self, Vector3(x, 4.98, 0), Vector3(0.31, 0.22, 13.5), _finishes.moulding)
		_box(self, Vector3(x, 4.85, 0), Vector3(0.20, 0.08, 13.5), _finishes.plaster)
	for z in [-5.55, -2.78, 0.0, 2.78, 5.55]:
		_box(self, Vector3(0, 4.98, z), Vector3(10.6, 0.22, 0.32), _finishes.moulding)
		_box(self, Vector3(0, 4.85, z), Vector3(10.6, 0.08, 0.20), _finishes.plaster)
	var fittings := Node3D.new()
	fittings.name = "CeilingFittings"
	add_child(fittings)
	for z in [-4.16, -1.39, 1.39, 4.16]:
		_cylinder(fittings, Vector3(0, 4.98, z), 0.15, 0.19, 0.12, _finishes.gilt)
		_cylinder(fittings, Vector3(0, 4.72, z), 0.017, 0.017, 0.44, _finishes.gilt)
		_cylinder(fittings, Vector3(0, 4.47, z), 0.11, 0.27, 0.11, _finishes.shade)
		_cylinder(fittings, Vector3(0, 4.40, z), 0.26, 0.21, 0.035, _finishes.gilt)
	for fitting: MeshInstance3D in fittings.get_children():
		fitting.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var seating := Node3D.new()
	add_child(seating)
	for row in 8:
		var z := -3.50 + 1.11 * row
		for side in [-1.0, 1.0]:
			_bench(seating, side * 2.92, z)
	for part: MeshInstance3D in seating.get_children():
		part.layers |= Audience.SPILL_LAYER | FLOOR_RETURN_LAYER

	var audience := Audience.new()
	audience.build()
	add_child(audience)
	for figure: Dictionary in audience.figures:
		if figure.row == 6 and figure.inner and figure.right:
			meter_points["nearest head"] = figure.rim
	meter_points["wall"] = Vector3(2.63, 3.15, -6.753)
	meter_points["column"] = Vector3(-4.557, 2.48, -1.40)


func _column(x: float, z: float) -> void:
	_box(self, Vector3(x, 0.075, z), Vector3(0.53, 0.15, 0.53), _finishes.moulding)
	_cylinder(self, Vector3(x, 0.194, z), 0.24, 0.25, 0.085, _finishes.plaster)
	_cylinder(self, Vector3(x, 0.265, z), 0.206, 0.225, 0.065, _finishes.plaster)
	_cylinder(self, Vector3(x, 2.49, z), 0.165, 0.196, 4.39,
		_finishes.plaster).layers |= SIDE_SPILL_LAYER
	_cylinder(self, Vector3(x, 4.67, z), 0.23, 0.165, 0.13, _finishes.moulding)
	_box(self, Vector3(x, 4.80, z), Vector3(0.51, 0.13, 0.39), _finishes.plaster)
	for side in [-1.0, 1.0]:
		var volute := _cylinder(self, Vector3(x + side * 0.185, 4.71, z + 0.18),
			0.078, 0.078, 0.15, _finishes.moulding)
		volute.rotation.x = PI / 2.0


func _bench(parent: Node3D, x: float, z: float) -> void:
	_box(parent, Vector3(x, 0.40, z), Vector3(3.85, 0.105, 0.49), _finishes.rail)
	_box(parent, Vector3(x, 0.484, z - 0.025), Vector3(3.77, 0.079, 0.455), _finishes.cushion)
	var rail := _box(parent, Vector3(x, 0.806, z + 0.252), Vector3(3.86, 0.135, 0.049), _finishes.rail)
	rail.rotation.x = -0.12
	for offset in [-1.77, 0.0, 1.77]:
		_box(parent, Vector3(x + offset, 0.20, z - 0.17), Vector3(0.064, 0.41, 0.075), _finishes.rail)
		var post := _box(parent, Vector3(x + offset, 0.437, z + 0.221),
			Vector3(0.065, 0.86, 0.072), _finishes.rail)
		post.rotation.x = -0.08
	for button in 9:
		_cylinder(parent, Vector3(x - 1.64 + 0.41 * button, 0.524, z - 0.04 + (button % 2) * 0.11),
			0.017, 0.021, 0.008, _finishes.cushion)


func _build_platform() -> void:
	var dais := Node3D.new()
	add_child(dais)
	_box(dais, Vector3(0, 0.15, -5.67), Vector3(9.65, 0.30, 2.29), _finishes.timber)
	_box(dais, Vector3(0, 0.075, -4.36), Vector3(8.8, 0.15, 0.37), _finishes.rail)
	_box(dais, Vector3(0, 0.72, -6.05), Vector3(6.55, 0.82, 0.58), _finishes.rail)
	_box(dais, Vector3(0, 1.18, -6.05), Vector3(6.75, 0.10, 0.71), _finishes.timber)
	_box(dais, Vector3(0, 0.37, -5.74), Vector3(6.64, 0.13, 0.12), _finishes.timber)
	for panel in 10:
		var x := -2.94 + panel * 0.654
		_box(dais, Vector3(x, 0.74, -5.744), Vector3(0.56, 0.57, 0.057), _finishes.timber)
		_box(dais, Vector3(x, 0.74, -5.711), Vector3(0.46, 0.47, 0.021), _finishes.rail)
	for part: MeshInstance3D in dais.get_children():
		part.layers |= FLOOR_RETURN_LAYER
	_box(self, Vector3(0, 1.30, -6.53), Vector3(0.81, 1.83, 0.13), _finishes.rail)
	_box(self, Vector3(0, 1.65, -6.447), Vector3(0.61, 0.88, 0.068), _finishes.cushion)
	_oval(self, Vector3(0, 2.189, -6.52), Vector3(0.37, 0.13, 0.077), _finishes.rail)
	for side in [-1.0, 1.0]:
		_cylinder(self, Vector3(side * 0.40, 2.20, -6.53), 0.028, 0.052, 0.19, _finishes.rail)
	_framed_portrait(PORTRAIT_CENTER, Vector2(1.12, 1.40), 0.0)
	meter_points["portrait face"] = PORTRAIT_CENTER + Vector3(-0.026, 0.24, 0.005)
	meter_points["portrait coat"] = PORTRAIT_CENTER + Vector3(0.21, -0.425, 0.005)

	var foot_x := SCREEN_SIDE * 0.5 + 0.045
	for side in [-1.0, 1.0]:
		var x: float = SCREEN.x + side * foot_x
		_cylinder(self, Vector3(x, 2.499, SCREEN.z - 0.07), 0.024, 0.032, 4.39, _finishes.iron)
		_box(self, Vector3(x, 0.357, SCREEN.z - 0.06), Vector3(0.075, 0.095, 0.61), _finishes.iron)
	for side in [-1.0, 1.0]:
		_box(self, SCREEN + Vector3(0.0, side * foot_x, -0.054),
			Vector3(SCREEN_SIDE + 0.17, 0.061, 0.084), _finishes.iron)
	var screen_back := _box(self, SCREEN - Vector3(0.0, 0.0, 0.018),
		Vector3(SCREEN_SIDE + 0.09, SCREEN_SIDE + 0.09, 0.018), _finishes.cloth)
	screen_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_projection = ShaderMaterial.new()
	_projection.shader = PROJECTION_SHADER
	_projection.set_shader_parameter("negative", NEGATIVE)
	var screen := _quad(self, SCREEN, Vector2.ONE * SCREEN_SIDE, _projection)
	screen.name = "Projection"
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	meter_points["screen field"] = SCREEN + Vector3(1.12, 0.96, 0.0)
	# Two samples of the same projected field: shadowed room light and the
	# broad spill from the lower cloth across the floor and the seated rows.
	var screen_light := _light(self, SCREEN + Vector3(0.57, -0.10, 0.42),
		Color("#adc5e7"), SCREEN_ENERGY, 16.0, 0.82)
	screen_light.shadow_enabled = true
	screen_light.shadow_blur = 1.5
	screen_light.light_specular = 0.24
	var spill := _light(self, SCREEN + Vector3(1.45, -0.42, 0.20),
		screen_light.light_color, 3.2, 11.45, 0.76)
	spill.name = "ScreenSpill"
	spill.light_cull_mask = Audience.SPILL_LAYER
	spill.light_specular = 0.0
	# The rest of the broad cloth reaches the sides beyond the point-light shadows.
	var side_spill := _light(self, SCREEN + Vector3(0.98, -0.55, 0.22),
		screen_light.light_color, 0.24, 12.0, 0.82)
	side_spill.light_cull_mask = SIDE_SPILL_LAYER
	side_spill.light_specular = 0.0
	# Approximate the aisle's reflected screen light on the rear-facing woodwork.
	var floor_return := _light(self, Vector3(0.0, 0.88, 4.70),
		screen_light.light_color, 0.61, 15.0, 0.38)
	floor_return.light_cull_mask = FLOOR_RETURN_LAYER
	floor_return.light_specular = 0.0


func _framed_portrait(at: Vector3, size: Vector2, yaw: float) -> void:
	var frame := Node3D.new()
	frame.position = at
	frame.rotation.y = yaw
	add_child(frame)
	_quad(frame, Vector3.ZERO, size, _finishes.portrait)
	_box(frame, Vector3(0.0, 0.0, -0.026), Vector3(size.x + 0.16, size.y + 0.16, 0.043), _finishes.rail)
	for edge in [-1.0, 1.0]:
		for trim in [0.0, 0.046]:
			var border := 0.068 if trim == 0.0 else 0.018
			var depth := 0.033 if trim == 0.0 else 0.058
			_box(frame, Vector3(edge * (size.x * 0.5 + 0.020 + trim), 0.0, depth),
				Vector3(border, size.y + 0.16, 0.061), _finishes.gilt)
			_box(frame, Vector3(0.0, edge * (size.y * 0.5 + 0.020 + trim), depth),
				Vector3(size.x + 0.16, border, 0.061), _finishes.gilt)


func _build_lantern() -> void:
	var lantern := Node3D.new()
	lantern.name = "Lantern"
	lantern.position = Vector3(-0.065, 1.386, 5.39)
	add_child(lantern)
	lantern.look_at(SCREEN)
	_box(self, Vector3(-0.065, 1.215, 5.4), Vector3(0.85, 0.062, 0.60), _finishes.timber)
	_box(self, Vector3(-0.065, 1.147, 5.4), Vector3(0.77, 0.09, 0.53), _finishes.rail)
	for x in [-0.38, 0.25]:
		for z in [5.16, 5.64]:
			_box(self, Vector3(x, 0.57, z), Vector3(0.057, 1.14, 0.059), _finishes.rail)

	_build_lamphouse(lantern)

	# The condenser, open sideways carrier and tapered lens housings share -Z.
	_barrel(lantern, Vector3(0.0, 0.0, -0.027), 0.076, 0.076, 0.055, _finishes.iron)
	_barrel(lantern, Vector3(0.0, 0.0, -0.057), 0.071, 0.071, 0.013, _finishes.brass)
	for edge in [-1.0, 1.0]:
		_box(lantern, Vector3(0.039, edge * 0.048, -0.084),
			Vector3(0.201, 0.011, 0.026), _finishes.brass)
	_box(lantern, Vector3(-0.052, 0.0, -0.085), Vector3(0.019, 0.103, 0.025), _finishes.iron)
	_barrel(lantern, Vector3(0.0, 0.0, -0.133), 0.066, 0.067, 0.072, _finishes.brass)
	_barrel(lantern, Vector3(0.0, 0.0, -0.204), 0.051, 0.064, 0.091, _finishes.brass)
	_barrel(lantern, Vector3(0.0, 0.0, -0.237), 0.063, 0.063, 0.016, _finishes.steel)
	_barrel(lantern, Vector3(0.0, 0.0, -0.269), 0.053, 0.052, 0.054, _finishes.brass)
	_barrel(lantern, Vector3(0.0, 0.0, -0.301), 0.061, 0.061, 0.019, _finishes.brass)
	var glass := _barrel(lantern, Vector3(0.0, 0.0, -0.311), 0.044, 0.044, 0.004,
		_finish(Color("#29383c"), 0.13, 0.28))
	glass.name = "FrontGlass"
	var spindle := _cylinder(lantern, Vector3(0.066, 0.031, -0.182), 0.006, 0.006, 0.035, _finishes.steel)
	spindle.rotation.z = PI / 2.0
	var focus := _cylinder(lantern, Vector3(0.082, 0.031, -0.182), 0.023, 0.023, 0.012, _finishes.brass)
	focus.rotation.z = PI / 2.0
	for flute in 16:
		var angle := TAU * flute / 16.0
		var grip := _box(focus, Vector3(0.0228 * cos(angle), 0.0, 0.0228 * sin(angle)),
			Vector3(0.0025, 0.010, 0.003), _finishes.brass)
		grip.rotation.y = -angle

	_build_slide(lantern)
	var aperture := glass.to_global(Vector3.UP * (glass.mesh as CylinderMesh).height * 0.5)
	var beam_finish := _finish(Color(0.53, 0.65, 0.78, 0.014), 1.0)
	beam_finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_finish.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var beam := _cylinder(self, (aperture + SCREEN) * 0.5, 0.108, 0.010,
		aperture.distance_to(SCREEN), beam_finish)
	beam.name = "ProjectionBeam"
	beam.quaternion = Quaternion(Vector3.UP, (SCREEN - aperture).normalized())
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_lamphouse(lantern: Node3D) -> void:
	var japan := _finish(Color("#292b2b"), 0.37, 0.30, null, METAL_NORMAL, METAL_ROUGHNESS)
	japan.clearcoat_enabled = true
	japan.clearcoat = 0.26
	var steel := _finishes.steel
	var brass := _finishes.brass
	_box(lantern, Vector3(0.0, -0.029, 0.116), Vector3(0.278, 0.204, 0.25), japan)
	_box(lantern, Vector3(0.0, -0.130, 0.105), Vector3(0.312, 0.033, 0.297), japan)
	_box(lantern, Vector3(0.0, 0.086, 0.116), Vector3(0.222, 0.027, 0.254), japan)
	for side in [-1.0, 1.0]:
		var shoulder := _box(lantern, Vector3(side * 0.123, 0.086, 0.116),
			Vector3(0.038, 0.006, 0.254), japan)
		shoulder.rotation.z = -side * 0.58
		var seam := _cylinder(lantern, Vector3(side * 0.136, 0.076, 0.117), 0.003, 0.003, 0.255, steel)
		seam.rotation.x = PI / 2.0
		for z in [0.018, 0.215]:
			_cylinder(lantern, Vector3(side * 0.101, 0.101, z), 0.004, 0.0045, 0.004, brass)
	# Rear service door with hinge pins and a quarter-turn latch.
	_box(lantern, Vector3(0.0, -0.027, 0.245), Vector3(0.235, 0.165, 0.012), japan)
	for y in [-0.078, 0.031]:
		_cylinder(lantern, Vector3(-0.109, y, 0.253), 0.007, 0.007, 0.027, steel)
	_barrel(lantern, Vector3(0.083, 0.021, 0.254), 0.010, 0.010, 0.006, brass)
	_box(lantern, Vector3(0.091, 0.026, 0.260), Vector3(0.031, 0.008, 0.008), brass)

	var vent := Node3D.new()
	vent.name = "LouvreHousing"
	vent.position = Vector3(-0.024, 0.143, 0.144)
	lantern.add_child(vent)
	_box(vent, Vector3(0.0, 0.036, -0.009), Vector3(0.177, 0.008, 0.126), japan)
	_box(vent, Vector3(0.0, 0.0, -0.068), Vector3(0.177, 0.074, 0.008), japan)
	for side in [-1.0, 1.0]:
		_box(vent, Vector3(side * 0.084, 0.0, -0.009), Vector3(0.009, 0.074, 0.126), japan)
	# Folded steel baffles leave an air gap and catch light on their inner faces.
	for row in 4:
		var louvre := _box(vent, Vector3(0.0, -0.032 + row * 0.022, 0.042),
			Vector3(0.162, 0.004, 0.026), steel)
		louvre.rotation.x = 0.31
		louvre.name = "Louvre%d" % row

	var stack := _cylinder(vent, Vector3(0.0, 0.063, -0.010), 0.046, 0.046, 0.046, japan)
	stack.name = "Stack"
	(stack.mesh as CylinderMesh).cap_top = false
	for x in [-0.038, 0.038]:
		_box(vent, Vector3(x, 0.093, -0.031), Vector3(0.004, 0.019, 0.008), japan)
	var cap := _cylinder(vent, Vector3(0.0, 0.105, -0.010), 0.058, 0.058, 0.006, japan)
	cap.name = "Cap"
	_cylinder(vent, Vector3(0.0, 0.111, -0.010), 0.043, 0.058, 0.006, japan)

	# One curved reflector behind the slots carries the falloff from the arc.
	var arc_position := Vector3(0.014, -0.010, -0.027)
	var reflector_material := ShaderMaterial.new()
	reflector_material.shader = REFLECTOR_SHADER
	var reflector := _quad(vent, Vector3(0.0, -0.004, -0.040), Vector2(0.174, 0.076), reflector_material)
	(reflector.mesh as QuadMesh).subdivide_width = 15
	reflector_material.set_shader_parameter("arc_xy", Vector2(arc_position.x, arc_position.y - reflector.position.y))
	_cylinder(vent, Vector3(0.014, -0.031, -0.027), 0.006, 0.008, 0.031, _finishes.iron)
	var hot := _finish(Color("#c0803e"), 0.64)
	hot.emission_enabled = true
	hot.emission = Color("#ffb977")
	hot.emission_energy_multiplier = 1.15
	var arc := _oval(vent, arc_position, Vector3(0.008, 0.010, 0.005), hot)
	arc.name = "Arc"
	var spill := _light(vent, arc_position, Color("#ffc18b"), 0.027, 0.34, 1.0)
	spill.light_specular = 0.0
	meter_points["vent glow"] = vent.to_global(Vector3(0.02, 0.0, 0.041))


func _build_slide(lantern: Node3D) -> void:
	_slide = Node3D.new()
	_slide.name = "Slide"
	lantern.add_child(_slide)
	var glass := _finish(Color(0.73, 0.84, 0.86, 0.12), 0.15)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic_specular = 0.65
	for side in [-1.0, 1.0]:
		var pane := _box(_slide, Vector3(0.0, 0.0, side * 0.00115),
			Vector3(SLIDE_WIDTH, SLIDE_WIDTH, 0.0021), glass)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var edge: float = side * (SLIDE_WIDTH * 0.5 - 0.003)
		_box(_slide, Vector3(edge, 0.0, 0.0), Vector3(0.006, SLIDE_WIDTH, 0.005), _finishes.paper)
		_box(_slide, Vector3(0.0, edge, 0.0), Vector3(SLIDE_WIDTH, 0.006, 0.005), _finishes.paper)
		_box(_slide, Vector3(edge * 0.91, 0.0, 0.0002), Vector3(0.01, 0.067, 0.0005), _finishes.paper)
		_box(_slide, Vector3(0.0, edge * 0.91, 0.0002), Vector3(0.067, 0.01, 0.0005), _finishes.paper)
	var image := _finish(Color("#aaa9a0"), 0.31, 0.0, NEGATIVE)
	_quad(_slide, Vector3.ZERO, Vector2(0.060, 0.060), image)

	_hand = PlayerHand.instantiate() as Node3D
	lantern.add_child(_hand)
	_hand.set_pose(&"Slide")


func _show_slide_change(seconds: float) -> void:
	var seating := smoothstep(0.0, SEATING_SECONDS, seconds)
	var release := smoothstep(1.88, CHANGE_SECONDS, seconds)
	_slide.position = SLIDE_HELD.lerp(SLIDE_SEATED, seating)
	_slide.rotation.y = (1.0 - seating) * -0.12
	_slide.rotation.z = (1.0 - seating) * -0.12
	_hand.basis = _slide.basis * _grip_basis
	_hand.position = (_slide.position + _slide.basis * PINCH - _hand.basis * _hand.contact
		+ Vector3(0.32, -0.13, 0.20) * release)
	_hand.visible = seconds < CHANGE_SECONDS
	_projection.set_shader_parameter("projection", 1.0 if seconds >= SEATING_SECONDS else 0.0)


func _light(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float,
		attenuation: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = attenuation
	parent.add_child(light)
	return light


func _finish(color: Color, roughness: float, metallic := 0.0, diffuse: Texture2D = null,
		normal: Texture2D = null, roughness_map: Texture2D = null) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = diffuse
	material.roughness = roughness
	material.roughness_texture = roughness_map
	material.metallic = metallic
	material.normal_enabled = normal != null
	material.normal_texture = normal
	material.normal_scale = 0.27
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


func _box(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _part(parent, at, mesh, material)


func _quad(parent: Node3D, at: Vector3, dimensions: Vector2, material: Material) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = dimensions
	return _part(parent, at, mesh, material)


func _cylinder(parent: Node3D, at: Vector3, top: float, bottom: float, height: float,
		material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 32
	mesh.rings = 0
	return _part(parent, at, mesh, material)


func _barrel(parent: Node3D, at: Vector3, front: float, back: float, length: float,
		material: Material) -> MeshInstance3D:
	var barrel := _cylinder(parent, at, front, back, length, material)
	barrel.rotation.x = -PI / 2.0
	return barrel


func _oval(parent: Node3D, at: Vector3, radii: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	var part := _part(parent, at, mesh, material)
	part.scale = radii
	return part


func _part(parent: Node3D, at: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
