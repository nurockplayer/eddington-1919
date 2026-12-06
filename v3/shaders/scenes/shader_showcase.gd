extends Node3D

const Surfaces := preload("res://v3/shaders/scenes/gallery_surfaces.gd")
const LENS_SHADER := preload("res://v3/shaders/lib/einstein_lensing.gdshader")
const RAIN_SHADER := preload("res://v3/shaders/lib/rain_glass_refraction.gdshader")
const SHAFT_SHADER := preload("res://v3/shaders/lib/volumetric_dust_shaft.gdshader")
const METAL_SHADER := preload("res://v3/shaders/lib/period_three_metal.gdshader")
const INK_SHADER := preload("res://v3/shaders/lib/ink_wet_dry.gdshader")

const TITLES := ["Eclipse plate", "Rain at sea", "Dust in a shaft of light",
	"Three instrument finishes", "Ink on laid paper"]
const SHAFTS := [
	["2600 K lamp", Vector3(-1.25, 2.52, 0.25), Vector3(0.42, 1.05, 0.1),
		0.12, 0.58, Color(1, 0.69, 0.40), 0.063],
	["Moonlit slit", Vector3(1.20, 2.74, -0.75), Vector3(-0.48, 0.84, 0.37),
		0.12, 0.37, Color(0.65, 0.76, 0.94), 0.043],
	["Burlington window", Vector3(-1.47, 2.69, -0.88), Vector3(0.67, 0.85, 0.39),
		0.35, 0.65, Color(0.94, 0.85, 0.68), 0.052],
]

var exhibits: Array[Node3D] = []
var lens: ShaderMaterial
var rain: ShaderMaterial
var shaft: ShaderMaterial
var ink: ShaderMaterial

var _timber: StandardMaterial3D
var _stone: StandardMaterial3D
var _iron: StandardMaterial3D
var _shaft_fixtures: Array[Node3D] = []
var _shaft_proxy: MeshInstance3D
var _shaft_index := 0
var _exhibit_index := 0
var _reduced_motion := false
var _newton := false
var _clock := 0.0
var _ink_clock := 0.0
@onready var _caption: Label = $Captions/Caption


func _ready() -> void:
	$Camera.look_at(Vector3(0, 1.38, 0))
	_timber = Surfaces.timber()
	_stone = _surface(Color("#343637"), 0.87)
	_iron = _surface(Color("#343839"), 0.52, 0.64)
	_box(self, Vector3(0, -0.14, -0.44), Vector3(12, 0.28, 12), _stone)
	_box(self, Vector3(0, 2.25, -3.9), Vector3(12, 4.5, 0.18), _timber)
	_box(self, Vector3(0, 0.22, -3.77), Vector3(12, 0.44, 0.10), _iron)
	var key := _spot(self, Vector3(-2.3, 3.45, 2.05), Color(1, 0.81, 0.63), 4.3, 33, 7)
	key.look_at(Vector3(-0.12, 1.25, 0))
	var bounce := _spot(self, Vector3(2.55, 1.92, -1.85), Color(0.62, 0.75, 0.9), 0.72, 40, 7)
	bounce.look_at(Vector3(0, 1.10, 0))

	for title in TITLES:
		var exhibit := Node3D.new()
		exhibit.name = title
		add_child(exhibit)
		exhibits.append(exhibit)
	_build_plate(exhibits[0])
	_build_rain(exhibits[1])
	_build_shaft(exhibits[2])
	_build_metals(exhibits[3])
	_build_ink(exhibits[4])
	_show_exhibit(0)
	advance_animation(0.0)


func _process(delta: float) -> void:
	advance_animation(delta)


func advance_animation(delta: float) -> void:
	if _reduced_motion:
		return
	_clock += delta
	_ink_clock = fposmod(_ink_clock + delta, 8.0)
	rain.set_shader_parameter("animation_seconds", _clock)
	shaft.set_shader_parameter("animation_seconds", _clock)
	ink.set_shader_parameter("animation_seconds", _ink_clock)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_5:
		var index: int = event.keycode - KEY_1
		if index == 2 and _exhibit_index == 2:
			_set_shaft((_shaft_index + 1) % SHAFTS.size())
		_show_exhibit(index)
	elif event.keycode == KEY_R:
		_reduced_motion = not _reduced_motion
		for material: ShaderMaterial in [rain, shaft, ink]:
			if _reduced_motion:
				material.set_shader_parameter("frozen_seconds",
					material.get_shader_parameter("animation_seconds"))
			material.set_shader_parameter("reduced_motion", _reduced_motion)
		_update_caption()
	elif event.keycode == KEY_L:
		_newton = not _newton
		lens.set_shader_parameter("limb_deflection_arcsec", 0.87 if _newton else 1.75)
		_update_caption()


func _show_exhibit(index: int) -> void:
	_exhibit_index = index
	for i in exhibits.size():
		exhibits[i].visible = i == index
	if index == 4:
		_ink_clock = 0.0
		ink.set_shader_parameter("animation_seconds", _ink_clock)
		if _reduced_motion:
			ink.set_shader_parameter("frozen_seconds", 4.2)
	_update_caption()


