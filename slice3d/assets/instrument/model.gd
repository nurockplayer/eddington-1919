@tool
extends RefCounted

const Part := preload("res://slice3d/assets/instrument/mesh.gd")
const Metal := preload("res://slice3d/assets/instrument/metal.gdshader")
const RoughnessScan := preload("res://slice3d/assets/instrument/Smear004_Roughness.jpg")
const ROUGHNESS_STRENGTHS := {"low": 0.20, "mid": 0.75, "high": 1.40}
const Engraving := preload("res://slice3d/assets/instrument/engraving.gd")
const Hand := preload("res://slice3d/assets/ledger/PinyonScript-Regular.ttf")
const Serif := preload("res://slice3d/assets/ledger/IMFeENrm28P.ttf")
const OpalGlass := preload("res://slice3d/assets/plates/opal_glass.gdshader")
const GlassEdge := preload("res://slice3d/assets/plates/tray_finish.gdshader")


static func build(instrument: Node3D, divisions: int, max_turns: int) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = 1919
	noise.frequency = 0.13
	var grain := NoiseTexture2D.new()
	grain.width = 96
	grain.height = 96
	grain.seamless = true
	grain.noise = noise
	var peel := grain.duplicate() as NoiseTexture2D
	peel.as_normal_map = true
	var iron := _finish(&"JapannedIron", grain, peel, Color8(28, 28, 27), 0.12, Vector2(0.30, 0.45))
	var brass := _finish(&"LacqueredBrass", grain, peel, Color8(190, 150, 85), 1.0, Vector2(0.30, 0.55))
	var silver := _finish(&"SilveredScale", grain, peel, Color8(208, 206, 196), 0.92, Vector2(0.50, 0.65))
	var steel := _finish(&"BrightSteel", grain, peel, Color8(150, 152, 155), 1.0, Vector2(0.25, 0.40))
	var preset := OS.get_environment("EDD_INSTRUMENT_ROUGHNESS")
	var strength: float = ROUGHNESS_STRENGTHS["mid" if preset.is_empty() else preset]
	for finish in [iron, brass]:
		finish.set_shader_parameter("roughness_scan", RoughnessScan)
		finish.set_shader_parameter("roughness_strength", strength)
	iron.set_shader_parameter("bench_reflection", 2.15)
	brass.set_shader_parameter("bench_reflection", 0.62)
	brass.set_shader_parameter("brass_highlight", 1.0)
	brass.set_shader_parameter("handled_brass", true)
	silver.set_shader_parameter("silver_reflection", true)
	var scale := silver.duplicate() as ShaderMaterial
	scale.set_shader_parameter("silver_band", true)
	steel.set_shader_parameter("bench_reflection", 0.33)
	steel.set_shader_parameter("turning_marks", true)
	var slots := steel.duplicate() as ShaderMaterial
	slots.set_shader_parameter("slotted", true)
	var knurl := brass.duplicate() as ShaderMaterial
	knurl.set_shader_parameter("knurl_map", _knurl_map())
	knurl.set_shader_parameter("knurled", true)
	knurl.set_shader_parameter("roughness_range", Vector2(0.43, 0.55))

	var bed := instrument.get_node("Bed") as Node3D
	_bed(bed, iron, brass, steel, slots)
	_slide(instrument.get_node("Carriage"), iron, brass, silver, slots)
	var drum := instrument.get_node("Drum") as Node3D
	_drum(drum, brass, knurl, scale, steel, slots, divisions)
	_index_plate(instrument, drum.position, scale, slots, divisions)
	_lever(instrument.get_node("BlinkLever"), brass, iron, slots)
	_optics(instrument.get_node("Eyepiece"), iron, brass, knurl, steel, slots)
	return Part.turned(instrument, "TurnCounter", drum.position - Vector3(0.018, 0, 0),
			_scale_ring(0.0177), _marked(scale, Engraving.make_turns(max_turns)), 96)


