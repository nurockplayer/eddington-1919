extends RefCounted
## The two meshes pivot around their globe centres. Their parent faces +Z
## until portrait.gd rotates the cast into the game's -Z frame.
var irises: Array[MeshInstance3D] = []
var lids: MeshInstance3D
var blink_id := -1
var aim := Vector2.ZERO

func fit(cast: Node3D, face: MeshInstance3D) -> void:
	lids = face
	blink_id = face.find_blend_shape_by_name(&"Blink")
	for key in ["EyeA","EyeB"]:
		irises.append(cast.find_child(key,true,false))

func track(dt: float, direction: Vector2, blink: float) -> void:
	aim = aim.lerp(direction.limit_length(0.31),1-exp(-dt*32))
	for i in 2:
		var convergence := 0.024 if i==0 else -0.024
		irises[i].rotation = Vector3(-aim.y,aim.x+convergence,0)
	lids.set_blend_shape_value(blink_id,clampf(blink,0,1))
