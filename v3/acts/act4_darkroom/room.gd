extends Node3D
## Cambridge Observatory, late August 1919. The worktop of the bench is y = 0.

const Slab := preload("res://slice3d/scripts/bevelled_slab.gd")
const BOUNCE := preload("res://v3/acts/act4_darkroom/bounced_finish.gdshader")
const WOOD := preload("res://slice3d/assets/wood/wood_table_large_diff_2k.jpg")
const WOOD_NORMAL := preload("res://slice3d/assets/wood/wood_table_large_nor_gl_2k.jpg")
const WOOD_ROUGH := preload("res://slice3d/assets/wood/wood_table_large_rough_2k.jpg")
const PAPER := preload("res://slice3d/assets/ledger/paper001_color.jpg")
const PAPER_ROUGH := preload("res://slice3d/assets/ledger/paper001_roughness.jpg")
const TELEGRAM_PRINT := preload("res://v3/acts/act4_darkroom/telegram.png")
const BOX_LABEL_PRINT := preload("res://v3/acts/act4_darkroom/plate_labels.png")
const PlayerHand := preload("res://v3/assets/player_hand/player_hand.tscn")

const WINDOW := Vector3(1.27, 0.46, -2.58)
const ENVELOPE := Vector3(0.32, 0.001, 0.142)
const FLOOR := -0.79
const ROOM_LAYER := 32

var _rain_material: ShaderMaterial
var _rain_time := 0.0

var oak := _room_finish(Color(0.66, 0.59, 0.51))
var moulding := _room_finish(Color(0.56, 0.49, 0.41))
var boxwood := _room_finish(Color(0.72, 0.65, 0.56))
var plaster := _room_finish(Color(0.55, 0.52, 0.47), false)
var painted_wood := _finish(Color(0.55, 0.54, 0.49), WOOD, WOOD_NORMAL, WOOD_ROUGH)
var sill_wood := _finish(Color(0.46, 0.34, 0.25), WOOD, WOOD_NORMAL, WOOD_ROUGH)
var buff := _finish(Color(0.87, 0.75, 0.57), PAPER, null, PAPER_ROUGH)


func _ready() -> void:
	for wood in [painted_wood, sill_wood]:
		wood.uv1_triplanar = true
		wood.uv1_scale = Vector3(1.2, 0.65, 1.5)
		wood.metallic_specular = 0.25

	_build_shell()
	_build_sash()
	_build_furniture()
	_build_spare_plate()
	_build_arm()
	var act := get_parent()
	act.ready.connect(func() -> void:
		V3Soundscape.attach(act, null, null, true).play_act(EpicEventBus.Act.DARKROOM),
		CONNECT_ONE_SHOT)


func _process(delta: float) -> void:
	if not GameSettings.reduced_motion:
		_rain_time += delta
	_rain_material.set_shader_parameter("rain_time", _rain_time)


func _build_shell() -> void:
	# Two jambs, a breast and a lintel leave a true opening behind the sash.
	_box(Vector3(-0.45, 0.68, -2.65), Vector3(2.29, 2.94, 0.12), plaster)
	_box(Vector3(1.91, 0.68, -2.65), Vector3(0.19, 2.94, 0.12), plaster)
	_box(Vector3(1.27, -0.437, -2.65), Vector3(1.15, 0.706, 0.12), plaster)
	_box(Vector3(1.27, 1.548, -2.65), Vector3(1.15, 1.20, 0.12), plaster)
	_box(Vector3(-1.66, 0.69, -0.95), Vector3(0.13, 2.96, 3.45), plaster)
	_box(Vector3(2.07, 0.69, -0.95), Vector3(0.13, 2.96, 3.45), plaster)
	_box(Vector3(0.2, 2.14, -0.95), Vector3(3.83, 0.08, 3.45), plaster)
	for i in 19:
		_box(Vector3(-1.6 + (i + 0.5) * 0.191, FLOOR - 0.018, -0.95),
			Vector3(0.189, 0.036, 3.45), moulding)

	# Recessed oak field panels with rails running around both returns.
	_box(Vector3(-0.45, -0.21, -2.572), Vector3(2.28, 1.16, 0.058), oak)
	for i in 5:
		var x := -1.36 + i * 0.456
		_box(Vector3(x, -0.20, -2.536), Vector3(0.37, 0.94, 0.023), moulding, 0.012)
		_box(Vector3(x, -0.20, -2.517), Vector3(0.32, 0.87, 0.026), oak, 0.012)
	for x: float in [-1.577, 1.998]:
		_box(Vector3(x, -0.21, -0.95), Vector3(0.05, 1.16, 3.32), oak)
		_box(Vector3(x, 0.38, -0.95), Vector3(0.083, 0.085, 3.32), moulding, 0.009)
		for i in 7:
			_box(Vector3(x, -0.19, -2.52 + i * 0.47), Vector3(0.077, 1.04, 0.052), moulding)
	_box(Vector3(-0.45, 0.38, -2.541), Vector3(2.30, 0.084, 0.115), moulding, 0.009)
	_box(Vector3(0.20, FLOOR + 0.052, -2.54), Vector3(3.61, 0.104, 0.086), moulding, 0.007)