static func _bed(bed: Node3D, iron: ShaderMaterial, brass: ShaderMaterial,
		steel: ShaderMaterial, slots: ShaderMaterial) -> void:
	var glazed := iron.duplicate() as ShaderMaterial
	glazed.set_shader_parameter("iron_highlight", 1.0)
	var deck_glaze := glazed.duplicate() as ShaderMaterial
	deck_glaze.set_shader_parameter("rolled_edge", true)
	deck_glaze.set_shader_parameter("iron_chip_height", 0.0493)
	# Local x/z centres and half-length vectors along the rolled edge.
	deck_glaze.set_shader_parameter("iron_chips", PackedVector4Array([
		Vector4(-0.1486, 0.1163, 0.00135, 0.00060),
		Vector4(-0.1421, 0.117, 0.0019, 0),
		Vector4(-0.123, 0.117, 0.0028, 0),
		Vector4(-0.087, 0.117, 0.0014, 0),
		Vector4(0.014, 0.117, 0.0020, 0),
		Vector4(0.1553, 0.1111, -0.0011, 0.0023),
		Vector4(0.157, -0.0978, 0, 0.0042),
	]))
	# All three names share one casting profile. The joints share vertices and normals.
	Part.cast_profile(bed, "Plinth", [
		Vector4(0.009, 0, 0, -90), Vector4(0.009, 0.158, 0.118, -90),
		Vector4(0.010, 0.160, 0.120, -42), Vector4(0.012, 0.161, 0.121, 0),
		Vector4(0.029, 0.160, 0.120, 4)], iron)
	Part.cast_profile(bed, "Web", [
		Vector4(0.029, 0.160, 0.120, 4), Vector4(0.033, 0.1585, 0.1185, 34),
		Vector4(0.036, 0.155, 0.115, 50), Vector4(0.039, 0.153, 0.113, 30),
		Vector4(0.043, 0.153, 0.113, -20)], iron)
	Part.cast_profile(bed, "Deck", [
		Vector4(0.043, 0.153, 0.113, -20), Vector4(0.046, 0.1555, 0.1155, -32),
		Vector4(0.049, 0.157, 0.117, -8), Vector4(0.051, 0.157, 0.117, 25),
		Vector4(0.052, 0.156, 0.116, 90)], deck_glaze)
	Part.cast_profile(bed, "DeckLip", [
		Vector4(0.052, 0.156, 0.116, 90), Vector4(0.052, 0.154, 0.114, 90)], steel)
	var deck_top := iron.duplicate() as ShaderMaterial
	deck_top.set_shader_parameter("smooth_finish", true)
	Part.cast_profile(bed, "DeckTop", [
		Vector4(0.052, 0.154, 0.114, 90), Vector4(0.052, 0, 0, 90)], deck_top)
	for x in [-0.148, 0.148]:
		for z in [-0.108, 0.108]:
			var at := Vector3(x, 0, z)
			var foot := Part.turned(bed, "Foot", at, [
				Vector2(0, 0), Vector2(0, 0.0105), Vector2(0.002, 0.012),
				Vector2(0.009, 0.012), Vector2(0.014, 0.010), Vector2(0.014, 0)], iron)
			foot.rotation.z = PI / 2.0
			_slot(bed, at + Vector3(signf(x) * 0.011, 0.011, signf(z) * 0.004), Vector3.UP, slots, 0.0032)

	var way := Part.cast(bed, "Way", Vector3(-0.027, 0.0555, 0.069),
			Vector3(0.226, 0.009, 0.071), 0.0005, brass)
	way.set_instance_shader_parameter("wear_screw_a", Vector4(-0.101, 0.005, -0.007, 0.0035))
	way.set_instance_shader_parameter("wear_screw_b", Vector4(0.098, 0.005, -0.007, 0.0035))
	Part.cast(bed, "LappedWay", Vector3(-0.027, 0.060, 0.073),
			Vector3(0.220, 0.0008, 0.021), 0.00028, brass, 0.0, 0.85)
	for x in [-0.128, 0.071]:
		_slot(bed, Vector3(x, 0.0605, 0.062), Vector3.UP, slots)

	var pedestal := Part.cast(bed, "Pedestal", Vector3(0.098, 0.059, -0.080),
			Vector3(0.059, 0.015, 0.057), 0.004, iron, 0.001)
	for x in [0.075, 0.120]:
		_slot(pedestal, Vector3(x - 0.098, 0.008, 0.019), Vector3.UP, slots, 0.0036)
	Part.swan(bed, glazed)

	Part.cast(bed, "BearingFoot", Vector3(0.061, 0.058, 0.116),
			Vector3(0.037, 0.024, 0.047), 0.002, iron, 0.001)
	Part.turned(bed, "Bearing", Vector3(0.039, 0.070, 0.125), _ring(0.0228, 0.022), iron)
	Part.turned(bed, "BearingBush", Vector3(0.059, 0.070, 0.125), _ring(0.0029, 0.016), brass)
	for z in [0.109, 0.141]:
		_slot(bed, Vector3(0.050, 0.083, z), Vector3.UP, slots, 0.003)
	_inventory(bed, brass, slots)


