@tool
extends MeshInstance3D
## A slab centred on X/Z with its underside at Y = 0.

@export var size := Vector3(0.160, 0.002, 0.160)
@export var bevel := 0.00022
@export var corner_cut := 0.0
@export var top_material: Material
@export var bottom_material: Material
@export var edge_material: Material


func _ready() -> void:
	var rings := [
		_ring(0.0, bevel), _ring(bevel, 0.0),
		_ring(size.y - bevel, 0.0), _ring(size.y, bevel),
	]
	var slab := ArrayMesh.new()
	for face in [0, 3]:
		var cap := SurfaceTool.new()
		cap.begin(Mesh.PRIMITIVE_TRIANGLES)
		cap.set_material(bottom_material if face == 0 else top_material)
		var ring: PackedVector3Array = rings[face]
		for i in range(1, ring.size() - 1):
			if face == 0:
				_triangle(cap, ring[0], ring[i + 1], ring[i])
			else:
				_triangle(cap, ring[0], ring[i], ring[i + 1])
		cap.commit(slab)

	var edges := SurfaceTool.new()
	edges.begin(Mesh.PRIMITIVE_TRIANGLES)
	edges.set_material(edge_material)
	for row in range(rings.size() - 1):
		var lower: PackedVector3Array = rings[row]
		var upper: PackedVector3Array = rings[row + 1]
		for i in lower.size():
			var next := (i + 1) % lower.size()
			_triangle(edges, lower[i], lower[next], upper[next])
			_triangle(edges, lower[i], upper[next], upper[i])
	edges.commit(slab)
	mesh = slab


func _ring(height: float, inset: float) -> PackedVector3Array:
	var x := size.x * 0.5 - inset
	var z := size.z * 0.5 - inset
	var cut := maxf(bevel, corner_cut) - inset * 0.5
	return PackedVector3Array([
		Vector3(-x + cut, height, -z), Vector3(x - cut, height, -z),
		Vector3(x, height, -z + cut), Vector3(x, height, z - cut),
		Vector3(x - cut, height, z), Vector3(-x + cut, height, z),
		Vector3(-x, height, z - cut), Vector3(-x, height, -z + cut),
	])


func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for vertex: Vector3 in [a, b, c]:
		surface.set_normal(normal)
		surface.set_uv(Vector2(vertex.x / size.x, vertex.z / size.z) + Vector2(0.5, 0.5))
		surface.add_vertex(vertex)