func _build_sash() -> void:
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://v3/acts/act4_darkroom/window.gdshader")
	_rain_material = wet
	var glazing := MeshInstance3D.new()
	glazing.name = "RainGlass"
	glazing.mesh = QuadMesh.new()
	glazing.mesh.size = Vector2(1.15, 1.04)
	glazing.material_override = wet
	glazing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glazing.position = WINDOW
	add_child(glazing)

	for x: float in [-0.57, 0.57]:
		_box(WINDOW + Vector3(x, 0, 0.052), Vector3(0.094, 1.15, 0.12), painted_wood, 0.008)
	for y: float in [-0.51, -0.015, 0.51]:
		_box(WINDOW + Vector3(0, y, 0.049), Vector3(1.145, 0.055, 0.083), painted_wood, 0.006)
	for y: float in [-0.26, 0.25]:
		_box(WINDOW + Vector3(0, y, 0.057), Vector3(0.023, 0.49, 0.043), painted_wood, 0.004)
	_box(WINDOW + Vector3(0, -0.545, 0.088), Vector3(1.33, 0.064, 0.28), sill_wood, 0.008)

	_build_telegram()

	# Sky spill begins at the opening and falls off across the room.
	var sky := OmniLight3D.new()
	sky.name = "WindowSpill"
	sky.position = WINDOW + Vector3(0.0, 0.03, 0.28)
	sky.light_color = Color(0.62, 0.75, 0.93)
	sky.light_energy = 0.44
	sky.light_specular = 0.36
	sky.light_cull_mask = ROOM_LAYER | 2
	sky.omni_range = 3.8
	sky.omni_attenuation = 1.22
	sky.shadow_enabled = true
	add_child(sky)


