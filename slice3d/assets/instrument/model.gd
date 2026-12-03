@tool
extends RefCounted

const Part := preload("res://slice3d/assets/instrument/mesh.gd")
const Metal := preload("res://slice3d/assets/instrument/metal.gdshader")
const Engraving := preload("res://slice3d/assets/instrument/engraving.gd")


static func build(instrument: Node3D, divisions: int, max_turns: int) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = 1919
	noise.frequency = 0.032
	var wear := NoiseTexture2D.new()
	wear.width = 192
	wear.height = 192
	wear.seamless = true
	wear.noise = noise
	var peel := wear.duplicate() as NoiseTexture2D
	peel.as_normal_map = true
	peel.bump_strength = 3.0

	var iron := _finish(wear, peel, Color8(34, 35, 33), Color8(16, 17, 18),
			Color8(116, 115, 108), 0.18, Vector2(0.30, 0.45), 1.0, 0.31)
	var brass := _finish(wear, peel, Color8(190, 150, 85), Color8(119, 89, 47),
			Color8(224, 186, 115), 1.0, Vector2(0.30, 0.55), 0.0, 0.13)
	var silver := _finish(wear, peel, Color8(209, 207, 195), Color8(178, 170, 156),
			Color8(228, 226, 216), 0.48, Vector2(0.46, 0.61), 0.0, 0.07)
	var vernier_finish := silver.duplicate() as ShaderMaterial
	var counter_finish := silver.duplicate() as ShaderMaterial
	silver.set_shader_parameter("engraving", Engraving.make(false, divisions))
	vernier_finish.set_shader_parameter("engraving", Engraving.make(true, divisions))
	counter_finish.set_shader_parameter("engraving", Engraving.make_turns(max_turns))
	var glass := _finish(wear, peel, Color8(25, 38, 40), Color8(12, 18, 19),
			Color8(42, 56, 52), 0.22, Vector2(0.12, 0.16), 0.0, 0.0)

	var bed := instrument.get_node("Bed") as Node3D
	_bed(bed, iron, brass)
	_slide(instrument.get_node("Carriage"), iron, brass)
	var drum := instrument.get_node("Drum") as Node3D
	_drum(drum, brass, silver)
	Part.turned(instrument, "Vernier", drum.position,
			[Vector2(0, 0), Vector2(0, 0.0332), Vector2(0.0008, 0.034),
			Vector2(0.0112, 0.034), Vector2(0.012, 0.0332), Vector2(0.012, 0)], vernier_finish, 120)
	_lever(instrument.get_node("BlinkLever"), brass, iron)
	_optics(instrument.get_node("Eyepiece"), iron, brass, glass)
	return Part.turned(instrument, "TurnCounter", drum.position - Vector3(0.018, 0, 0),
			[Vector2(0, 0), Vector2(0, 0.030), Vector2(0.001, 0.032),
			Vector2(0.016, 0.032), Vector2(0.017, 0.030), Vector2(0.017, 0)], counter_finish, 120)


