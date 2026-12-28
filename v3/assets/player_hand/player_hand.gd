extends Node3D

var contact := Vector3.ZERO


func set_pose(pose: StringName) -> void:
	var skin := $Model/Skin as MeshInstance3D
	for index in skin.get_blend_shape_count():
		skin.set_blend_shape_value(index, 0.0)
	skin.set_blend_shape_value(skin.find_blend_shape_by_name(pose), 1.0)
	contact = ($Model.get_node(String(pose) + "Contact") as Node3D).position
