@tool
extends Node3D

@export var plaster: Material
@export var timber: Material
@export var amber_glass: Material
@export var green_glass: Material
@export var cork: Material
@export var enamel: Material

const HALF_WIDTH := 2.3
const HEIGHT := 3.05
const DADO := 0.98
const BACK := -2.25
const FRONT := 2.15
const ALCOVE_LAYER := 32


func _ready() -> void:
	var walls := $Walls
	# Cut the tall window and door out of the back wall, retaining their deep reveals.
	_wall(walls, -HALF_WIDTH, -1.86)
	_wall(walls, -1.86, -0.62, 0.0, 1.03)
	_wall(walls, -1.86, -0.62, 2.57)
	_wall(walls, -0.62, 0.45)
	_wall(walls, 0.45, 1.47, 2.18)
	_wall(walls, 1.47, HALF_WIDTH)
	for side in [-1, 1]:
		var return_wall := Node3D.new()
		walls.add_child(return_wall)
		return_wall.position = Vector3((HALF_WIDTH + BACK) * side, 0, (BACK + FRONT) * 0.5)
		return_wall.rotation.y = -side * PI / 2.0
		_wall(return_wall, (BACK - FRONT) * 0.5, (FRONT - BACK) * 0.5)
	var front_wall := Node3D.new()
	walls.add_child(front_wall)
	front_wall.position.z = FRONT + BACK
	front_wall.rotation.y = PI
	_wall(front_wall, -HALF_WIDTH, HALF_WIDTH)
	for plank in range(27):
		var width := HALF_WIDTH * 2.0 / 27.0
		_box($Floor, Vector3(-HALF_WIDTH + width * (plank + 0.5), -0.038, -0.05),
			Vector3(width - 0.002, 0.072, FRONT - BACK), timber)
	_box($Ceiling, Vector3(0, HEIGHT, -0.05),
		Vector3(HALF_WIDTH * 2.0, 0.11, FRONT - BACK), timber)
	for x in [-1.54, -0.77, 0.0, 0.77, 1.54]:
		_box($Ceiling, Vector3(x, HEIGHT - 0.07, -0.05),
			Vector3(0.10, 0.14, FRONT - BACK), timber)

	_window($Window)
	_developing_room($DevelopingRoom)
	_shelves($Shelves)
	for x in [-0.64, 0.64]:
		for z in [-0.18, 0.15]:
			_box($BenchFrame, Vector3(x, 0.355, z), Vector3(0.085, 0.71, 0.078), timber)
	for z in [-0.18, 0.15]:
		_box($BenchFrame, Vector3(0, 0.671, z), Vector3(1.34, 0.084, 0.046), timber)


func _wall(parent: Node3D, left: float, right: float, bottom := 0.0, top := HEIGHT) -> void:
	var width := right - left
	var center := (left + right) * 0.5
	_box(parent, Vector3(center, (bottom + top) * 0.5, BACK),
		Vector3(width, top - bottom, 0.16), plaster)
	if bottom == 0.0:
		var count := ceili(width / 0.15)
		var board := width / count
		for i in range(count):
			_box(parent, Vector3(left + board * (i + 0.5), DADO * 0.5, BACK + 0.091),
				Vector3(board - 0.002, DADO, 0.022), timber)
		for y in [0.042, DADO]:
			_box(parent, Vector3(center, y, BACK + 0.108), Vector3(width, 0.066, 0.046), timber)