static func _slide(carriage: Node3D, iron: ShaderMaterial, brass: ShaderMaterial,
		silver: ShaderMaterial, slots: ShaderMaterial) -> void:
	var lapped := brass.duplicate() as ShaderMaterial
	lapped.set_shader_parameter("machined_brass", true)
	lapped.set_shader_parameter("smooth_finish", true)
	var slide := Part.cast(carriage, "Slide", Vector3(-0.035, 0.072, 0.069),
			Vector3(0.056, 0.024, 0.117), 0.00045, lapped)
	slide.rotation.y = PI / 2.0
	var nut := Part.cast(carriage, "ScrewNut", Vector3(-0.035, 0.070, 0.109),
			Vector3(0.043, 0.027, 0.040), 0.00045, lapped)
	nut.set_instance_shader_parameter("wear_screw_a", Vector4(-0.011, 0.0135, 0.008, 0.0028))
	nut.set_instance_shader_parameter("wear_screw_b", Vector4(0.011, 0.0135, 0.008, 0.0028))
	Part.cast(carriage, "CrossSlide", Vector3(-0.038, 0.081, -0.004),
			Vector3(0.117, 0.011, 0.115), 0.00045, lapped)
	var rule := Part.cast(carriage, "MillimetreRule", Vector3(-0.035, 0.0875, 0.098),
			Vector3(0.107, 0.001, 0.009), 0.00035, _marked(silver, Engraving.rule()), 0.0, 0.4, true)
	rule.rotation.x = PI / 2.0
	for x in [-0.011, 0.011]:
		_slot(nut, Vector3(x, 0.0127, 0.008), Vector3.UP, slots, 0.0028)

	var clips := Node3D.new()
	clips.name = "CatchingEdge"
	carriage.add_child(clips)
	for x in [-0.121, 0.045]:
		Part.cast(carriage, "PlateWay", Vector3(x, 0.089, -0.007),
				Vector3(0.013, 0.014, 0.184), 0.0018, iron)
		for z in [-0.080, 0.066]:
			var clip := Part.cast(clips, "Clip", Vector3(x - signf(x) * 0.0035, 0.103, z),
					Vector3(0.017, 0.0015, 0.010), 0.0005, brass, 0.0, 0.72)
			clip.set_instance_shader_parameter("wear_screw_a", Vector4(signf(x) * 0.0045, 0.00075, 0, 0.0024))
			Part.cast(clip, "SpringHeel", Vector3(signf(x) * 0.006, -0.002, 0),
					Vector3(0.004, 0.004, 0.010), 0.0005, brass)
			_slot(clip, Vector3(signf(x) * 0.0045, 0.001, 0), Vector3.UP, slots, 0.0024)
	Part.cast(carriage, "PlateFrameRail", Vector3(-0.038, 0.089, -0.094),
			Vector3(0.163, 0.014, 0.009), 0.0018, iron)
	var opal := ShaderMaterial.new()
	opal.resource_name = &"OpticalGlass"
	opal.shader = OpalGlass
	opal.set_shader_parameter("stage", true)
	Part.cast(carriage.get_node("Stage"), "OpalSheet", Vector3(0, -0.0015, 0),
			Vector3(0.174, 0.003, 0.174), 0.0005, opal)
	_oxford_slot(carriage.get_node("OxfordSlot"), iron, brass)


