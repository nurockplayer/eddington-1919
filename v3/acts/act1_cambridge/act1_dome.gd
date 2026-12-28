extends Node3D

const NightSky := preload("night_sky.gd")
const LAMP := preload("res://slice3d/scenes/lamp.tscn")
const SHELL_FINISH := preload("shell_finish.gdshader")
const INSTRUMENT_BRASS := preload("instrument_brass.gdshader")
const NORTHUMBERLAND := preload("res://v3/assets/models/northumberland.glb")
const NorthumberlandPose := preload("res://v3/tools/blender_gen/northumberland/pose.gd")
const HYADES := Vector2(54.5, 174.4)
const MOONLIT_HYADES := Vector2(53.6, 197.1)
const SLIT_WIDTH := 29.0 * 0.0254
const CURB_RADIUS := (25.0 * 12.0 + 8.0) * 0.0254 * 0.5
const CURB_Y := 3.55
const BELT_Y := 6.60
const BELT_RADIUS := 2.92
const CROWN := Vector3(0.0, 7.70, -0.30)
const OPEN_SECONDS := 10
const DESK_AZIMUTH := 226.0
const LEDGER_Z := -0.023
const LAMP_ENERGY := 1.95
const BOUNCE_ENERGY := 0.52
const ROOM_BOUNCE_ENERGY := 0.16
const INSTRUMENT_REFLECTION_ENERGY := 30.0
const LAMP_DOWN := 0.16
const SKY_ENERGIES := [1.54, 1.11]
const SLIT_SHADOW_LAYER := 1 << 2
const DESK_BOUNCE_LAYER := 1 << 3
const ROOF_LAYER := 1 << 4
const WALL_LAYER := 1 << 5
const SLIT_RIM_LAYER := 1 << 6
const INSTRUMENT_REFLECTION_LAYER := 1 << 18

@export var moonlit := false
@export_file("*.glb") var orrery_path: String

var opening_progress := 0.0:
	set(progress):
		opening_progress = progress
		for index in shutters.size():
			var first := 0.5 if index == 0 else 0.0
			var last := 1.0 if index == 0 else 0.5
			var opened := smoothstep(first, last, progress)
			shutters[index].basis = Basis(hinge_axes[index], deg_to_rad(105.0) * opened)
			if not moonlit:
				sky_lights[index].light_energy = SKY_ENERGIES[index] * opened
		environment.ambient_light_energy = 0.035 + progress * 0.072 if moonlit else lerpf(0.012, 0.0143, progress)

var shutters: Array[Node3D] = []
var hinge_axes: Array[Vector3] = []
var sky_lights: Array[SpotLight3D] = []
var environment: Environment
var stars: MeshInstance3D
var roof: Node3D
var shell_paints: Array[ShaderMaterial] = []
var instrument_brass: Dictionary[StringName, ShaderMaterial] = {}
var timber := _finish(Color.WHITE)
var iron := _finish(Color(0.19, 0.20, 0.20), 0.34)
var zinc := _finish(Color(0.30, 0.33, 0.34), 0.45)

@onready var _bus: EpicEventBus = $EpicEventBus


func _ready() -> void:
	timber.albedo_texture = preload("assets/wooden_planks_diff_2k.jpg")
	timber.normal_enabled = true
	timber.normal_texture = preload("assets/wooden_planks_nor_gl_2k.jpg")
	timber.normal_scale = 0.35
	timber.roughness_texture = preload("assets/wooden_planks_rough_2k.jpg")
	timber.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	timber.uv1_triplanar = true
	timber.uv1_scale = Vector3.ONE * 0.5
	var hyades := MOONLIT_HYADES if moonlit else HYADES
	var sky := WorldEnvironment.new()
	environment = NightSky.environment(moonlit)
	if not moonlit:
		environment.tonemap_mode = Environment.TONE_MAPPER_AGX
		environment.tonemap_exposure = 1.0
	environment.ambient_light_color = Color(0.62, 0.78, 1.0)
	sky.environment = environment
	add_child(sky)
	stars = NightSky.star_field(moonlit)
	add_child(stars)
	_build_room()
	_build_roof(hyades.y)
	_build_telescope()
	_build_desk()
	if not moonlit:
		_build_instrument_reflections()
	for paint in shell_paints:
		paint.set_shader_parameter("lamp_position", get_node("Desk/Lamp/Shade/Key").global_position)
	_build_sky_light()
	_build_cameras()
	_build_animation()
	show_pose("Establishing")
	V3Soundscape.attach(self, _bus)
	_bus.enter_act(EpicEventBus.Act.CAMBRIDGE)
	_bus.caption_requested.emit("act1.dome", EpicEventBus.Act.CAMBRIDGE)