func _update_caption() -> void:
	var title: String = TITLES[_exhibit_index]
	if _exhibit_index == 0:
		title += "  ·  L  %s" % ("Newton 0.87″" if _newton else "Einstein 1.75″")
	elif _exhibit_index == 2:
		title += "  ·  3  %s" % SHAFTS[_shaft_index][0]
	var motion := "Resume motion" if _reduced_motion else "Freeze motion"
	_caption.text = "%s      /      1–5  Exhibits      /      R  %s" % [title, motion]


func _build_plate(parent: Node3D) -> void:
	lens = _shader_material(LENS_SHADER)
	var plane := Vector2(3.24, 2.25)
	var field_size := Vector2(10368.0, 7200.0)
	lens.set_shader_parameter("field_size_arcsec", field_size)
	lens.set_shader_parameter("star_field", Surfaces.eclipse_stars(field_size))
	lens.set_shader_parameter("photographic_negative", true)
	lens.set_shader_parameter("limb_deflection_arcsec", 1.75)
	_box(parent, Vector3(0, 1.60, -0.12), Vector3(3.53, 2.55, 0.19), _timber)
	_box(parent, Vector3(0, 0.22, -0.19), Vector3(3.32, 0.44, 0.62), _timber)
	_quad(parent, Vector3(0, 1.60, -0.017), plane, lens)
	for x: float in [-1.67, 1.67]:
		_box(parent, Vector3(x, 1.60, 0.009), Vector3(0.036, 2.36, 0.036), _iron)
	for y: float in [0.435, 2.765]:
		_box(parent, Vector3(0, y, 0.009), Vector3(3.37, 0.036, 0.036), _iron)


func _build_rain(parent: Node3D) -> void:
	rain = _shader_material(RAIN_SHADER)
	_quad(parent, Vector3(0, 1.90, -3.09), Vector2(10, 5), Surfaces.sea_twilight())
	for x: float in [-3.56, 3.56]:
		_box(parent, Vector3(x, 1.88, -0.10), Vector3(3.68, 3.76, 0.36), _timber)
	_box(parent, Vector3(0, 0.40, -0.09), Vector3(3.62, 0.80, 0.36), _timber)
	_box(parent, Vector3(0, 3.09, -0.09), Vector3(3.62, 0.63, 0.36), _timber)
	for x: float in [-0.81, 0.81]:
		_quad(parent, Vector3(x, 1.79, -0.063), Vector2(1.52, 1.98), rain)
	for x: float in [-1.62, 0.0, 1.62]:
		_box(parent, Vector3(x, 1.79, 0.0), Vector3(0.125, 2.04, 0.24), _timber)
	for y: float in [0.81, 2.77]:
		_box(parent, Vector3(0, y, 0.0), Vector3(3.44, 0.12, 0.28), _timber)
	_box(parent, Vector3(0, 0.70, 0.09), Vector3(3.54, 0.10, 0.39), _timber)


func _build_shaft(parent: Node3D) -> void:
	shaft = _shader_material(SHAFT_SHADER)
	_shaft_proxy = _box(parent, Vector3.ZERO, Vector3.ONE, shaft)
	_shaft_proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(parent, Vector3(0, 0.30, 0.05), Vector3(3.68, 0.60, 1.89), _timber)
	_box(parent, Vector3(0, 0.62, 0.05), Vector3(3.81, 0.07, 2.00), _stone)
	for i in SHAFTS.size():
		var spec: Array = SHAFTS[i]
		var mount := Node3D.new()
		parent.add_child(mount)
		_shaft_fixtures.append(mount)
		var source: Vector3 = spec[1]
		var stop: Vector3 = spec[2]
		var light_color: Color = spec[5]
		var outlet := Node3D.new()
		mount.add_child(outlet)
		outlet.position = source
		outlet.look_at(stop)
		if i == 0:
			var shade := CylinderMesh.new()
			shade.top_radius = 0.081
			shade.bottom_radius = 0.228
			shade.height = 0.21
			var shade_instance := _mesh(outlet, Vector3(0, 0, 0.108), shade,
				_surface(Color("#354338"), 0.36))
			shade_instance.rotation.x = PI * 0.5
			_quad(outlet, Vector3(0, 0, 0.001), Vector2(0.19, 0.115),
				_surface(light_color.darkened(0.08), 0.6, 0.0, true)).rotation.y = PI
		else:
			var opening := Vector2(0.15, 0.35) if i == 1 else Vector2(0.61, 0.47)
			_box(outlet, Vector3(0, 0, 0.028), Vector3(opening.x + 0.16, opening.y + 0.15, 0.15),
				_timber)
			_quad(outlet, Vector3(0, 0, -0.049), opening,
				_surface(light_color.darkened(0.12), 0.6, 0.0, true)).rotation.y = PI
		var key := _spot(mount, source + (stop - source).normalized() * 0.063,
			light_color, 5.4, 18.0, source.distance_to(stop) + 0.77)
		key.look_at(stop)

		var receiver := Node3D.new()
		mount.add_child(receiver)
		receiver.position = stop
		receiver.look_at(source)
		var side := float(spec[4]) * 2.16
		_box(receiver, Vector3(0, 0, 0.06), Vector3(side, side, 0.12), _stone)
		_box(mount, Vector3(stop.x, 0.69, stop.z), Vector3(0.34, 0.25, 0.47), _iron)
	_set_shaft(0)