static func _oxford_slot(slot: Node3D, iron: ShaderMaterial, brass: ShaderMaterial) -> void:
	# Upper and lower lips leave a shadowed opening across the face of the stage.
	Part.cast(slot, "UpperLip", Vector3(-0.038, 0.095, 0.083),
			Vector3(0.163, 0.004, 0.017), 0.0008, iron)
	Part.cast(slot, "LowerLip", Vector3(-0.038, 0.083, 0.083),
			Vector3(0.163, 0.004, 0.017), 0.0008, iron)
	Part.cast(slot, "SlotBack", Vector3(-0.038, 0.089, 0.075),
			Vector3(0.163, 0.011, 0.004), 0.0006, iron)
	var glass := ShaderMaterial.new()
	glass.resource_name = &"OpticalGlass"
	glass.shader = GlassEdge
	glass.set_shader_parameter("finish", Color(0.27, 0.29, 0.21))
	glass.set_shader_parameter("metalness", 0.0)
	glass.set_shader_parameter("glow", 0.75)
	Part.cast(slot, "GlassEdge", Vector3(-0.065, 0.0885, 0.090),
			Vector3(0.095, 0.002, 0.004), 0.0005, glass)
	Part.cast(slot, "Label", Vector3(0.018, 0.090, 0.105),
			Vector3(0.032, 0.009, 0.003), 0.0006, brass)
	var text := TextMesh.new()
	text.font = Serif
	text.font_size = 96
	text.pixel_size = 0.000050
	text.depth = 0.00004
	text.text = "OXFORD"
	var engraving := MeshInstance3D.new()
	engraving.name = "Engraving"
	engraving.mesh = text
	engraving.material_override = brass.duplicate()
	engraving.material_override.set_shader_parameter("black_fill", 1.0)
	engraving.position = Vector3(0.018, 0.090, 0.10653)
	slot.add_child(engraving)


static func _drum(drum: Node3D, brass: ShaderMaterial, knurl: ShaderMaterial,
		silver: ShaderMaterial, steel: ShaderMaterial, slots: ShaderMaterial, divisions: int) -> void:
	Part.turned(drum, "Screw", Vector3(-0.119, 0, 0), [
		Vector2(0, 0), Vector2(0, 0.007), Vector2(0.002, 0.008), Vector2(0.024, 0.008),
		Vector2(0.027, 0.0095), Vector2(0.068, 0.0095), Vector2(0.073, 0.012),
		Vector2(0.133, 0.012), Vector2(0.133, 0)], steel)
	var thread: Array[Vector2] = []
	for i in range(193):
		thread.append(Vector2(i * 0.000125, 0.00955))
	var thread_finish := steel.duplicate() as ShaderMaterial
	thread_finish.set_shader_parameter("roughness_range", Vector2(0.39, 0.40))
	var screw_thread := Part.turned(drum, "ScrewThread", Vector3(-0.084, 0, 0),
			thread, thread_finish, 32, 0.000075, 0.45, 0.0005)
	screw_thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hand_side := _marked(silver, Engraving.make(false, divisions))
	hand_side.set_shader_parameter("brass_bounce", true)
	Part.turned(drum, "ScaleBand", Vector3(0.0122, 0, 0),
			_scale_ring(0.0255), hand_side, 96)
	var grip := knurl.duplicate() as ShaderMaterial
	grip.set_shader_parameter("roughness_range", Vector2(0.45, 0.55))
	grip.set_shader_parameter("roughness_grip", true)
	var diamond := Part.turned(drum, "DiamondGrip", Vector3(0.038, 0, 0), [
		Vector2(0, 0), Vector2(0, 0.0315), Vector2(0.00012, 0.03322), Vector2(0.00045, 0.034),
		Vector2(0.02605, 0.034), Vector2(0.0265, 0.03355), Vector2(0.0265, 0)], grip, 128, 0.0, 0.75)
	diamond.set_instance_shader_parameter("wear_turn", Vector4(-1, -1, 0.00025, 0.02628))
	var cap_finish := brass.duplicate() as ShaderMaterial
	cap_finish.set_shader_parameter("turning_marks", true)
	cap_finish.set_shader_parameter("bench_reflection", 0.86)
	cap_finish.set_shader_parameter("brass_highlight", 0.62)
	cap_finish.set_shader_parameter("lobe_variance", 0.025)
	var cap := Part.turned(drum, "EndCap", Vector3(0.0645, 0, 0), [
		Vector2(0, 0), Vector2(0, 0.0328), Vector2(0.0005, 0.0333), Vector2(0.002, 0.0328),
		Vector2(0.0044, 0.0295), Vector2(0.006, 0.024), Vector2(0.0071, 0.017),
		Vector2(0.0076, 0.009), Vector2(0.0076, 0)], cap_finish, 96, 0.0, 0.70)
	cap.set_instance_shader_parameter("wear_screw_a", Vector4(0.0076, 0, 0, 0.005))
	_slot(drum, Vector3(0.0721, 0, 0), Vector3.RIGHT, slots, 0.005)