static func _bed(bed: Node3D, iron: Material, brass: Material) -> void:
	Part.cast(bed, "Plinth", Vector3(0, 0.018, 0), Vector3(0.322, 0.025, 0.242), 0.004, iron, 0.005)
	Part.cast(bed, "Web", Vector3(0, 0.034, -0.008), Vector3(0.282, 0.020, 0.210), 0.003, iron)
	Part.cast(bed, "Deck", Vector3(0, 0.043, -0.002), Vector3(0.317, 0.018, 0.235), 0.003, iron)
	for x in [-0.147, 0.147]:
		for z in [-0.103, 0.103]:
			var foot := Part.turned(bed, "Foot", Vector3(x, 0, z),
					[Vector2(0, 0), Vector2(0, 0.0125), Vector2(0.002, 0.0145),
					Vector2(0.011, 0.0145), Vector2(0.017, 0.011), Vector2(0.017, 0)], iron)
			foot.rotation.z = PI / 2.0
	Part.cast(bed, "Way", Vector3(-0.027, 0.0555, 0.069), Vector3(0.226, 0.009, 0.071), 0.0015, brass)
	Part.cast(bed, "Pedestal", Vector3(0.093, 0.071, -0.078), Vector3(0.081, 0.051, 0.063), 0.004, iron, 0.004)
	Part.cast(bed, "Column", Vector3(0.101, 0.115, -0.084), Vector3(0.040, 0.085, 0.040), 0.003, iron, 0.003)
	Part.cast(bed, "Head", Vector3(0.073, 0.159, -0.087), Vector3(0.095, 0.031, 0.038), 0.004, iron)
	Part.cast(bed, "BearingFoot", Vector3(0.061, 0.055, 0.116), Vector3(0.037, 0.041, 0.036), 0.002, iron)
	Part.turned(bed, "Bearing", Vector3(0.039, 0.070, 0.125),
			[Vector2(0, 0), Vector2(0, 0.019), Vector2(0.006, 0.024), Vector2(0.021, 0.024),
			Vector2(0.023, 0.029), Vector2(0.023, 0)], iron, 96)


static func _slide(carriage: Node3D, iron: Material, brass: Material) -> void:
	var slide := Part.cast(carriage, "Slide", Vector3(-0.035, 0.072, 0.069),
			Vector3(0.056, 0.024, 0.117), 0.0015, brass, 0.005, 0.58)
	slide.rotation.y = PI / 2.0
	Part.cast(carriage, "ScrewNut", Vector3(-0.035, 0.070, 0.109), Vector3(0.043, 0.027, 0.040), 0.002, brass)
	Part.cast(carriage, "CrossSlide", Vector3(-0.038, 0.081, -0.004), Vector3(0.117, 0.011, 0.115), 0.002, brass, 0.0, 0.60)
	for x in [-0.121, 0.045]:
		Part.cast(carriage, "PlateWay", Vector3(x, 0.089, -0.007), Vector3(0.013, 0.014, 0.177), 0.002, iron)
		Part.cast(carriage, "CatchingEdge", Vector3(x, 0.098, -0.007), Vector3(0.008, 0.004, 0.165), 0.001, brass)


static func _drum(drum: Node3D, brass: Material, silver: Material) -> void:
	Part.turned(drum, "Screw", Vector3(-0.119, 0, 0),
			[Vector2(0, 0), Vector2(0, 0.007), Vector2(0.002, 0.008), Vector2(0.024, 0.008),
			Vector2(0.027, 0.0095), Vector2(0.068, 0.0095), Vector2(0.073, 0.012),
			Vector2(0.133, 0.012), Vector2(0.133, 0)], brass)
	var thread: Array[Vector2] = []
	for i in range(193):
		thread.append(Vector2(i * 0.000125, 0.0094))
	var screw_thread := Part.turned(drum, "ScrewThread", Vector3(-0.084, 0, 0),
			thread, brass, 28, 0.00022, 0.20, 0.0005)
	screw_thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Part.turned(drum, "ScaleBand", Vector3(0.0125, 0, 0),
			[Vector2(0, 0), Vector2(0, 0.0302), Vector2(0.001, 0.032),
			Vector2(0.025, 0.032), Vector2(0.026, 0.0302), Vector2(0.026, 0)], silver, 120, 0.0, 0.56)
	var profile: Array[Vector2] = [Vector2(0, 0), Vector2(0, 0.032), Vector2(0.0015, 0.034)]
	for i in range(1, 32):
		profile.append(Vector2(0.0015 + i * 0.00075, 0.034))
	profile.append_array([Vector2(0.0255, 0.034), Vector2(0.027, 0.032), Vector2(0.027, 0)])
	var grip := Part.turned(drum, "DiamondGrip", Vector3(0.038, 0, 0), profile, brass.duplicate(), 240, 0.00062, 0.73)
	grip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Part.turned(drum, "EndCap", Vector3(0.0645, 0, 0),
			[Vector2(0, 0), Vector2(0, 0.032), Vector2(0.002, 0.0325), Vector2(0.009, 0.0325),
			Vector2(0.013, 0.027), Vector2(0.015, 0.019), Vector2(0.015, 0)], brass, 120, 0.0, 0.7)


