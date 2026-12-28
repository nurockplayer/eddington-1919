@tool
extends Node3D

@export var iron: Material
@export var brass: Material
@export var enamel: Material
@export var opal: Material
@export var flex: Material


func _ready() -> void:
	_turn(self, "Foot", iron, [
		Vector2(0.084, 0), Vector2(0.093, 0.004), Vector2(0.094, 0.011),
		Vector2(0.090, 0.017), Vector2(0.082, 0.019), Vector2(0.078, 0.027),
		Vector2(0.064, 0.033), Vector2(0.028, 0.039), Vector2(0.023, 0.045),
	])
	var satin := brass.duplicate() as ShaderMaterial
	satin.set_shader_parameter("finish", Color(0.58, 0.47, 0.28))
	satin.set_shader_parameter("roughness_range", Vector2(0.61, 0.73))
	var socket := satin.duplicate() as ShaderMaterial
	socket.set_shader_parameter("finish", Color(0.49, 0.40, 0.24))
	$Shade/BulbHolder.material_override = socket
	_turn(self, "TurnedStem", satin, [
		Vector2(0.022, 0.036), Vector2(0.024, 0.042), Vector2(0.024, 0.047),
		Vector2(0.018, 0.054), Vector2(0.016, 0.064), Vector2(0.014, 0.215),
		Vector2(0.018, 0.221), Vector2(0.018, 0.230), Vector2(0.012, 0.235),
	])
	_turn($Shade, "Socket", brass, [
		Vector2(0.024, 0.009), Vector2(0.024, 0.016), Vector2(0.018, 0.020),
		Vector2(0.018, 0.032), Vector2(0.015, 0.036), Vector2(0.008, 0.037),
	])
	var bell := _turn($Shade, "EnamelBell", enamel, [
		Vector2(0.112, -0.097), Vector2(0.109, -0.086), Vector2(0.103, -0.062),
		Vector2(0.091, -0.038), Vector2(0.074, -0.016), Vector2(0.052, 0.000),
		Vector2(0.029, 0.009), Vector2(0.021, 0.010),
	])
	var liner := _turn($Shade, "OpalLiner", opal, [
		Vector2(0.010, -0.010), Vector2(0.037, -0.012), Vector2(0.062, -0.022),
		Vector2(0.083, -0.043), Vector2(0.098, -0.066), Vector2(0.106, -0.097),
	])
	opal.set_shader_parameter("bulb_position", $Shade/Bulb.position)
	var rim_finish := enamel.duplicate() as ShaderMaterial
	rim_finish.set_shader_parameter("chipped_rim", true)
	var rim := _turn($Shade, "RolledRim", rim_finish, [
		Vector2(0.106, -0.097), Vector2(0.106, -0.102), Vector2(0.110, -0.105),
		Vector2(0.114, -0.103), Vector2(0.115, -0.099), Vector2(0.112, -0.095),
	])
	# The cone bounds the practical. Its own reflector must not block the key.
	bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	liner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_curved_tube("Gooseneck", brass, [
		Vector3(0, 0.231, 0), Vector3(-0.024, 0.36, -0.01),
		Vector3(0.01, 0.447, 0.04), $Shade.transform * Vector3(0, 0.035, 0),
	])
	_curved_tube("Lead", flex, [
		Vector3(-0.077, 0.014, -0.025), Vector3(-0.133, 0.005, -0.08),
		Vector3(-0.108, 0.004, -0.187), Vector3(-0.259, 0.004, -0.25),
	])


func _turn(parent: Node3D, part: String, finish: Material, profile: Array[Vector2]) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(profile.size() - 1):
		for side in range(48):
			var a := Vector2.from_angle(TAU * side / 48.0)
			var b := Vector2.from_angle(TAU * ((side + 1) % 48) / 48.0)
			var low := profile[row]
			var high := profile[row + 1]
			surface.add_triangle_fan(PackedVector3Array([
				Vector3(a.x * low.x, low.y, a.y * low.x),
				Vector3(b.x * low.x, low.y, b.y * low.x),
				Vector3(b.x * high.x, high.y, b.y * high.x),
				Vector3(a.x * high.x, high.y, a.y * high.x),
			]))
	return _mesh(parent, part, finish, surface)


func _curved_tube(part: String, finish: Material, control: Array[Vector3]) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for row in range(25):
		var t := row / 24.0
		var center := control[0].bezier_interpolate(control[1], control[2], control[3], t)
		var axis := control[0].bezier_derivative(control[1], control[2], control[3], t).normalized()
		var x := axis.cross(Vector3.FORWARD).normalized()
		var y := x.cross(axis)
		var ring := PackedVector3Array()
		for side in range(12):
			var angle := TAU * side / 12.0
			ring.append(center + 0.004 * (cos(angle) * x + sin(angle) * y))
		rings.append(ring)
	for row in range(24):
		for side in range(12):
			var next := (side + 1) % 12
			surface.add_triangle_fan(PackedVector3Array([
				rings[row][side], rings[row][next], rings[row + 1][next], rings[row + 1][side],
			]), PackedVector2Array([
				Vector2(side / 12.0, row / 24.0), Vector2((side + 1) / 12.0, row / 24.0),
				Vector2((side + 1) / 12.0, (row + 1) / 24.0), Vector2(side / 12.0, (row + 1) / 24.0),
			]))
	_mesh(self, part, finish, surface).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _mesh(parent: Node3D, part: String, finish: Material, surface: SurfaceTool) -> MeshInstance3D:
	surface.generate_normals()
	surface.index()
	var instance := MeshInstance3D.new()
	instance.name = part
	instance.mesh = surface.commit()
	instance.material_override = finish
	instance.set_layer_mask_value(2, true)
	parent.add_child(instance)
	return instance