static func _index_plate(instrument: Node3D, axis: Vector3, silver: ShaderMaterial,
		slots: ShaderMaterial, divisions: int) -> void:
	# The stationary vernier sleeve remains the fractional scale's datum.
	Part.turned(instrument, "Vernier", axis, _scale_ring(0.0119),
			_marked(silver, Engraving.make(true, divisions)), 96)
	var tilt := deg_to_rad(55.0)
	var radial := Vector3(0, cos(tilt), sin(tilt))
	var index_finish := _marked(silver, Engraving.index())
	index_finish.set_shader_parameter("silver_band", false)
	index_finish.set_shader_parameter("index_plate", true)
	var index := Part.cast(instrument, "FixedIndex", axis + radial * 0.0338 + Vector3(0.0056, 0, 0),
			Vector3(0.018, 0.0015, 0.025), 0.00045, index_finish, 0.0, 0.35, true)
	index.rotation.x = tilt
	for z in [-0.009, 0.009]:
		_slot(index, Vector3(-0.0058, 0.001, z), Vector3.UP, slots, 0.0023)


static func _lever(lever: Node3D, brass: ShaderMaterial, iron: ShaderMaterial, slots: ShaderMaterial) -> void:
	Part.cast(lever.get_parent(), "DetentBlock", lever.position + Vector3(0, -0.009, -0.007),
			Vector3(0.042, 0.029, 0.031), 0.003, iron)
	var pivot := Part.turned(lever, "Pivot", Vector3(0, 0, -0.016), _ring(0.039, 0.013), brass)
	pivot.rotation.y = -PI / 2.0
	pivot.set_instance_shader_parameter("wear_screw_a", Vector4(0.039, 0, 0, 0.004))
	pivot.set_instance_shader_parameter("wear_turn", Vector4(-1, -1, 0.00026, 0.03874))
	_slot(lever, Vector3(0, 0, 0.023), Vector3.BACK, slots, 0.004)
	var bar := brass.duplicate() as ShaderMaterial
	bar.set_shader_parameter("smooth_finish", true)
	var arm := Part.cast(lever, "Arm", Vector3(0, 0.035, 0.014),
			Vector3(0.011, 0.074, 0.009), 0.0005, bar, 0.001, 0.55, false, 0.001)
	arm.set_instance_shader_parameter("wear_turn", Vector4(-0.024, -1, -1, -1))
	var sphere: Array[Vector2] = []
	for i in range(25):
		var angle := PI * float(i) / 24.0
		sphere.append(Vector2(-cos(angle), sin(angle)) * 0.0102)
	var polished := brass.duplicate() as ShaderMaterial
	polished.set_shader_parameter("bench_reflection", 0.82)
	var tip := Part.turned(lever, "ThumbRest", Vector3(0, 0.081, 0.014),
			sphere, polished, 64, 0.0, 0.98)
	tip.rotation.z = PI / 2.0