func _process(_delta: float) -> void:
	stars.global_position = get_viewport().get_camera_3d().global_position


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_accept"):
		return
	var pose := get_viewport().get_camera_3d().name
	if pose == &"Establishing":
		show_pose("ArmLength")
	elif pose == &"ArmLength" or pose == &"Slit":
		if pose == &"ArmLength":
			show_pose("Slit")
		if opening_progress >= 1.0:
			set_process_unhandled_input(false)
			_bus.complete_act(EpicEventBus.Act.CAMBRIDGE, {})
	else:
		return
	get_viewport().set_input_as_handled()


func show_pose(pose: String) -> void:
	var camera := get_node("Cameras/" + pose) as Camera3D
	camera.make_current()
	stars.global_position = camera.global_position


func dim_lamp() -> Tween:
	var shade := get_node("Desk/Lamp/Shade")
	var key := shade.get_node("Key") as SpotLight3D
	key.light_energy = (3.1 if moonlit else LAMP_ENERGY) * LAMP_DOWN
	for part in ["Bulb", "OpalLiner"]:
		var mesh := shade.get_node(part) as MeshInstance3D
		var finish := mesh.get_active_material(0).duplicate() as ShaderMaterial
		finish.set_shader_parameter("emission_scale", LAMP_DOWN)
		mesh.material_override = finish
	if moonlit:
		return null
	$InstrumentReflections.intensity = INSTRUMENT_REFLECTION_ENERGY * LAMP_DOWN
	for finish in instrument_brass.values():
		finish.set_shader_parameter("lamp_level", LAMP_DOWN)
	for paint in shell_paints:
		paint.set_shader_parameter("lamp_level", LAMP_DOWN)
	(get_node("Desk/Bounce") as OmniLight3D).light_energy = BOUNCE_ENERGY * LAMP_DOWN
	(get_node("Desk/RoomBounce") as OmniLight3D).light_energy = ROOM_BOUNCE_ENERGY * LAMP_DOWN
	var adaptation := create_tween()
	adaptation.tween_method(func(stops: float) -> void: environment.tonemap_exposure = pow(2.0, stops),
		0.0, 1.25, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return adaptation


func _build_sky_light() -> void:
	if moonlit:
		var moon := DirectionalLight3D.new()
		moon.name = "SkyLight"
		moon.light_color = Color(0.55, 0.70, 1.0)
		moon.light_energy = 0.62
		moon.shadow_enabled = true
		moon.shadow_bias = 0.025
		moon.directional_shadow_max_distance = 15.0
		add_child(moon)
		moon.look_at(global_position - NightSky.direction(NightSky.MOON))
		return
	# Each leaf admits part of the diffuse sky. Only the telescope casts direct
	# slit shadows, since a single point per panel cannot model roof occlusion.
	var edge := _roof_section(0.0)
	for segment in 2:
		var sky := SpotLight3D.new()
		sky.name = ["SkyLight", "UpperSkyLight"][segment]
		sky.position = roof.transform * (edge[segment].lerp(edge[segment + 1], 0.5)
			+ Vector3.LEFT * SLIT_WIDTH * 0.5 + Vector3.FORWARD * 0.18)
		sky.light_color = Color(0.52, 0.70, 1.0)
		# The diffuse glow admitted by the slit falls into the room below the roof.
		sky.light_cull_mask &= ~ROOF_LAYER
		sky.light_specular = 0.0
		# Center the lower opening on the floor so the pool falls away before the curb.
		# The upper opening keeps the sky fill beside the lamp.
		sky.spot_range = 8.95 if segment == 0 else 10.35
		sky.spot_angle = 39.5 if segment == 0 else 41.65
		sky.spot_angle_attenuation = 6.25 if segment == 0 else 0.674
		sky.spot_attenuation = 0.90 if segment == 0 else 1.07
		sky.light_size = 0.30
		sky.shadow_enabled = true
		sky.shadow_caster_mask = SLIT_SHADOW_LAYER
		sky.shadow_bias = 0.025
		sky.shadow_normal_bias = 0.12
		add_child(sky)
		var target := Vector3(-1.82, 0.63, 1.32) if segment == 0 else Vector3(1.00, 1.25, 1.70)
		sky.look_at(to_global(target))
		sky_lights.append(sky)


func _build_room() -> void:
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wash := ShaderMaterial.new()
	wash.shader = SHELL_FINISH
	wash.set_shader_parameter("limewash", true)
	wash.set_shader_parameter("moonless", not moonlit)
	var ledge := SurfaceTool.new()
	ledge.begin(Mesh.PRIMITIVE_TRIANGLES)
	ledge.set_smooth_group(-1)
	ledge.set_color(Color.WHITE)
	var soffit_y := CURB_Y - 0.22
	var collar := SurfaceTool.new()
	collar.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 8:
		var angle := TAU * side / 8.0
		var a := _round(angle - PI / 8.0, CURB_RADIUS / cos(PI / 8.0), 0.0)
		var b := _round(angle + PI / 8.0, CURB_RADIUS / cos(PI / 8.0), 0.0)
		var recess := 0.53 if side == 3 or side == 5 else 0.21
		var face := _arched_face(recess, 1.12 if side == 3 or side == 5 else 1.08)
		var frame := Transform3D(Basis(Vector3.UP, angle), _round(angle, CURB_RADIUS, 0))
		wall.append_from(face, 0, frame)
		var inverse := frame.affine_inverse()
		for step in 7:
			var start := lerpf(angle - PI / 8.0, angle + PI / 8.0, step / 7.0)
			var end := start + TAU / 56.0
			var inner_a := _round(start, CURB_RADIUS - 0.055, CURB_Y)
			var inner_b := _round(end, CURB_RADIUS - 0.055, CURB_Y)
			var curb_a := _round(start, CURB_RADIUS, soffit_y)
			var curb_b := _round(end, CURB_RADIUS, soffit_y)
			var outer_a := _round(start, CURB_RADIUS / cos(start - angle), soffit_y)
			var outer_b := _round(end, CURB_RADIUS / cos(end - angle), soffit_y)
			var rim_a := curb_a + Vector3.UP * (CURB_Y - soffit_y)
			var rim_b := curb_b + Vector3.UP * (CURB_Y - soffit_y)
			# Expose the underside of the round curb on the flat wall heads.
			_quad(ledge, curb_b, curb_a, outer_a, outer_b, [
				Vector2((inverse * curb_b).x, 0), Vector2((inverse * curb_a).x, 0),
				Vector2((inverse * outer_a).x, 0.32), Vector2((inverse * outer_b).x, 0.32)])
			_quad(ledge, curb_b, rim_b, rim_a, curb_a, [
				Vector2((inverse * curb_b).x, 0), Vector2((inverse * curb_b).x, 0.22),
				Vector2((inverse * curb_a).x, 0.22), Vector2((inverse * curb_a).x, 0)])
			_quad(collar, inner_b, inner_a, rim_a, rim_b)
			_quad(collar, inner_b, inner_a, inner_a - Vector3.UP * 0.12, inner_b - Vector3.UP * 0.12)
		_beam(room, a + Vector3.UP * 0.18, b + Vector3.UP * 0.18, 0.10, 0.15, timber)
	# Keep the face normals so each fold meets along a sharp line.
	var walls := MeshInstance3D.new()
	walls.name = "OctagonalWalls"
	walls.mesh = wall.commit()
	walls.material_override = wash
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	walls.layers |= WALL_LAYER
	room.add_child(walls)
	_mesh(room, ledge, wash, "MasonryLedge").layers |= WALL_LAYER
	_mesh(room, collar, timber, "WallCurb")
	for plank in 38:
		var x := (plank + 0.5) * (CURB_RADIUS * 2.0 / 38.0) - CURB_RADIUS
		var depth := 2.0 * minf(CURB_RADIUS, CURB_RADIUS * sqrt(2.0) - absf(x))
		_box(room, Vector3(x, -0.05, 0), Vector3(CURB_RADIUS * 2.0 / 38.0 - 0.001, 0.10, depth), timber)
	_build_south_steps(room)


func _build_south_steps(room: Node3D) -> void:
	var steps := Node3D.new()
	steps.name = "SouthSteps"
	steps.position = Vector3(1.39, 0, 2.85)
	room.add_child(steps)
	var wood := _finish(Color(0.52, 0.42, 0.30))
	var clock := _finish(Color(0.28, 0.27, 0.25), 0.35)
	_box(steps, Vector3(0, 0.508, 0.19), Vector3(0.762, 1.016, 0.584), clock, "ClockBox")
	_box(steps, Vector3(0, 1.123, 0.22), Vector3(0.82, 0.075, 0.69), wood, "Platform")
	for index in 5:
		var height := (index + 1) * 0.1925
		var z := -1.125 + index * 0.22
		_box(steps, Vector3(0, height - 0.025, z), Vector3(0.77, 0.05, 0.22), wood, "Tread")
	for x in [-0.36, 0.36]:
		var foot := Vector3(x, 0.10, -1.23)
		var landing := Vector3(x, 1.05, -0.13)
		_beam(steps, foot, landing, 0.08, 0.11, wood)
		var upper := Vector3(x, 1.15, -0.11)
		var end := Vector3(x, 1.15, 0.52)
		for base in [foot, upper, end]:
			_beam(steps, base, base + Vector3.UP * 0.77, 0.065, 0.065, wood)
		_beam(steps, foot + Vector3.UP * 0.77, upper + Vector3.UP * 0.77, 0.062, 0.052, wood)
		_beam(steps, upper + Vector3.UP * 0.77, end + Vector3.UP * 0.77, 0.062, 0.052, wood)
	_beam(steps, Vector3(-0.36, 1.92, 0.52), Vector3(0.36, 1.92, 0.52), 0.062, 0.052, wood)

	for part: MeshInstance3D in steps.get_children():
		part.layers |= WALL_LAYER


func _arched_face(recess: float, radius: float) -> ArrayMesh:
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall.set_smooth_group(-1)
	var half_face := CURB_RADIUS * tan(PI / 8.0)
	var spring := 2.11
	var reveal := PackedVector3Array([Vector3(-radius, 0, 0)])
	for segment in 21:
		var angle := PI * (1.0 - segment / 20.0)
		reveal.append(Vector3(radius * cos(angle), spring + radius * sin(angle), 0))
	reveal.append(Vector3(radius, 0, 0))
	wall.set_color(Color.WHITE)
	_wall_quad(wall, Vector3(-half_face, 0, 0), reveal[0],
		Vector3(-radius, CURB_Y, 0), Vector3(-half_face, CURB_Y, 0))
	_wall_quad(wall, reveal[-1], Vector3(half_face, 0, 0),
		Vector3(half_face, CURB_Y, 0), Vector3(radius, CURB_Y, 0))
	var center := Vector3(0, spring, recess)
	for index in reveal.size() - 1:
		var a := reveal[index]
		var b := reveal[index + 1]
		if index > 0 and index < reveal.size() - 2:
			wall.set_color(Color.WHITE)
			_wall_quad(wall, a, b, Vector3(b.x, CURB_Y, 0), Vector3(a.x, CURB_Y, 0))
		var back_a := Vector3(a.x * 0.95, a.y - maxf(a.y - spring, 0) * 0.05, recess)
		var back_b := Vector3(b.x * 0.95, b.y - maxf(b.y - spring, 0) * 0.05, recess)
		wall.set_color(Color(0.34, 0.34, 0.34))
		_wall_quad(wall, b, a, back_a, back_b)
		wall.set_color(Color.WHITE)
		for point: Vector3 in [center, back_b, back_a]:
			wall.set_uv(Vector2(point.x, point.y))
			wall.add_vertex(point)
	for point: Vector3 in [center, Vector3(-radius * 0.95, 0, recess), Vector3(radius * 0.95, 0, recess)]:
		wall.set_uv(Vector2(point.x, point.y))
		wall.add_vertex(point)
	wall.generate_normals()
	return wall.commit()


func _wall_quad(wall: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_quad(wall, a, b, c, d, [Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(c.x, c.y), Vector2(d.x, d.y)])


func _build_roof(azimuth: float) -> void:
	roof = Node3D.new()
	roof.name = "Roof"
	roof.rotation.y = deg_to_rad(180.0 - azimuth)
	add_child(roof)
	var painted_zinc := ShaderMaterial.new()
	painted_zinc.shader = SHELL_FINISH
	var roof_iron := _finish(Color(0.42, 0.41, 0.39), 0.34)
	_build_roof_lining()
	for segment in 56:
		var a := _roof_section(segment / 56.0)
		var b := _roof_section((segment + 1) / 56.0)
		_beam(roof, a[1], b[1], 0.079, 0.084, roof_iron)
		_beam(roof, a[0] - Vector3.UP * 0.085, b[0] - Vector3.UP * 0.085, 0.13, 0.12, roof_iron)
	var hinge := _roof_section(0.0)
	var far_edge := _roof_section(1.0)
	for segment in 2:
		_beam(roof, hinge[segment] + Vector3.RIGHT * 0.047,
			hinge[segment + 1] + Vector3.RIGHT * 0.047, 0.094, 0.115, roof_iron).layers |= SLIT_RIM_LAYER
		_beam(roof, far_edge[segment] - Vector3.RIGHT * 0.047,
			far_edge[segment + 1] - Vector3.RIGHT * 0.047, 0.094, 0.115, roof_iron).layers |= SLIT_RIM_LAYER
		var shutter := Node3D.new()
		shutter.name = ["LowerShutter", "UpperShutter"][segment]
		shutter.position = hinge[segment]
		roof.add_child(shutter)
		var slope := hinge[segment + 1] - hinge[segment]
		var width := Vector3.LEFT * SLIT_WIDTH
		var panel := SurfaceTool.new()
		panel.begin(Mesh.PRIMITIVE_TRIANGLES)
		_quad(panel, width, Vector3.ZERO, slope, width + slope,
			[Vector2.ZERO, Vector2(SLIT_WIDTH, 0), Vector2(SLIT_WIDTH, slope.length()), Vector2(0, slope.length())])
		_mesh(shutter, panel, painted_zinc, "ZincPanel")
		for strip in [0.09, 0.50, 0.91]:
			var inset := slope * float(strip)
			_beam(shutter, inset, inset + width, 0.035, 0.037, roof_iron)
		shutters.append(shutter)
		hinge_axes.append(slope.normalized())
	if not moonlit:
		for part: MeshInstance3D in roof.find_children("*", "MeshInstance3D", true, false):
			part.layers = ROOF_LAYER | (part.layers & SLIT_RIM_LAYER)


func _build_roof_lining() -> void:
	var sheets := SurfaceTool.new()
	var hoops := SurfaceTool.new()
	var fixings := SurfaceTool.new()
	for surface: SurfaceTool in [sheets, hoops, fixings]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sheets_paint := _lining_paint(1.0)
	var ribs := _lining_paint(0.59)
	var hoop_paint := _lining_paint(0.43)
	for slope in 2:
		# Lower posts and upper rafters have about the same pitch at their foot.
		var columns := 112 if slope == 0 else 88
		var rows := 16 if slope == 0 else 14
		var feet := PackedVector3Array()
		var heads := PackedVector3Array()
		for column in columns + 1:
			var section := _roof_section(float(column) / columns)
			feet.append(section[slope])
			heads.append(section[slope + 1])
			if column > 0 and column < columns and column % 2 == 0:
				var rib := _beam(roof, feet[column], heads[column], 0.050 if slope == 0 else 0.039, 0.054, ribs)
				var box := rib.mesh as BoxMesh
				box.size = Vector3(box.size.y, box.size.x, box.size.z)
				rib.quaternion *= Quaternion(Vector3.BACK, PI * 0.5)
		for column in columns:
			var u := column * 0.20
			var v := feet[column].distance_to(heads[column])
			_quad(sheets, feet[column], feet[column + 1], heads[column + 1], heads[column],
				[Vector2(u, 0), Vector2(u + 0.20, 0), Vector2(u + 0.20, v), Vector2(u, v)])
		var crossings := PackedVector3Array()
		for row in rows + 1:
			for column in columns + 1:
				var point := feet[column].lerp(heads[column], float(row) / rows)
				var inward := point.direction_to(Vector3(0, CURB_Y, 0))
				crossings.append(point + inward * 0.012)
				if row > 0 and row < rows and column > 0 and column < columns and (row + column) % 2 == 0:
					var center := point + inward * 0.016
					var u := inward.cross(Vector3.UP).normalized() * 0.013
					var v := inward.cross(u).normalized() * 0.010
					_quad(fixings, center - u - v, center + u - v, center + u + v, center - u + v)
		for row in rows:
			for column in range(row % 2, columns + 1, 2):
				var a := crossings[row * (columns + 1) + column]
				for next in [column - 1, column + 1]:
					if next < 0 or next > columns:
						continue
					var b := crossings[(row + 1) * (columns + 1) + next]
					var width := (b - a).cross(a.direction_to(Vector3(0, CURB_Y, 0))).normalized() * 0.007
					_quad(hoops, a - width, a + width, b + width, b - width)
	_mesh(roof, sheets, sheets_paint, "ZincSheets")
	_mesh(roof, hoops, hoop_paint, "HoopIron")
	_mesh(roof, fixings, hoop_paint, "HoopFixings")


func _lining_paint(coverage: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = SHELL_FINISH
	paint.set_shader_parameter("coverage", coverage)
	paint.set_shader_parameter("lamp_level", 0.0 if moonlit else 1.0)
	shell_paints.append(paint)
	return paint


func _roof_section(fraction: float) -> PackedVector3Array:
	var half := SLIT_WIDTH * 0.5
	var lower := asin(half / CURB_RADIUS)
	var upper := asin(half / BELT_RADIUS)
	return PackedVector3Array([
		_round(lerpf(lower, TAU - lower, fraction), CURB_RADIUS, CURB_Y),
		_round(lerpf(upper, TAU - upper, fraction), BELT_RADIUS, BELT_Y),
		CROWN + Vector3.RIGHT * (half * cos(PI * fraction)),
	])


func _build_telescope() -> void:
	var scope := NORTHUMBERLAND.instantiate() as Node3D
	scope.name = "Telescope"
	add_child(scope)
	var bearing := NightSky.direction(MOONLIT_HYADES if moonlit else HYADES)
	var equatorial := Basis(Vector3.RIGHT, deg_to_rad(37.8)) * bearing
	NorthumberlandPose.apply(scope, asin(equatorial.y), atan2(-equatorial.x, equatorial.z))
	if not moonlit:
		for member: MeshInstance3D in scope.find_children("*", "MeshInstance3D", true, false):
			member.layers |= SLIT_SHADOW_LAYER


func _build_instrument_reflections() -> void:
	var lamp := $Desk/Lamp/Shade/Key as SpotLight3D
	for member: MeshInstance3D in $Telescope.find_children("*", "MeshInstance3D", true, false):
		for surface in member.mesh.get_surface_count():
			var finish := member.get_active_material(surface) as StandardMaterial3D
			if finish == null or finish.metallic <= 0.0:
				continue
			member.layers |= INSTRUMENT_REFLECTION_LAYER
			if member.name in [&"Breech, declination arc and slow-motion controls",
					&"Sliding drawtube and ocular", &"Objective control rods and keeps",
					&"Finder and two adjustable saddles"] and (String(finish.resource_name).containsn("brass")
					or finish.resource_name == "Lacquered breech with scan wear"):
				if not instrument_brass.has(finish.resource_name):
					var lacquer := ShaderMaterial.new()
					lacquer.shader = INSTRUMENT_BRASS
					lacquer.set_shader_parameter("albedo_map", finish.albedo_texture)
					lacquer.set_shader_parameter("roughness_map", finish.roughness_texture)
					lacquer.set_shader_parameter("metallic", finish.metallic)
					lacquer.set_shader_parameter("roughness_scale", finish.roughness * 0.90)
					lacquer.set_shader_parameter("lamp_position", lamp.global_position)
					lacquer.set_shader_parameter("lamp_axis", -lamp.global_basis.z)
					lacquer.set_shader_parameter("lamp_tint", lamp.light_color)
					lacquer.set_shader_parameter("lamp_edge", cos(deg_to_rad(lamp.spot_angle)))
					instrument_brass[finish.resource_name] = lacquer
				member.set_surface_override_material(surface, instrument_brass[finish.resource_name])
			elif member.name in [&"Split four-foot iron declination cradle",
					&"Two braced fir prisms and their iron end polygons"] and finish.resource_name == "Blued and turned steel":
				var steel := finish.duplicate() as StandardMaterial3D
				steel.albedo_color = Color(1.0, 0.60, 0.39)
				member.set_surface_override_material(surface, steel)
	# Capture the desk's lit pool and its bounce on the masonry for the metal alone.
	var probe := ReflectionProbe.new()
	probe.name = "InstrumentReflections"
	probe.position = Vector3(0.0, 2.1, 0.0)
	probe.size = Vector3(6.0, 5.0, 6.0)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.cull_mask = DESK_BOUNCE_LAYER | WALL_LAYER
	probe.reflection_mask = INSTRUMENT_REFLECTION_LAYER
	probe.intensity = INSTRUMENT_REFLECTION_ENERGY
	add_child(probe)


func _build_desk() -> void:
	var desk := Node3D.new()
	desk.name = "Desk"
	desk.rotation.y = deg_to_rad(180.0 - DESK_AZIMUTH)
	desk.position = Vector3(1.00, 0, -0.35)
	add_child(desk)
	var oak := _finish(Color.WHITE)
	oak.albedo_texture = preload("res://slice3d/assets/wood/wood_table_large_diff_2k.jpg")
	oak.normal_enabled = true
	oak.normal_texture = preload("res://slice3d/assets/wood/wood_table_large_nor_gl_2k.jpg")
	oak.normal_scale = 0.38
	oak.roughness_texture = preload("res://slice3d/assets/wood/wood_table_large_rough_2k.jpg")
	oak.texture_filter = timber.texture_filter
	oak.uv1_triplanar = true
	if not moonlit:
		oak.albedo_color = Color(0.70, 0.85, 0.92)
		oak.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	# Keep the rear edge and desk origin fixed while clearing the frame at the near edge.
	var lift := Vector3.UP * 0.020
	_box(desk, Vector3(0, 0.755, 0.10) + lift, Vector3(1.55, 0.075, 0.540 if moonlit else 0.528), oak, "Top")
	_box(desk, Vector3(0, 0.661, 0.10) + lift, Vector3(1.46, 0.13, 0.44), timber)
	for x in [-0.68, 0.68]:
		for z in [-0.075, 0.275]:
			_box(desk, Vector3(x, 0.35, z), Vector3(0.075, 0.70, 0.075), timber)
	var slot := Marker3D.new()
	slot.name = "OrrerySlot"
	slot.position = Vector3(-0.40, 0.793, 0.100) + lift
	desk.add_child(slot)
	if not orrery_path.is_empty():
		slot.add_child((load(orrery_path) as PackedScene).instantiate())
	var paper := _finish(Color(0.79, 0.79, 0.71) if moonlit else Color(0.34, 0.33, 0.31))
	paper.roughness_texture = preload("res://slice3d/assets/ledger/paper001_roughness.jpg")
	paper.texture_filter = timber.texture_filter
	if not moonlit:
		paper.metallic_specular = 0.16
	_box(desk, Vector3(0.045, 0.798, LEDGER_Z) + lift, Vector3(0.39, 0.011, 0.27), iron, "LedgerCover")
	var left := paper.duplicate() as StandardMaterial3D
	left.albedo_texture = preload("assets/observing_book_left.png")
	paper.albedo_texture = preload("assets/observing_book_right.png")
	_box(desk, Vector3(-0.047, 0.807, LEDGER_Z) + lift, Vector3(0.178, 0.010, 0.252), paper, "LedgerRightPage")
	_box(desk, Vector3(0.137, 0.807, LEDGER_Z) + lift, Vector3(0.178, 0.010, 0.252), left, "LedgerLeftPage")
	_beam(desk, Vector3(0.069, 0.818, LEDGER_Z - 0.044) + lift,
		Vector3(0.163, 0.818, LEDGER_Z + 0.037) + lift, 0.008, 0.008, iron)
	var lamp := LAMP.instantiate() as Node3D
	lamp.get_node("EnamelFill").free()
	lamp.position = Vector3(0.48, 0.793, 0.09) + lift
	lamp.rotation.y = PI
	desk.add_child(lamp)
	var key := lamp.get_node("Shade/Key") as SpotLight3D
	key.light_cull_mask = 3
	key.light_color = Color(1.0, 0.81, 0.58)
	key.light_energy = 3.1 if moonlit else LAMP_ENERGY
	key.spot_range = 2.45
	key.spot_angle = 53.0
	key.look_at(desk.to_global(Vector3(0.015, 0.77, 0.03) + lift))
	if not moonlit:
		var bounce := OmniLight3D.new()
		bounce.name = "Bounce"
		bounce.position = Vector3(0.015, 0.90, 0.03) + lift
		bounce.light_color = Color(1.0, 0.85, 0.69)
		bounce.light_energy = BOUNCE_ENERGY
		bounce.light_specular = 0.0
		# The lining shader models the broad reflection from the same pool.
		bounce.light_cull_mask = DESK_BOUNCE_LAYER | SLIT_RIM_LAYER | SLIT_SHADOW_LAYER
		for mesh: MeshInstance3D in desk.find_children("*", "MeshInstance3D", true, false):
			mesh.layers |= DESK_BOUNCE_LAYER
		bounce.omni_range = 10.0
		bounce.omni_attenuation = 1.15
		desk.add_child(bounce)
		var wash := OmniLight3D.new()
		wash.name = "RoomBounce"
		wash.position = bounce.position
		wash.light_color = Color(1.0, 0.84, 0.64)
		wash.light_energy = ROOM_BOUNCE_ENERGY
		wash.light_specular = 0.0
		wash.light_cull_mask = WALL_LAYER
		wash.shadow_enabled = true
		wash.shadow_caster_mask = WALL_LAYER | SLIT_SHADOW_LAYER
		wash.omni_range = 10.0
		wash.omni_attenuation = 0.65
		desk.add_child(wash)


func _build_cameras() -> void:
	var cameras := Node3D.new()
	cameras.name = "Cameras"
	add_child(cameras)
	var desk := get_node("Desk") as Node3D
	var standing := Vector3(2.90, 1.40, -1.70)
	_camera(cameras, "Establishing", standing,
		standing + NightSky.direction(Vector2(15.0, 226.0)), 65.0)
	_camera(cameras, "ArmLength", desk.to_global(Vector3(0.05, 1.19, -0.58)),
		desk.to_global(Vector3(0.05, 0.81, -0.10)), 52)
	var eye := desk.to_global(Vector3(0.05, 1.36, -0.75))
	_camera(cameras, "Seat", eye, eye + NightSky.direction(Vector2(45.0, DESK_AZIMUTH)), 69.0)
	var hyades := MOONLIT_HYADES if moonlit else HYADES
	var slit_eye := Vector3(0, 1.50, 0.60)
	_camera(cameras, "Slit", slit_eye, slit_eye + NightSky.direction(hyades), 21)


func _build_animation() -> void:
	var player := AnimationPlayer.new()
	player.name = "ShutterAnimation"
	add_child(player)
	var opening := Animation.new()
	opening.length = 4 if moonlit else OPEN_SECONDS
	var track := opening.add_track(Animation.TYPE_VALUE)
	opening.track_set_path(track, NodePath(".:opening_progress"))
	opening.track_insert_key(track, 0.0, 0.0)
	opening.track_insert_key(track, opening.length, 1.0)
	var library := AnimationLibrary.new()
	library.add_animation("open", opening)
	player.add_animation_library("", library)
	player.animation_finished.connect(func(_animation: StringName) -> void:
		_bus.caption_requested.emit("act1.hyades", EpicEventBus.Act.CAMBRIDGE))
	player.play("open")
	player.advance(0)


func _camera(parent: Node3D, label: String, eye: Vector3, target: Vector3, fov: float) -> Camera3D:
	var camera := Camera3D.new()
	camera.name = label
	camera.position = eye
	camera.fov = fov
	camera.far = 150.0
	parent.add_child(camera)
	camera.look_at(target)
	return camera


func _round(angle: float, radius: float, height: float) -> Vector3:
	return Vector3(sin(angle) * radius, height, cos(angle) * radius)


func _finish(color: Color, metalness := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metalness
	material.roughness = 0.72
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		uvs: Array[Vector2] = []) -> void:
	var points := [a, b, c, d]
	for index in [0, 1, 2, 0, 2, 3]:
		if not uvs.is_empty():
			surface.set_uv(uvs[index])
		surface.add_vertex(points[index])


func _mesh(parent: Node3D, surface: SurfaceTool, material: Material, label: String) -> MeshInstance3D:
	surface.generate_normals()
	if material is StandardMaterial3D and material.normal_enabled and not material.uv1_triplanar:
		surface.generate_tangents()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = surface.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(instance)
	return instance


func _box(parent: Node3D, center: Vector3, size: Vector3, material: Material, label := "") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	if not label.is_empty():
		instance.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = center
	parent.add_child(instance)
	return instance


func _beam(parent: Node3D, start: Vector3, end: Vector3, width: float, depth: float,
		material: Material) -> MeshInstance3D:
	var delta := end - start
	var instance := _box(parent, (start + end) * 0.5, Vector3(width, delta.length(), depth), material)
	instance.quaternion = Quaternion(Vector3.UP, delta.normalized())
	return instance