func _set_shaft(index: int) -> void:
	_shaft_index = index
	for i in _shaft_fixtures.size():
		_shaft_fixtures[i].visible = i == index
	var spec: Array = SHAFTS[index]
	var source: Vector3 = spec[1]
	var stop: Vector3 = spec[2]
	var radius := Vector3.ONE * maxf(spec[3], spec[4])
	_shaft_proxy.position = (source + stop) * 0.5
	(_shaft_proxy.mesh as BoxMesh).size = (stop - source).abs() + radius * 2.0
	for pair in [["source_position", 1], ["stop_position", 2], ["source_radius", 3],
			["stop_radius", 4], ["light_color", 5], ["scattering", 6]]:
		shaft.set_shader_parameter(pair[0], spec[pair[1]])


func _build_metals(parent: Node3D) -> void:
	_box(parent, Vector3(0, 0.50, 0.02), Vector3(3.92, 1.0, 1.36), _timber)
	_box(parent, Vector3(0, 1.01, 0.02), Vector3(4.01, 0.10, 1.46), _stone)
	for preset in 3:
		var metal := _shader_material(METAL_SHADER)
		metal.set_shader_parameter("metal_preset", preset)
		metal.set_shader_parameter("finish_map", Surfaces.metal_finish(preset))
		var x := (preset - 1) * 1.22
		_box(parent, Vector3(x, 1.13, 0), Vector3(1.06, 0.14, 1.06), _timber)
		_mesh(parent, Vector3(x, 1.22, 0), _turned_sample(preset), metal)


func _turned_sample(preset: int) -> ArrayMesh:
	# Lathed radius/height profile with shallow turned shoulders and chamfered ends.
	var height: float = [0.85, 0.68, 0.47][preset]
	var profile := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.40, 0.0),
		Vector2(0.435, 0.025), Vector2(0.435, 0.087), Vector2(0.392, 0.112),
		Vector2(0.392, height - 0.093), Vector2(0.422, height - 0.067),
		Vector2(0.422, height - 0.023), Vector2(0.398, height), Vector2(0.0, height)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 144
	for band in range(profile.size() - 1):
		var rise := profile[band + 1] - profile[band]
		var slope := Vector2(rise.y, -rise.x).normalized()
		for side in SIDES:
			for corner in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1),
					Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := float(side + corner.x) / SIDES
				var direction := Vector2.from_angle(u * TAU)
				var point := profile[band + corner.y]
				surface.set_normal(Vector3(direction.x * slope.x, slope.y, direction.y * slope.x))
				surface.set_tangent(Plane(Vector3(-direction.y, 0, direction.x), 1.0))
				surface.set_uv(Vector2(u, 1.0 - point.y / height))
				surface.add_vertex(Vector3(direction.x * point.x, point.y, direction.y * point.x))
	return surface.commit()


func _build_ink(parent: Node3D) -> void:
	ink = _shader_material(INK_SHADER)
	ink.set_shader_parameter("stroke_map", Surfaces.ink_strokes())
	_box(parent, Vector3(0, 0.44, 0.0), Vector3(3.62, 0.88, 1.66), _timber)
	_box(parent, Vector3(0, 0.90, 0.0), Vector3(3.78, 0.09, 1.73), _stone)
	var board := Node3D.new()
	parent.add_child(board)
	board.position = Vector3(0, 1.42, 0.06)
	board.rotation_degrees.x = -37.0
	var cloth := _surface(Color("#2b3132"), 0.88)
	_box(board, Vector3(0, 0, -0.043), Vector3(2.92, 1.60, 0.09), cloth)
	_box(board, Vector3(0, 0, 0.009), Vector3(2.78, 1.48, 0.032),
		_surface(Color("#a89471"), 0.76))
	_quad(board, Vector3(0, 0, 0.026), Vector2(2.77, 1.47), ink)
	var reading_lamp := _spot(parent, Vector3(0.21, 3.39, 0.89),
		Color(1, 0.83, 0.65), 1.65, 31.0, 3.75)
	reading_lamp.look_at(board.position)


func _box(parent: Node3D, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent, position, mesh, material)


func _quad(parent: Node3D, position: Vector3, size: Vector2, material: Material) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	return _mesh(parent, position, mesh, material)


func _mesh(parent: Node3D, position: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.position = position
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _spot(parent: Node3D, position: Vector3, colour: Color, energy: float,
		angle: float, reach: float) -> SpotLight3D:
	var spot := SpotLight3D.new()
	spot.position = position
	spot.light_color = colour
	spot.light_energy = energy
	spot.spot_angle = angle
	spot.spot_range = reach
	spot.shadow_enabled = energy > 1.0
	parent.add_child(spot)
	return spot


func _surface(colour: Color, roughness: float, metallic := 0.0,
		unshaded := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.metallic = metallic
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _shader_material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material
