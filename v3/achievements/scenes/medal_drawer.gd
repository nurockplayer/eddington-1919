extends Node3D

const Tracker := preload("res://v3/achievements/milestone_tracker.gd")
const SHOWCASE := [0, 2, 3, 5, 8, 10]
const CELL := Vector2(0.205, 0.195)
const FACE_Y := 0.082
const SEAT_Y := 0.059
const RADIUS := 0.069
const SIDES := 64

@export var mahogany: Material

var _tracker: Tracker
var _catalog: Dictionary
var _ids: Array
var _brass := _surface(Color("#c1a06a"), 0.77, 0.32)
var _silver := _surface(Color("#b7bec6"), 0.82, 0.29)
var _ink := Color("#443528")
var _engraving_font := SystemFont.new()

@onready var _seats: Node3D = $Seats
@onready var _medals: Node3D = $Medals


## Supply the journey tracker before entering the tree.
func bind(tracker: Tracker) -> void:
	_tracker = tracker


func _ready() -> void:
	var preview := OS.get_cmdline_user_args().has("--medal-preview")
	if not preview and _tracker == null:
		_tracker = Tracker.new()
	_catalog = _tracker.milestones if _tracker != null else Tracker.read_catalog()
	_ids = _catalog.keys()
	if _tracker != null:
		_tracker.unlocked.connect(_place_medal)
	$Camera3D.look_at(Vector3(0, 0.044, 0))
	_engraving_font.font_names = PackedStringArray(["Baskerville", "Georgia", "Liberation Serif"])
	_build_case()
	var recess := _velvet_recess()
	var tarnish := _surface(Color("#34312a"), 0.24, 0.86)
	for i in _ids.size():
		var at := _slot(i)
		_mesh(_seats, recess, at)
		_disc(_seats.get_child(i), Vector3(0, SEAT_Y - 0.001, 0), RADIUS, 0.002, tarnish)
		if (preview and i in SHOWCASE) or (_tracker != null and _tracker.is_unlocked(_ids[i])):
			_place_medal(_ids[i])


func _slot(index: int) -> Vector3:
	return Vector3((index % 4 - 1.5) * CELL.x, 0, (floori(index / 4.0) - 1) * CELL.y)


func _build_case() -> void:
	var dark_wood := _surface(Color("#2e1e1a"), 0.0, 0.58)
	_box(self, Vector3(0.96, 0.031, 0.717), Vector3(0, 0.018, 0), dark_wood)
	_box(self, Vector3(0.93, 0.037, 0.675), Vector3(0, 0.0365, 0), mahogany)
	for side in [-1.0, 1.0]:
		_box(self, Vector3(0.93, 0.083, 0.048), Vector3(0, 0.058, side * 0.3165), mahogany)
		_box(self, Vector3(0.055, 0.083, 0.585), Vector3(side * 0.4375, 0.058, 0), mahogany)
		_box(self, Vector3(0.926, 0.006, 0.028), Vector3(0, 0.102, side * 0.318), mahogany)
		_box(self, Vector3(0.028, 0.006, 0.614), Vector3(side * 0.441, 0.102, 0), mahogany)
		_box(self, Vector3(0.019, 0.019, 0.018), Vector3(side * 0.053, 0.054, 0.348), _brass)
	_box(self, Vector3(0.126, 0.012, 0.012), Vector3(0, 0.054, 0.36), _brass)


## A square of velvet turns down into a circular well with a separate seat.
func _velvet_recess() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_surface(Color("#4f222a"), 0.0, 0.97))
	for i in SIDES:
		var a := Vector2.from_angle(TAU * i / SIDES)
		var b := Vector2.from_angle(TAU * (i + 1) / SIDES)
		var rows := [
			[Vector3(a.x * RADIUS, SEAT_Y, a.y * RADIUS),
				Vector3(b.x * RADIUS, SEAT_Y, b.y * RADIUS)],
			[Vector3(a.x * 0.077, FACE_Y, a.y * 0.077),
				Vector3(b.x * 0.077, FACE_Y, b.y * 0.077)],
			[_cell_edge(a), _cell_edge(b)],
		]
		for ring in 2:
			var inner: Array = rows[ring]
			var outer: Array = rows[ring + 1]
			for point: Vector3 in [inner[0], outer[0], outer[1], inner[0], outer[1], inner[1]]:
				surface.add_vertex(point)
	surface.generate_normals()
	return surface.commit()


func _cell_edge(direction: Vector2) -> Vector3:
	var edge := direction / maxf(absf(direction.x), absf(direction.y)) * CELL * 0.5
	return Vector3(edge.x, FACE_Y, edge.y)


func _place_medal(id: String) -> void:
	var index := _ids.find(id)
	var at := _slot(index) + Vector3.UP * 0.071
	var medal := Node3D.new()
	medal.name = id
	_medals.add_child(medal)
	medal.position = at
	var metal := _silver if index in [1, 5, 7, 10, 11] else _brass
	_disc(medal, Vector3.ZERO, 0.066, 0.010, metal)
	_disc(medal, Vector3.UP * 0.003, 0.064, 0.008, metal)
	_ring(medal, 0.059, 0.0007, metal)
	_ring(medal, 0.056, 0.00035, metal)
	_stamp(medal, "ROYAL ASTRONOMICAL", -0.028, 0.00017)
	_stamp(medal, "SOCIETY", -0.019, 0.00017)
	_stamp(medal, _catalog[id]["legend"], 0.004, 0.00024)
	_stamp(medal, "· 1919 ·", 0.030, 0.00021)


func _stamp(parent: Node3D, lettering: String, z: float, pixel: float) -> void:
	var mark := Label3D.new()
	mark.text = lettering
	mark.font = _engraving_font
	mark.font_size = 48
	mark.pixel_size = pixel
	mark.modulate = _ink
	mark.outline_size = 0
	mark.shaded = true
	mark.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	parent.add_child(mark)
	mark.position = Vector3(0, 0.0072, z)
	mark.rotation.x = -PI / 2.0


func _ring(parent: Node3D, radius: float, width: float, material: Material) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - width
	ring.outer_radius = radius + width
	ring.rings = SIDES
	ring.ring_segments = 8
	ring.material = material
	_mesh(parent, ring, Vector3.UP * 0.007)


func _disc(parent: Node3D, at: Vector3, radius: float, height: float, material: Material) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = height
	disc.radial_segments = SIDES
	disc.rings = 0
	disc.material = material
	_mesh(parent, disc, at)


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	_mesh(parent, box, at)


func _mesh(parent: Node3D, shape: Mesh, at: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	parent.add_child(instance)
	instance.position = at


func _surface(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