static func _optics(eye: Node3D, iron: ShaderMaterial, brass: ShaderMaterial,
		knurl: ShaderMaterial, steel: ShaderMaterial, slots: ShaderMaterial) -> void:
	var objective := Part.turned(eye.get_parent(), "Objective", Vector3(0.050, 0.110, -0.063), [
		Vector2(0, 0), Vector2(0, 0.0097), Vector2(0.0005, 0.0102), Vector2(0.018, 0.0102),
		Vector2(0.0185, 0.0145), Vector2(0.019, 0.015), Vector2(0.070, 0.015),
		Vector2(0.071, 0.016), Vector2(0.082, 0.016), Vector2(0.083, 0)], brass, 80)
	objective.rotation.z = PI / 2.0
	objective.set_instance_shader_parameter("wear_turn", Vector4(0.0178, 0.028, 0.00033, 0.081))
	Part.turned(objective, "NoseRing", Vector3.ZERO, _ring(0.004, 0.0104), steel)
	var objective_knurl := knurl.duplicate() as ShaderMaterial
	objective_knurl.set_shader_parameter("roughness_range", Vector2(0.51, 0.55))
	objective_knurl.set_shader_parameter("brass_highlight", 0.74)
	objective_knurl.set_shader_parameter("handled_brass", false)
	objective_knurl.set_shader_parameter("lobe_variance", 0.20)
	Part.turned(objective, "ObjectiveCollar", Vector3(0.020, 0, 0),
			_ring(0.008, 0.0162), objective_knurl)
	var elbow := brass.duplicate() as ShaderMaterial
	elbow.set_shader_parameter("roughness_range", Vector2(0.48, 0.55))
	elbow.set_shader_parameter("brass_highlight", 0.78)
	var elbow_part := Part.cast(eye, "Elbow", Vector3(0.004, -0.015, 0.007),
			Vector3(0.028, 0.024, 0.028), 0.004, elbow)
	elbow_part.set_instance_shader_parameter("wear_screw_a", Vector4(-0.009, -0.002, 0.014, 0.0028))
	elbow_part.set_instance_shader_parameter("wear_screw_b", Vector4(0.008, -0.002, 0.014, 0.0028))
	for x in [-0.005, 0.012]:
		_slot(eye, Vector3(x, -0.017, 0.021), Vector3.BACK, slots, 0.0028)
	var tube_finish := brass.duplicate() as ShaderMaterial
	tube_finish.set_shader_parameter("draw_tube", true)
	tube_finish.set_shader_parameter("brass_highlight", 0.76)
	var tube := Part.turned(eye, "Tube", Vector3.ZERO, [
		Vector2(-0.014, 0), Vector2(-0.014, 0.014), Vector2(-0.0135, 0.015),
		Vector2(0.010, 0.015), Vector2(0.0105, 0.0175), Vector2(0.011, 0.018),
		Vector2(0.038, 0.018), Vector2(0.0385, 0.0162), Vector2(0.050, 0.0162),
		Vector2(0.0505, 0.0185), Vector2(0.061, 0.0185), Vector2(0.062, 0.0175),
		Vector2(0.062, 0)], tube_finish, 96, 0.0, 0.65)
	tube.set_instance_shader_parameter("wear_turn", Vector4(0.0102, 0.0385, 0.0108, 0.0508))
	var eye_collar := Part.turned(eye, "EyeCollar", Vector3(0.049, 0, 0), [
		Vector2(0, 0.0184), Vector2(0, 0.0192), Vector2(0.0004, 0.020),
		Vector2(0.0108, 0.020), Vector2(0.011, 0.0193), Vector2(0.011, 0.0184),
		Vector2(0, 0.0184)], knurl, 96, 0.0, 0.85)
	eye_collar.set_instance_shader_parameter("wear_turn", Vector4(-1, -1, 0.00025, 0.01086))
	var rim_finish := brass.duplicate() as ShaderMaterial
	rim_finish.set_shader_parameter("roughness_range", Vector2(0.44, 0.55))
	Part.turned(eye, "EyeRim", Vector3.ZERO, [
		Vector2(0.0598, 0.0185), Vector2(0.0598, 0.0198), Vector2(0.0604, 0.020),
		Vector2(0.0614, 0.020), Vector2(0.0622, 0.0194), Vector2(0.0622, 0.0185)],
		rim_finish, 128, 0.0, 0.70)
	var blackened := iron.duplicate() as ShaderMaterial
	blackened.set_shader_parameter("bench_reflection", 0.55)
	Part.turned(eye, "EyeCup", Vector3.ZERO, [
		Vector2(0.0618, 0.0182), Vector2(0.063, 0.0185), Vector2(0.070, 0.0202),
		Vector2(0.0728, 0.0199), Vector2(0.073, 0.0187), Vector2(0.071, 0.0176),
		Vector2(0.0672, 0.010), Vector2(0.066, 0.010)], blackened, 96)
	Part.turned(eye, "FieldStop", Vector3(0.063, 0, 0), [
		Vector2(0, 0), Vector2(0, 0.015), Vector2(0.003, 0.015),
		Vector2(0.005, 0.012), Vector2(0.004, 0.009), Vector2(0.004, 0)], iron, 96)
	var glass := _glass()
	Part.turned(eye, "Lens", Vector3(0.0672, 0, 0), [
		Vector2(0, 0), Vector2(0, 0.009), Vector2(0.0003, 0.009),
		Vector2(0.0009, 0.005), Vector2(0.0011, 0)], glass, 80)
	var spindle := Part.turned(eye, "FocusSpindle", Vector3(0.009, -0.021, 0),
			_ring(0.042, 0.004), steel)
	spindle.rotation.z = PI / 2.0
	for y in [-0.027, 0.021]:
		var wheel := Part.turned(eye, "FocusWheel", Vector3(0.009, y, 0),
				_ring(0.006, 0.0119), knurl)
		wheel.rotation.z = PI / 2.0
	var clamp := Part.turned(eye.get_parent().get_node("Bed"), "Head", Vector3(0.002, 0, 0), [
		Vector2(0, 0.0148), Vector2(0, 0.0205), Vector2(0.0015, 0.022),
		Vector2(0.0075, 0.022), Vector2(0.009, 0.0205), Vector2(0.009, 0.0148),
		Vector2(0, 0.0148)], iron, 64, 0.0, 0.25, 0.0, deg_to_rad(348))
	clamp.rotation.x = -0.5
	clamp.transform = eye.transform * clamp.transform
	var thumb := Part.turned(eye, "ClampThumbscrew", Vector3(0.007, 0.019, 0),
			_ring(0.007, 0.0055), knurl)
	thumb.rotation.z = PI / 2.0


