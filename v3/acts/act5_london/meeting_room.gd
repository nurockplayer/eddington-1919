extends Node3D

const NEGATIVE := preload("assets/eclipse_negative.png")
const PORTRAIT := preload("assets/anonymous_portrait.jpg")
const PROJECTION_SHADER := preload("screen.gdshader")
const GRIP := preload("res://v3/acts/act2_voyage/assets/grip.glb")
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
const PINCH := Vector3(SLIDE_WIDTH * 0.5 - 0.002, 0.003, 0.012)
const CHANGE_SECONDS := 2.85
const SCREEN_ENERGY := 0.62

var meter_points: Dictionary[String, Vector3] = {}
var _finishes: Dictionary[String, StandardMaterial3D]
var _projection: ShaderMaterial
var _screen_light: OmniLight3D
var _beam: MeshInstance3D
var _slide: Node3D
var _hand: Node3D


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
		"wool": _finish(Color("#565653"), 0.93, 0.0, WOOL_DIFFUSE, WOOL_NORMAL),
		"lining": _finish(Color("#cfc3ac"), 0.87, 0.0, WOOL_DIFFUSE, WOOL_NORMAL),
		"skin": _finish(Color("#b7866d"), 0.64),
		"nail": _finish(Color("#b48f7d"), 0.45),
		"portrait": _finish(Color.WHITE, 0.94, 0.0, PORTRAIT),
		"cloth": _finish(Color("#a0a2a0"), 1.0),
	}
	_finishes.timber.uv1_scale = Vector3(3, 1, 1)
	_finishes.rail.clearcoat_enabled = true
	_finishes.rail.clearcoat = 0.19
	_finishes.wool.uv1_scale = Vector3(3, 3, 1)
	_finishes.skin.metallic_specular = 0.25
	_finishes.skin.subsurf_scatter_enabled = true
	_finishes.skin.subsurf_scatter_skin_mode = true
	_finishes.skin.subsurf_scatter_strength = 0.13


func _build_room() -> void:
	# Interior dimensions from the Meeting Room plan, 45 × 36 ft.
	_box(self, Vector3(0, -0.10, 0), Vector3(11, 0.20, 13.7), _finishes.timber)
	_box(self, Vector3(0, 5.14, 0), Vector3(11, 0.16, 13.7), _finishes.plaster)
	for side in [-1.0, 1.0]:
		_box(self, Vector3(0, 2.54, side * 6.86), Vector3(11, 5.08, 0.20), _finishes.plaster)
		_box(self, Vector3(side * 5.51, 2.54, 0), Vector3(0.20, 5.08, 13.7), _finishes.plaster)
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
	for z in [-4.16, -1.39, 1.39, 4.16]:
		_cylinder(self, Vector3(0, 4.98, z), 0.15, 0.19, 0.12, _finishes.gilt)
		_cylinder(self, Vector3(0, 4.72, z), 0.017, 0.017, 0.44, _finishes.gilt)
		_cylinder(self, Vector3(0, 4.47, z), 0.11, 0.27, 0.11, _finishes.shade)
		_cylinder(self, Vector3(0, 4.40, z), 0.26, 0.21, 0.035, _finishes.gilt)

	var rng := RandomNumberGenerator.new()
	rng.seed = 19191106
	var suit := _finish(Color("#323235"), 0.94, 0.0, WOOL_DIFFUSE, WOOL_NORMAL)
	var hair := [
		_finish(Color("#312c26"), 0.84), _finish(Color("#565351"), 0.89),
		_finish(Color("#6a645c"), 0.86), _finish(Color("#292728"), 0.84),
	]
	var neck := _finish(Color("#8b7160"), 0.77)
	for row in 8:
		var z := -3.50 + 1.11 * row
		for side in [-1.0, 1.0]:
			_bench(side * 2.92, z)
			if row < 6:
				for place in 4:
					if (row * 3 + place + int(side)) % 7 == 0:
						continue
					var at := Vector3(side * (1.37 + place * 0.79) + rng.randf_range(-0.12, 0.12),
						0.0, z + rng.randf_range(-0.04, 0.02))
					var rim := _spectator(at, rng, suit, hair[(row + place) % hair.size()], neck)
					if row == 5 and side > 0 and place == 0:
						meter_points["nearest head"] = rim
	meter_points["wall"] = Vector3(2.63, 3.15, -6.753)
	meter_points["column"] = Vector3(-4.557, 2.48, -1.40)