func _build_telegram() -> void:
	var fold := Node3D.new()
	fold.name = "TelegramFold"
	fold.position = WINDOW + Vector3(0.46, -0.511, 0.173)
	fold.rotation_degrees.y = -11.0
	add_child(fold)
	_box(Vector3.ZERO, Vector3(0.181, 0.0015, 0.113), buff, 0.0005, fold)
	var back := _box(Vector3(0, 0.0155, -0.054), Vector3(0.181, 0.0008, 0.031), buff, 0.0002, fold)
	back.rotation_degrees.x = -87.0
	var printed := _printed_paper(TELEGRAM_PRINT)
	var form := _box(Vector3(0, 0.016, 0), Vector3(0.181, 0.0008, 0.113), printed, 0.0002, fold)
	form.material_override = printed
	form.rotation_degrees.x = 16.0
	form.name = "Telegram"
	for panel in [back, form]:
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_furniture() -> void:
	for shelf_y: float in [0.26, 0.54]:
		_box(Vector3(-0.36, shelf_y, -2.40), Vector3(1.73, 0.034, 0.31), oak, 0.006)
		for x: float in [-1.15, 0.43]:
			_box(Vector3(x, shelf_y - 0.087, -2.459), Vector3(0.051, 0.147, 0.189), moulding, 0.021)
	var label_index := 0
	for offset: Vector3 in [Vector3(-1.02, 0.277, -2.43), Vector3(-0.56, 0.277, -2.40),
			Vector3(-0.30, 0.277, -2.42), Vector3(0.20, 0.277, -2.43),
			Vector3(-0.81, 0.557, -2.45), Vector3(0.27, 0.557, -2.42)]:
		_box(offset + Vector3(0, 0.047, 0), Vector3(0.22, 0.094, 0.207), boxwood, 0.004)
		_box(offset + Vector3(0, 0.099, 0), Vector3(0.232, 0.02, 0.217), oak, 0.004)
		var label_center := offset + Vector3(0.014, 0.056, 0.105)
		_box(label_center, Vector3(0.077, 0.029, 0.002), buff, 0.0005)
		var label := MeshInstance3D.new()
		label.name = "PlateBoxLabel%d" % label_index
		label.position = label_center + Vector3(0, 0, 0.0011)
		label.layers = ROOM_LAYER
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var quad := QuadMesh.new()
		quad.size = Vector2(0.077, 0.029)
		label.mesh = quad
		var print_finish := _printed_paper(BOX_LABEL_PRINT)
		print_finish.emission_energy_multiplier = 0.095
		print_finish.uv1_scale = Vector3(1.0 / 3.0, 0.5, 1.0)
		print_finish.uv1_offset = Vector3(label_index % 3 / 3.0, floorf(label_index / 3.0) * 0.5, 0.0)
		label.material_override = print_finish
		add_child(label)
		label_index += 1

	var desk := Vector3(-0.11, -0.075, -2.15)
	_box(desk, Vector3(1.61, 0.055, 0.62), oak, 0.008)
	_box(desk + Vector3(0, -0.094, 0), Vector3(1.47, 0.138, 0.53), moulding, 0.006)
	for x: float in [-0.49, 0.0, 0.49]:
		_box(desk + Vector3(x, -0.090, 0.274), Vector3(0.466, 0.091, 0.021), oak, 0.004)
		_box(desk + Vector3(x, -0.090, 0.299), Vector3(0.058, 0.017, 0.027), boxwood, 0.006)
	for x: float in [-0.69, 0.69]:
		for z: float in [-0.233, 0.233]:
			_box(desk + Vector3(x, -0.400, z), Vector3(0.071, 0.63, 0.072), oak, 0.009)

	var chair := Node3D.new()
	chair.position = Vector3(0.48, FLOOR, -1.60)
	chair.rotation_degrees.y = 16.0
	add_child(chair)
	_box(Vector3(0, 0.44, 0), Vector3(0.44, 0.052, 0.39), oak, 0.016, chair)
	for x: float in [-0.181, 0.181]:
		_box(Vector3(x, 0.224, -0.156), Vector3(0.04, 0.448, 0.045), oak, 0.006, chair)
		var stile := _box(Vector3(x, 0.456, 0.164),
			Vector3(0.044, 0.914, 0.046), oak, 0.007, chair)
		stile.rotation_degrees.x = 6.0
	_box(Vector3(0, 0.858, 0.204), Vector3(0.413, 0.085, 0.048), oak, 0.014, chair)
	_box(Vector3(0, 0.57, 0.178), Vector3(0.367, 0.042, 0.039), oak, 0.006, chair)
	for x: float in [-0.103, 0.0, 0.103]:
		var slat := _box(Vector3(x, 0.718, 0.191), Vector3(0.028, 0.256, 0.020), oak, 0.004, chair)
		slat.rotation_degrees.x = 6.0