static func _inventory(bed: Node3D, brass: ShaderMaterial, slots: ShaderMaterial) -> void:
	var plate := Part.turned(bed, "InventoryPlate", Vector3(-0.018, 0.021, 0.121),
			_ring(0.0012, 0.0204), brass)
	plate.rotation.y = -PI / 2.0
	plate.scale.y = 0.36
	var engraved := brass.duplicate() as ShaderMaterial
	engraved.set_shader_parameter("black_fill", 1.0)
	var text_mesh := TextMesh.new()
	text_mesh.font = Hand
	text_mesh.text = "Cambridge Observatory\nNo. 4"
	text_mesh.font_size = 96
	text_mesh.pixel_size = 0.000025
	text_mesh.depth = 0.00004
	var lettering := MeshInstance3D.new()
	lettering.name = "InventoryEngraving"
	lettering.mesh = text_mesh
	lettering.material_override = engraved
	lettering.position = Vector3(-0.018, 0.021, 0.1223)
	lettering.scale = Vector3(0.43, 0.48, 1.0)
	bed.add_child(lettering)
	for x in [-0.036, 0.0]:
		_slot(bed, Vector3(x, 0.021, 0.1222), Vector3.BACK, slots, 0.00125)


static func _ring(length: float, radius: float) -> Array[Vector2]:
	var bevel := minf(0.00045, length * 0.25)
	return [Vector2.ZERO, Vector2(0, radius - bevel), Vector2(bevel, radius),
		Vector2(length - bevel, radius), Vector2(length, radius - bevel), Vector2(length, 0)]