func _window(window: Node3D) -> void:
	for x in [-0.6, 0.6]:
		_box(window, Vector3(x, 0, 0), Vector3(0.093, 1.62, 0.22), timber)
	for y in [-0.77, 0.77]:
		_box(window, Vector3(0, y, 0), Vector3(1.34, 0.092, 0.24), timber)
	_box(window, Vector3(0, -0.827, 0.07), Vector3(1.42, 0.052, 0.27), timber)
	_box(window, Vector3(0, 0, 0), Vector3(0.039, 1.53, 0.11), timber)
	for y in [-0.27, 0.26]:
		_box(window, Vector3(0, y, 0), Vector3(1.18, 0.028, 0.09), timber)
	for side in [-1, 1]:
		var leaf := Node3D.new()
		window.add_child(leaf)
		leaf.position = Vector3(side * 0.61, 0, 0.086)
		leaf.rotation.y = side * -0.99
		for x in [0.0, side * 0.38]:
			_box(leaf, Vector3(x, 0, 0), Vector3(0.046, 1.48, 0.042), timber)
		for y in [-0.72, 0.0, 0.72]:
			_box(leaf, Vector3(side * 0.19, y, 0), Vector3(0.40, 0.056, 0.05), timber)
		for i in range(24):
			var slat := _box(leaf, Vector3(side * 0.19, -0.66 + i * 0.057, 0),
				Vector3(0.35, 0.044, 0.022), timber)
			slat.rotation.x = 0.54


func _developing_room(alcove: Node3D) -> void:
	for x in [-0.51, 0.51]:
		_box(alcove, Vector3(x, 1.08, 0), Vector3(0.079, 2.16, 0.26), timber)
		_box(alcove, Vector3(x * 1.18, 1.08, -0.60), Vector3(0.12, 2.16, 1.24), plaster,
			ALCOVE_LAYER)
	_box(alcove, Vector3(0, 2.15, 0), Vector3(1.1, 0.082, 0.25), timber)
	_box(alcove, Vector3(0, 1.08, -1.16), Vector3(1.28, 2.16, 0.14), plaster,
		ALCOVE_LAYER)
	_box(alcove, Vector3(0, -0.04, -0.6), Vector3(1.28, 0.08, 1.16), timber,
		ALCOVE_LAYER)
	_box(alcove, Vector3(0, 0.81, -0.85), Vector3(1.14, 0.066, 0.48), timber,
		ALCOVE_LAYER)
	_box(alcove, Vector3(0.14, 0.86, -0.79), Vector3(0.31, 0.052, 0.28), enamel,
		ALCOVE_LAYER)
	var door := $DevelopingRoom/Door
	for i in range(7):
		_box(door, Vector3((i + 0.5) * 0.132, 1.07, 0), Vector3(0.131, 2.10, 0.051), timber)
	for y in [0.42, 1.75]:
		_box(door, Vector3(0.46, y, 0.032), Vector3(0.92, 0.079, 0.032), timber)
	_cylinder(door, Vector3(0.85, 1.0, 0.048), 0.024, 0.019, 0.024, enamel).rotation.x = PI / 2.0


func _shelves(shelves: Node3D) -> void:
	for x in [-0.32, 0.32]:
		_box(shelves, Vector3(x, 0.72, 0), Vector3(0.034, 1.44, 0.26), timber)
	for row in range(3):
		var y := row * 0.38
		_box(shelves, Vector3(0, y, 0), Vector3(0.68, 0.033, 0.28), timber)
		for i in range(4):
			var radius := 0.031 + ((i + row) % 3) * 0.008
			var height := 0.093 + ((2 * i + row) % 3) * 0.031
			var x := -0.24 + i * 0.153
			var z := (float((i + row) % 3) - 1.0) * 0.035
			var glass := amber_glass if (i + row) % 3 else green_glass
			_cylinder(shelves, Vector3(x, y + 0.017 + height * 0.5, z), radius, radius, height, glass)
			_cylinder(shelves, Vector3(x, y + height + 0.029, z), radius * 0.46, radius,
				0.024, glass)
			_cylinder(shelves, Vector3(x, y + height + 0.05, z), radius * 0.46, radius * 0.46,
				0.023, glass)
			_cylinder(shelves, Vector3(x, y + height + 0.067, z), radius * 0.44, radius * 0.40,
				0.014, cork)


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material,
		render_layer := 1) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _place(parent, at, box, material, render_layer)


func _cylinder(parent: Node3D, at: Vector3, top: float, bottom: float, height: float,
		material: Material) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 24
	cylinder.rings = 0
	return _place(parent, at, cylinder, material, 1)


func _place(parent: Node3D, at: Vector3, mesh: Mesh, material: Material,
		render_layer: int) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	part.layers = render_layer
	parent.add_child(part)
	return part