func _column(x: float, z: float) -> void:
	_box(self, Vector3(x, 0.075, z), Vector3(0.53, 0.15, 0.53), _finishes.moulding)
	_cylinder(self, Vector3(x, 0.194, z), 0.24, 0.25, 0.085, _finishes.plaster)
	_cylinder(self, Vector3(x, 0.265, z), 0.206, 0.225, 0.065, _finishes.plaster)
	_cylinder(self, Vector3(x, 2.49, z), 0.165, 0.196, 4.39, _finishes.plaster)
	_cylinder(self, Vector3(x, 4.67, z), 0.23, 0.165, 0.13, _finishes.moulding)
	_box(self, Vector3(x, 4.80, z), Vector3(0.51, 0.13, 0.39), _finishes.plaster)
	for side in [-1.0, 1.0]:
		var volute := _cylinder(self, Vector3(x + side * 0.185, 4.71, z + 0.18),
			0.078, 0.078, 0.15, _finishes.moulding)
		volute.rotation.x = PI / 2.0


func _bench(x: float, z: float) -> void:
	_box(self, Vector3(x, 0.40, z), Vector3(3.85, 0.105, 0.49), _finishes.rail)
	_box(self, Vector3(x, 0.484, z - 0.025), Vector3(3.77, 0.079, 0.455), _finishes.cushion)
	var rail := _box(self, Vector3(x, 0.806, z + 0.252), Vector3(3.86, 0.135, 0.049), _finishes.rail)
	rail.rotation.x = -0.12
	for offset in [-1.77, 0.0, 1.77]:
		_box(self, Vector3(x + offset, 0.20, z - 0.17), Vector3(0.064, 0.41, 0.075), _finishes.rail)
		var post := _box(self, Vector3(x + offset, 0.437, z + 0.221),
			Vector3(0.065, 0.86, 0.072), _finishes.rail)
		post.rotation.x = -0.08
	for button in 9:
		_cylinder(self, Vector3(x - 1.64 + 0.41 * button, 0.524, z - 0.04 + (button % 2) * 0.11),
			0.017, 0.021, 0.008, _finishes.cushion)


func _spectator(at: Vector3, rng: RandomNumberGenerator, suit: Material, hair: Material,
		neck: Material) -> Vector3:
	var height := rng.randf_range(-0.04, 0.046)
	var width := rng.randf_range(0.89, 1.12)
	_oval(self, at + Vector3(0.0, 0.84 + height, -0.05), Vector3(0.219 * width, 0.31, 0.112), suit)
	_oval(self, at + Vector3(0.0, 1.015 + height, -0.056), Vector3(0.226 * width, 0.13, 0.102), suit)
	_oval(self, at + Vector3(0.0, 1.166 + height, -0.02), Vector3(0.056, 0.075, 0.061), neck)
	_oval(self, at + Vector3(0.0, 1.298 + height, -0.016), Vector3(0.084, 0.113, 0.092), neck)
	var crown := _oval(self, at + Vector3(-0.006, 1.333 + height, 0.009),
		Vector3(0.087, 0.100, 0.088), hair)
	crown.rotation.z = rng.randf_range(-0.13, 0.13)
	_oval(self, at + Vector3(0.005, 1.262 + height, 0.037), Vector3(0.072, 0.084, 0.061), hair)
	return at + Vector3(-0.088, 1.333 + height, 0.036)