static func _scale_ring(length: float) -> Array[Vector2]:
	# Keep bevel normals on the shoulder, with a straight cylindrical wall between them.
	return [Vector2.ZERO, Vector2(0, 0.03155), Vector2(0.00040, 0.03195), Vector2(0.00045, 0.03195),
		Vector2(length - 0.00045, 0.03195), Vector2(length - 0.00040, 0.03195),
		Vector2(length, 0.03155), Vector2(length, 0)]


static func _slot(parent: Node3D, at: Vector3, axis: Vector3, slots: ShaderMaterial, radius := 0.0035) -> void:
	var screw := Part.turned(parent, "SlottedScrew", at, _ring(0.0012, radius), slots, 32)
	var up := Vector3.UP if absf(axis.y) < 0.5 else Vector3.FORWARD
	var side := axis.cross(up).normalized()
	screw.basis = Basis(axis, side.cross(axis), side).rotated(axis, parent.get_child_count() * 1.05)


static func _marked(finish: ShaderMaterial, engraving: Texture2D) -> ShaderMaterial:
	var material := finish.duplicate() as ShaderMaterial
	material.set_shader_parameter("engraving", engraving)
	return material


static func _finish(label: StringName, grain: Texture2D, peel: Texture2D, base: Color,
		metallic: float, roughness: Vector2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.resource_name = label
	material.shader = Metal
	material.set_shader_parameter("base_tint", base)
	material.set_shader_parameter("metallic_level", metallic)
	material.set_shader_parameter("roughness_range", roughness)
	material.set_shader_parameter("wear_map", grain)
	material.set_shader_parameter("peel_normal", peel)
	return material


static func _glass() -> ShaderMaterial:
	var noise := FastNoiseLite.new()
	noise.seed = 1919
	noise.frequency = 0.032
	var wear := NoiseTexture2D.new()
	wear.width = 192
	wear.height = 192
	wear.seamless = true
	wear.noise = noise
	var glass := _finish(&"OpticalGlass", wear, null, Color8(25, 38, 40), 0.22, Vector2(0.12, 0.16))
	glass.set_shader_parameter("recess_tint", Color8(12, 18, 19))
	glass.set_shader_parameter("worn_tint", Color8(42, 56, 52))
	glass.set_shader_parameter("optical_glass", true)
	return glass


static func _knurl_map() -> ImageTexture:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var uv := Vector2(x, y) / 64.0
			var height := _knurl_height(uv)
			var du := _knurl_height(uv + Vector2.RIGHT / 64.0) - _knurl_height(uv - Vector2.RIGHT / 64.0)
			var dv := _knurl_height(uv + Vector2.DOWN / 64.0) - _knurl_height(uv - Vector2.DOWN / 64.0)
			var normal := Vector3(-du * 12.0, -dv * 12.0, 1).normalized() * 0.5 + Vector3.ONE * 0.5
			image.set_pixel(x, y, Color(normal.x, normal.y, normal.z, height))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _knurl_height(uv: Vector2) -> float:
	var left := absf(fposmod(uv.x + uv.y, 1.0) * 2.0 - 1.0)
	var right := absf(fposmod(uv.x - uv.y, 1.0) * 2.0 - 1.0)
	return smoothstep(0.0, 0.89, 1.0 - maxf(left, right))
