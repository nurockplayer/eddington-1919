extends SceneTree
## Export the fitted costumes in the head pivot's frame for offline lighting.
const Actor = preload("res://v3/ridge/climber.gd")

func _initialize():
	run.call_deferred()

func run():
	for move in ["","signal","sprint"]:
		capture(false,move)
	capture(true,"")
	quit()

func capture(helper: bool, move: String):
	var a = Actor.new()
	root.add_child(a)
	a.dress(helper)
	a.scale = Vector3.ONE
	match move:
		"signal":
			a.look = Vector2(-0.36,0.115)
			for j in 44: a.pose(1.0/60,0,false,0,0)
			a.signal_three(0.73)
		"sprint":
			a.look = Vector2(0.18,0.03)
			for j in 33: a.pose(1.0/60,4.85,false,0,0)
		_:
			for j in 12: a.pose(1.0/60,1.8,false,0,0)
	a.rig.force_update_all_bone_transforms()
	var path := "res://build/hero/" + ("Kit" if helper else "Observer") + move + ".suit"
	var data := FileAccess.open(path,FileAccess.WRITE)
	var frame: Transform3D = a.head.global_transform
	var mount := []
	for axis: Vector3 in [frame.basis.x,frame.basis.y,frame.basis.z,frame.origin]:
		mount.append([axis.x,axis.y,axis.z])
	for node: MeshInstance3D in a.find_children("*","MeshInstance3D",true,false):
		if a.head.is_ancestor_of(node): continue
		var m := node.mesh
		var to_pivot: Transform3D = a.head.global_transform.affine_inverse()*node.global_transform
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s) as StandardMaterial3D
			var key: String = a.g.materials.find_key(mat)
			if key=="neck": continue
			var props := {"mount":mount,"colors":true,"key":key,"albedo":mat.albedo_texture.resource_path if mat.albedo_texture else "","color":[mat.albedo_color.r,mat.albedo_color.g,mat.albedo_color.b],"metal":mat.metallic,"rough":mat.roughness,"scale":mat.uv1_scale.x}
			data.store_pascal_string(JSON.stringify(props))
			var arrays := m.surface_get_arrays(s)
			var pts: PackedVector3Array = arrays[0]
			var normals: PackedVector3Array = arrays[1]
			if node.skin:
				var bind := []
				for i in node.skin.get_bind_count():
					bind.append(a.rig.get_bone_global_pose(node.skin.get_bind_bone(i))*node.skin.get_bind_pose(i))
				for j in pts.size():
					var p := Vector3.ZERO
					var n := Vector3.ZERO
					for k in range(j*4,j*4+4):
						var t: Transform3D = bind[arrays[Mesh.ARRAY_BONES][k]]
						p += t*pts[j]*arrays[Mesh.ARRAY_WEIGHTS][k]
						n += t.basis*normals[j]*arrays[Mesh.ARRAY_WEIGHTS][k]
					pts[j] = p
					normals[j] = n.normalized()
			pts = to_pivot*pts
			normals = Transform3D(to_pivot.basis,Vector3.ZERO)*normals
			for bytes in [pts.to_byte_array(),normals.to_byte_array(),arrays[4].to_byte_array(),arrays[12].to_byte_array(),arrays[Mesh.ARRAY_COLOR].to_byte_array()]:
				data.store_32(bytes.size())
				data.store_buffer(bytes)
	data.close()
	a.free()
