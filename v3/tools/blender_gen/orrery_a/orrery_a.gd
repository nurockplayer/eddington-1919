extends Node3D

const DIAL_SHADER := preload("res://v3/tools/blender_gen/orrery_a/dial.gdshader")


func _ready() -> void:
	var dial := get_node("Silvered degree dial") as MeshInstance3D
	# The second surface is the engraved face. The rim keeps its imported silver.
	var face := dial.mesh.surface_get_material(1) as StandardMaterial3D
	var engraved := ShaderMaterial.new()
	engraved.shader = DIAL_SHADER
	engraved.set_shader_parameter("engraving", face.albedo_texture)
	engraved.set_shader_parameter("cut_roughness", face.roughness_texture)
	engraved.set_shader_parameter("cut_normal", face.normal_texture)
	dial.set_surface_override_material(1, engraved)