func _build_spare_plate() -> void:
	var sleeve := Node3D.new()
	sleeve.position = ENVELOPE
	sleeve.rotation_degrees.y = -9.0
	add_child(sleeve)
	var paper := _box(Vector3.ZERO, Vector3(0.206, 0.0020, 0.199), buff, 0.0007, sleeve)
	paper.layers |= 1

	var face := ShaderMaterial.new()
	face.shader = preload("res://v3/acts/act4_darkroom/spare_plate.gdshader")
	face.set_shader_parameter("negative", preload("res://slice3d/assets/plates/oxford.png"))
	var edge := _finish(Color(0.25, 0.22, 0.16, 0.06))
	edge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	edge.roughness = 0.22
	var glass := Slab.new()
	glass.size = Vector3(0.160, 0.002, 0.160)
	glass.position.y = 0.002
	glass.corner_cut = 0.0012
	glass.top_material = face
	glass.edge_material = edge
	# The buff sleeve transmits through both the faces and the thin glass perimeter.
	glass.bottom_material = face
	glass.layers = ROOM_LAYER | 1
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sleeve.add_child(glass)


func _build_arm() -> void:
	var hand := PlayerHand.instantiate() as Node3D
	hand.position = Vector3(0.242, 0.028, 0.235)
	hand.basis = Basis.looking_at(Vector3(-0.35, 0.065, -0.94), Vector3.UP)
	add_child(hand)
	# The palm rests on the desk while the forearm drops past its front edge.
	var forearm := Basis.looking_at(Vector3(-1.03, 1.02, -0.98), Vector3.UP)
	hand.get_node("Model/ShirtCuff").basis = hand.basis.inverse() * forearm
	var sleeve := hand.get_node("Model/CoatSleeve") as MeshInstance3D
	sleeve.basis = hand.basis.inverse() * forearm
	_bend_sleeve_at_elbow(sleeve)
	for part: MeshInstance3D in hand.find_children("*", "MeshInstance3D", true, false):
		part.layers = ROOM_LAYER | 1


func _bend_sleeve_at_elbow(sleeve: MeshInstance3D) -> void:
	# Below the desk, the upper arm turns toward the player instead of continuing toward the floor.
	var arrays := sleeve.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	for i in vertices.size():
		var distance := maxf(vertices[i].z - 0.220, 0.0)
		var slope := 3.2 * distance
		vertices[i].y += 1.6 * distance * distance
		var normal := normals[i]
		normal.z -= slope * normal.y
		normals[i] = normal.normalized()
		var tangent := Vector3(tangents[i * 4], tangents[i * 4 + 1] + slope * tangents[i * 4 + 2], tangents[i * 4 + 2]).normalized()
		tangents[i * 4] = tangent.x
		tangents[i * 4 + 1] = tangent.y
		tangents[i * 4 + 2] = tangent.z
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	sleeve.mesh = mesh


func _box(at: Vector3, size: Vector3, material: Material, bevel := 0.0,
		parent: Node3D = self) -> MeshInstance3D:
	var part: MeshInstance3D
	if bevel > 0.0:
		var slab := Slab.new()
		slab.size = size
		slab.bevel = minf(bevel, size.y * 0.45)
		slab.corner_cut = bevel
		slab.top_material = material
		slab.bottom_material = material
		slab.edge_material = material
		at.y -= size.y * 0.5
		part = slab
	else:
		part = MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh.material = material
		part.mesh = mesh
	part.position = at
	part.layers = ROOM_LAYER
	parent.add_child(part)
	return part


func _finish(color: Color, scan: Texture2D = null, normal: Texture2D = null,
		roughness: Texture2D = null) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = scan
	material.normal_enabled = normal != null
	material.normal_texture = normal
	material.normal_scale = 0.55
	material.roughness = 0.82
	material.roughness_texture = roughness
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return material


func _room_finish(color: Color, wood := true) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = BOUNCE
	material.set_shader_parameter("finish", color)
	material.set_shader_parameter("grain", WOOD)
	material.set_shader_parameter("wood", wood)
	return material


func _printed_paper(print_texture: Texture2D) -> StandardMaterial3D:
	var material := _finish(Color.WHITE, print_texture)
	material.metallic_specular = 0.0
	# The same dim ceiling return that lets the shelf's oak read in the dusk.
	material.emission_enabled = true
	material.emission = Color.WHITE
	material.emission_texture = print_texture
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission_energy_multiplier = 0.026
	return material
