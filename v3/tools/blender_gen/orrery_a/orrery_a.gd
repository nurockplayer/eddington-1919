extends Node3D

const DIAL_SHADER := preload("res://v3/tools/blender_gen/orrery_a/dial.gdshader")


func _ready() -> void:
	var sun := _surface_finish("Plain gilt Sun", 0)
	# Diffuse the key's reflection on the gilt Sun without flattening its warm body.
	sun.albedo_color = Color(0.64, 0.55, 0.34)
	sun.roughness = 0.92

	var plate_edge := _surface_finish("Mercury identification plate", 0)
	plate_edge.roughness_texture = null
	plate_edge.roughness = 0.72
	var plate_face := _surface_finish("Mercury identification plate", 1)
	plate_face.metallic = plate_edge.metallic
	# Match the bead's brass colour while preserving the dark burin cuts.
	plate_face.albedo_color = Color(0.985, 1.04, 1.04)
	plate_face.roughness_texture = null
	plate_face.roughness = 0.30
	# The direction of the satin finish rolls the reflection across the face.
	plate_face.anisotropy_enabled = true
	plate_face.anisotropy = 0.85

	# Keep the walnut's value under the full-size stage lamp.
	var walnut := _surface_finish("Walnut plinth", 0)
	walnut.albedo_color = Color(0.85, 0.85, 0.85)

	var rim := _surface_finish("Silvered degree dial", 0)
	rim.albedo_color *= Color(0.69, 0.80, 1.04, 1.0)
	var dial := get_node("Silvered degree dial") as MeshInstance3D
	# The second surface is the engraved face.
	var face := dial.mesh.surface_get_material(1) as StandardMaterial3D
	var engraved := ShaderMaterial.new()
	engraved.shader = DIAL_SHADER
	engraved.set_shader_parameter("engraving", face.albedo_texture)
	engraved.set_shader_parameter("cut_roughness", face.roughness_texture)
	engraved.set_shader_parameter("cut_normal", face.normal_texture)
	dial.set_surface_override_material(1, engraved)


func _surface_finish(part: String, surface: int) -> StandardMaterial3D:
	var instance := get_node(part) as MeshInstance3D
	var finish := instance.mesh.surface_get_material(surface).duplicate() as StandardMaterial3D
	instance.set_surface_override_material(surface, finish)
	return finish
