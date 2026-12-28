extends RefCounted
## Point the imported Northumberland in radians, with positive hour angle west.


static func apply(instrument: Node3D, declination: float, hour_angle: float) -> void:
	var polar := instrument.find_child("polar_axis", true, false) as Node3D
	var dec := instrument.find_child("dec_axis", true, false) as Node3D
	var scale := instrument.find_child("Declination scale", true, false) as Node3D
	polar.rotation = Vector3(deg_to_rad(-37.8), 0, 0)
	polar.rotate_object_local(Vector3.UP, -hour_angle)
	dec.rotation.x = -declination
	scale.rotation.y = -declination