static func _lever(lever: Node3D, brass: Material, iron: Material) -> void:
	Part.cast(lever.get_parent(), "DetentBlock", lever.position + Vector3(0, -0.009, -0.007),
			Vector3(0.042, 0.029, 0.031), 0.002, iron)
	var pivot := Part.turned(lever, "Pivot", Vector3(0, 0, -0.016),
			[Vector2(0, 0), Vector2(0, 0.011), Vector2(0.002, 0.013), Vector2(0.035, 0.013),
			Vector2(0.039, 0.010), Vector2(0.039, 0)], brass)
	pivot.rotation.y = -PI / 2.0
	Part.cast(lever, "Arm", Vector3(0, 0.037, 0.014), Vector3(0.013, 0.077, 0.009), 0.0018, brass, 0.002)
	var tip := Part.turned(lever, "ThumbRest", Vector3(0, 0.068, 0.014),
			[Vector2(0, 0), Vector2(0, 0.006), Vector2(0.008, 0.011), Vector2(0.017, 0.012),
			Vector2(0.023, 0.008), Vector2(0.026, 0),], brass.duplicate() as ShaderMaterial, 80, 0.0, 0.98)
	tip.rotation.z = PI / 2.0


static func _optics(eye: Node3D, iron: Material, brass: Material, glass: Material) -> void:
	var objective := Part.turned(eye.get_parent(), "Objective", Vector3(0.050, 0.108, -0.063),
			[Vector2(0, 0), Vector2(0, 0.010), Vector2(0.004, 0.013), Vector2(0.020, 0.013),
			Vector2(0.024, 0.016), Vector2(0.065, 0.016), Vector2(0.070, 0.020),
			Vector2(0.084, 0.020), Vector2(0.088, 0)], brass, 80)
	objective.rotation.z = PI / 2.0
	Part.turned(eye, "Tube", Vector3.ZERO,
			[Vector2(-0.014, 0), Vector2(-0.014, 0.014), Vector2(-0.010, 0.019),
			Vector2(0.002, 0.020), Vector2(0.005, 0.016), Vector2(0.037, 0.016),
			Vector2(0.039, 0.019), Vector2(0.051, 0.019), Vector2(0.053, 0.021),
			Vector2(0.069, 0.021), Vector2(0.071, 0.018), Vector2(0.071, 0.014),
			Vector2(0.069, 0.012), Vector2(0.064, 0.012), Vector2(0.064, 0)], brass.duplicate(), 96, 0.0, 0.65)
	Part.turned(eye, "FieldStop", Vector3(0.063, 0, 0),
			[Vector2(0, 0), Vector2(0, 0.015), Vector2(0.003, 0.015),
			Vector2(0.005, 0.012), Vector2(0.004, 0.009), Vector2(0.004, 0)], iron, 96)
	Part.turned(eye, "Lens", Vector3(0.0672, 0, 0),
			[Vector2(0, 0), Vector2(0, 0.009), Vector2(0.0003, 0.009),
			Vector2(0.0009, 0.005), Vector2(0.0011, 0)], glass, 80)


static func _finish(wear: Texture2D, peel: Texture2D, base: Color, recess: Color, worn: Color,
		metallic: float, roughness: Vector2, chips: float, bump: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Metal
	material.set_shader_parameter("base_tint", base)
	material.set_shader_parameter("recess_tint", recess)
	material.set_shader_parameter("worn_tint", worn)
	material.set_shader_parameter("metallic_level", metallic)
	material.set_shader_parameter("roughness_range", roughness)
	material.set_shader_parameter("wear_map", wear)
	material.set_shader_parameter("peel_normal", peel)
	material.set_shader_parameter("chipped_edges", chips)
	material.set_shader_parameter("bump_strength", bump)
	return material
