extends SceneTree
## Contract between the Blender exports, the climbing rig and the dialogue cues.
const Actor = preload("res://v3/ridge/climber.gd")
var failures: Array[String] = []

func _initialize():
	inspect.call_deferred()

func expect(ok: bool, why: String):
	if not ok: failures.append(why)

func inspect():
	var heads := []
	for helper in [false,true]:
		var actor := Actor.new()
		root.add_child(actor)
		actor.dress(helper)
		var p = actor.portrait
		var f: MeshInstance3D = p.face
		var skin := f.get_active_material(0) as StandardMaterial3D
		expect(skin.albedo_texture!=null and skin.normal_enabled and skin.normal_texture!=null,"skin maps")
		var vertices: PackedVector3Array = f.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		heads.append(vertices)
		var shapes := f.mesh.surface_get_blend_shape_arrays(0)
		var span := []
		for i in p.CHANNELS.size():
			var extreme := 0.0
			var morph: PackedVector3Array = shapes[i][Mesh.ARRAY_VERTEX]
			var relative := (f.mesh as ArrayMesh).blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE
			for j in vertices.size():
				var change := morph[j] if relative else morph[j]-vertices[j]
				extreme = maxf(extreme,change.length())
			expect(extreme>0.0002 and extreme<0.05,"invalid displacement "+p.CHANNELS[i])
			span.append(snappedf(extreme*1000,0.01))
		p.eyes.track(1,Vector2(0.19,-0.14),1)
		expect(f.get_blend_shape_value(p.eyes.blink_id)>0.99,"blink")
		for eye: MeshInstance3D in p.eyes.irises:
			var local := actor.head.global_transform.affine_inverse()*eye.global_transform
			expect(local.origin.distance_to(Vector3(signf(local.origin.x)*0.033,0.094,-0.088))<0.006,"eye socket")
			expect(local.basis.z.dot(Vector3(-0.19,-0.14,-1).normalized())>0.998,"eye direction")
		p.eyes.track(1,Vector2.ZERO,0)
		p.speak(p.QUESTION)
		p.animate(0.09,Vector4(1,0,0,0))
		expect(f.get_blend_shape_value(0)>0.42 and p.brows.get_blend_shape_value(2)>0.43,"ask")
		for j in 40: p.animate(0.1,Vector4(0,0,0.88,0))
		expect(f.get_blend_shape_value(0)<0.001 and f.get_blend_shape_value(4)>0.87,"answer")
		print("Kit" if helper else "Observer"," vertices ",vertices.size()," peak displacement mm ",span)
		actor.free()
	expect(heads[0]!=heads[1],"distinct heads")
	for reason in failures: push_error(reason)
	if failures.is_empty(): print("PORTRAITS PASS")
	quit(0 if failures.is_empty() else 1)
