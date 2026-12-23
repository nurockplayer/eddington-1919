extends RefCounted
## Both heads use the ridge's jaw pivot, in metres. The glTF faces +Z.
const OBSERVER := preload("observer.glb")
const KIT := preload("kit.glb")
const CHANNELS := [&"Open", &"Round", &"Appeal", &"Resolve", &"Relief", &"Doubt", &"Blink", &"LookUp"]
var face: MeshInstance3D
var brows: MeshInstance3D
var whiskers: MeshInstance3D
var eyes := preload("eyes.gd").new()

func sculpt(parent: Node3D, helper: bool) -> void:
	var cast: Node3D = (KIT if helper else OBSERVER).instantiate()
	parent.add_child(cast)
	cast.rotation.y = PI
	face = cast.find_child("Performance",true,false)
	brows = cast.find_child("Brows",true,false)
	whiskers = cast.find_child("Whiskers",true,false)
	eyes.fit(cast,face)
	for i in CHANNELS.size():
		assert(face.find_blend_shape_by_name(CHANNELS[i]) == i)
		assert(brows.find_blend_shape_by_name(CHANNELS[i]) == i)
	var skin := face.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	skin.subsurf_scatter_enabled = true
	skin.subsurf_scatter_strength = 0.11
	skin.metallic_specular = 0.24
	skin.normal_scale *= 0.82
	skin.vertex_color_use_as_albedo = true
	face.set_surface_override_material(0,skin)
	var waterline := face.mesh.surface_get_material(2).duplicate() as StandardMaterial3D
	waterline.metallic_specular = 0.15
	waterline.roughness = 0.34
	face.set_surface_override_material(2,waterline)
	# The imported materials need their baked root and lid shadow enabled.
	var sweep := cast.find_child("Sweep",true,false) as MeshInstance3D
	var fibres := _apply_tint(sweep)
	# Keep scissor coverage. Alpha-to-coverage leaves sky-coloured holes
	# through the underlying opaque cap in the Metal depth pass.
	fibres.alpha_scissor_threshold = 0.36
	fibres.metallic_specular = 0.32
	_apply_tint(cast.find_child("Crown",true,false) as MeshInstance3D)
	_apply_tint(brows)

func _apply_tint(part: MeshInstance3D) -> StandardMaterial3D:
	var tint := part.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	tint.vertex_color_use_as_albedo = true
	part.set_surface_override_material(0,tint)
	return tint

# Timings are spoken beats in the subtitle, in seconds. Pauses between
# clauses close the lips. Waiting for input never loops the question.
const QUESTION := [0.09,0.27,0.48,0.69,0.89, 1.29,1.45,1.62,1.79,1.96,2.19,2.44]
const PROMISE := [0.065,0.24,0.38,0.55,0.69,0.88,1.04]
const REPLY := [1.24,1.42,1.58,1.78,2.04]
const DECLINE := [0.08,0.28,0.44, 0.82,0.97,1.14,1.26,1.43,1.61,1.78,1.96,2.14]
var beats := []
var speech_time := 0.0
var feeling := Vector4.ZERO

func speak(phrase: Array) -> void:
	beats = phrase
	speech_time = 0

func animate(dt: float, mood: Vector4) -> void:
	feeling = feeling.lerp(mood,1.0-exp(-dt*9))
	speech_time += dt
	var opening := 0.0
	var purse := 0.0
	for i in beats.size():
		var t: float = speech_time-beats[i]
		if absf(t)>0.19: continue
		var accent: float = [0.53,0.31,0.74,0.39,0.58][i%5]
		var syllable := smoothstep(-0.087,0,t)*(1-smoothstep(0.014,0.139,t))
		opening = maxf(opening,accent*syllable)
		if i%4 in [1,3]: purse = maxf(purse,0.69*syllable)
	face.set_blend_shape_value(0,opening)
	face.set_blend_shape_value(1,purse)
	face.set_blend_shape_value(2,feeling.x)
	face.set_blend_shape_value(3,feeling.y)
	face.set_blend_shape_value(4,feeling.z)
	face.set_blend_shape_value(5,feeling.w)
	if whiskers:
		for i in 6: whiskers.set_blend_shape_value(i,face.get_blend_shape_value(i))
	for i in range(2,6):
		brows.set_blend_shape_value(i,face.get_blend_shape_value(i))

func quiet() -> void:
	feeling = Vector4.ZERO
	speak([])