func _build_platform() -> void:
	_box(self, Vector3(0, 0.15, -5.67), Vector3(9.65, 0.30, 2.29), _finishes.timber)
	_box(self, Vector3(0, 0.075, -4.36), Vector3(8.8, 0.15, 0.37), _finishes.rail)
	_box(self, Vector3(0, 0.72, -6.05), Vector3(6.55, 0.82, 0.58), _finishes.rail)
	_box(self, Vector3(0, 1.18, -6.05), Vector3(6.75, 0.10, 0.71), _finishes.timber)
	_box(self, Vector3(0, 0.37, -5.74), Vector3(6.64, 0.13, 0.12), _finishes.timber)
	for panel in 10:
		var x := -2.94 + panel * 0.654
		_box(self, Vector3(x, 0.74, -5.744), Vector3(0.56, 0.57, 0.057), _finishes.timber)
		_box(self, Vector3(x, 0.74, -5.711), Vector3(0.46, 0.47, 0.021), _finishes.rail)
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
	# Approximate the screen's broad return into the room with one cool source.
	_screen_light = _light(self, SCREEN + Vector3(0.57, -0.10, 0.42),
		Color("#adc5e7"), SCREEN_ENERGY, 16.0, 0.82)
	_screen_light.shadow_enabled = true
	_screen_light.light_specular = 0.24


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

	_box(lantern, Vector3(0.0, -0.026, 0.116), Vector3(0.282, 0.212, 0.25), _finishes.iron)
	_box(lantern, Vector3(0.0, -0.130, 0.105), Vector3(0.312, 0.033, 0.297), _finishes.iron)
	_box(lantern, Vector3(0.0, 0.081, 0.115), Vector3(0.293, 0.024, 0.264), _finishes.steel)
	_box(lantern, Vector3(0.0, -0.027, 0.245), Vector3(0.239, 0.179, 0.016), _finishes.iron)
	for x in [-0.109, 0.109]:
		for y in [-0.098, 0.047]:
			_barrel(lantern, Vector3(x, y, 0.257), 0.006, 0.006, 0.004, _finishes.brass)
	_barrel(lantern, Vector3(0.083, -0.011, 0.255), 0.013, 0.014, 0.016, _finishes.steel)

	var vent_center := Vector3(0.0, 0.151, 0.126)
	_cylinder(lantern, Vector3(0.0, 0.106, 0.126), 0.100, 0.102, 0.028, _finishes.iron)
	_cylinder(lantern, Vector3(0.0, 0.192, 0.126), 0.105, 0.107, 0.026, _finishes.steel)
	_cylinder(lantern, Vector3(0.0, 0.220, 0.126), 0.055, 0.110, 0.037, _finishes.iron)
	_cylinder(lantern, Vector3(0.0, 0.244, 0.126), 0.025, 0.055, 0.015, _finishes.iron)
	_cylinder(lantern, Vector3(0.0, 0.256, 0.126), 0.014, 0.018, 0.012, _finishes.brass)
	var glow := _finish(Color("#b96b31"), 1.0)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cylinder(lantern, vent_center, 0.083, 0.083, 0.084, _finishes.iron)
	for slot in 16:
		var angle := TAU * slot / 16.0
		var radial := Vector3(sin(angle), 0.0, cos(angle))
		var leak := _box(lantern, vent_center + radial * 0.091,
			Vector3(0.012, 0.059, 0.005), glow)
		leak.rotation.y = angle
		leak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var wall := _box(lantern, vent_center + radial * 0.099,
			Vector3(0.024, 0.08, 0.012), _finishes.iron)
		wall.rotation.y = angle + TAU / 32.0
		wall.position = vent_center + Vector3(sin(wall.rotation.y), 0.0, cos(wall.rotation.y)) * 0.099
	var vent_light := _light(lantern, Vector3(0.116, 0.113, 0.184), Color("#ffc281"), 0.24, 0.66, 0.72)
	vent_light.light_specular = 0.26
	meter_points["vent glow"] = lantern.to_global(vent_center + Vector3(0.0, 0.0, 0.094))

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
	_barrel(lantern, Vector3(0.0, 0.0, -0.311), 0.044, 0.044, 0.004,
		_finish(Color("#29383c"), 0.13, 0.28))

	_build_slide(lantern)
	var aperture := lantern.to_global(Vector3(0.0, 0.0, -0.314))
	var beam_finish := _finish(Color(0.53, 0.65, 0.78, 0.014), 1.0)
	beam_finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_finish.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam = _cylinder(self, (aperture + SCREEN) * 0.5, 0.108, 0.010,
		aperture.distance_to(SCREEN), beam_finish)
	_beam.quaternion = Quaternion(Vector3.UP, (SCREEN - aperture).normalized())
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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

	_hand = GRIP.instantiate()
	_hand.name = "Hand"
	lantern.add_child(_hand)
	_hand.rotation.z = deg_to_rad(-49.0)
	_hand.scale.x = -1.0
	var hand_finishes := {"Skin": _finishes.skin, "Nail": _finishes.nail,
		"Wool": _finishes.wool, "Lining": _finishes.lining}
	for part: MeshInstance3D in _hand.find_children("*", "MeshInstance3D", true, false):
		var surface := part.mesh.surface_get_material(0).resource_name
		if surface in hand_finishes:
			part.material_override = hand_finishes[surface]
		else:
			part.hide()


func _show_slide_change(seconds: float) -> void:
	var seating := smoothstep(0.0, 1.70, seconds)
	var release := smoothstep(1.88, CHANGE_SECONDS, seconds)
	_slide.position = SLIDE_HELD.lerp(SLIDE_SEATED, seating)
	_slide.rotation.y = (1.0 - seating) * -0.12
	_slide.rotation.z = (1.0 - seating) * -0.12
	_hand.position = _slide.position + _slide.basis * PINCH + Vector3(0.21, -0.23, 0.14) * release
	_hand.visible = seconds < CHANGE_SECONDS
	var projection := maxf(1.0 - smoothstep(0.59, 0.90, seconds), smoothstep(1.70, 2.22, seconds))
	_projection.set_shader_parameter("projection", projection)
	_screen_light.light_energy = SCREEN_ENERGY * projection
	_beam.visible = projection > 0.0
	var beam_finish := _beam.material_override as StandardMaterial3D
	beam_finish.albedo_color.a = 0.014 * projection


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
