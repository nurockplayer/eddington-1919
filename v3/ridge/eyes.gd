extends RefCounted
## The two meshes pivot around their globe centres. Their parent faces +Z
## until portrait.gd rotates the cast into the game's -Z frame.
var irises: Array[MeshInstance3D] = []
var lids: MeshInstance3D
var blink_id := -1
var lift_id := -1
var aim := Vector2.ZERO
var lid_pitch := 0.0

func fit(cast: Node3D, face: MeshInstance3D) -> void:
	lids = face
	blink_id = face.find_blend_shape_by_name(&"Blink")
	lift_id = face.find_blend_shape_by_name(&"LookUp")
	for key in ["EyeA","EyeB"]:
		var iris := cast.find_child(key,true,false) as MeshInstance3D
		var film := iris.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		film.vertex_color_use_as_albedo = true
		# The camp key reflects off only a few pixels. A second specular
		# lobe here pushes the entire eye into the bloom pass on Metal.
		film.clearcoat_enabled = false
		film.metallic_specular = 0.16
		film.roughness = 0.265
		iris.set_surface_override_material(0,film)
		irises.append(iris)

func reset() -> void:
	aim = Vector2.ZERO
	lid_pitch = 0

# Hold a fixation, then make a small, fast correction to the other speaker's
# eye or mouth. The offset is in metres at the subject, not in camera space.
func fixation(clock: float) -> Vector2:
	var t := fposmod(clock,5.83)
	var across := smoothstep(1.16,1.21,t)-smoothstep(2.49,2.54,t)
	var down := smoothstep(3.24,3.30,t)-smoothstep(3.67,3.73,t)
	var back := smoothstep(4.68,4.73,t)-smoothstep(5.53,5.57,t)
	return Vector2(0.018*across-0.014*back,-0.035*down+0.003*across)

func track(dt: float, direction: Vector2, blink: float, distance_m := 1.4) -> void:
	aim = aim.lerp(direction.limit_length(0.31),1-exp(-dt*40))
	# The two optical axes meet at the subject, relaxing for distant objects.
	var inward := atan(0.0335/maxf(distance_m,0.5))
	for i in 2:
		var convergence := inward if i==0 else -inward
		irises[i].rotation = Vector3(-aim.y,aim.x+convergence,0)
	# The lid trails the globe. Full closure always wins, including mid-saccade.
	lid_pitch = lerpf(lid_pitch,aim.y,1-exp(-dt*19))
	var shut := clampf(blink,0,1)
	var down := 0.26*smoothstep(0.0,0.29,-lid_pitch)
	lids.set_blend_shape_value(blink_id,lerpf(down,1.0,shut))
	lids.set_blend_shape_value(lift_id,(1.0-shut)*0.59*smoothstep(0.0,0.29,lid_pitch))
