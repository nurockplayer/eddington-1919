extends SceneTree
## Contract between the Blender exports, the climbing rig and the dialogue cues.
const Actor = preload("res://v3/ridge/climber.gd")
var failures: Array[String] = []

func _initialize():
	inspect.call_deferred()

func expect(ok: bool, why: String):
	if not ok: failures.append(why)

# The collar and tails are authored at chest height. Applying the knot's
# local offset to that same batch used to lift the entire scarf above the head.
func check_scarf(actor: Actor, speed: float):
	var cloth: MeshInstance3D = actor.find_child("Neckerchief",true,false)
	var knot: MeshInstance3D = actor.find_child("Knot",true,false)
	if not cloth or not knot:
		failures.append("scarf and knot must have independent transforms")
		return
	var to_chest: Transform3D = actor.chest.global_transform.affine_inverse()
	var knot_centre := to_chest * knot.global_position
	var bounds: AABB = (to_chest * cloth.global_transform) * cloth.get_aabb()
	expect(bounds.end.y < 0.64 and bounds.end.y > 0.565,"collar height at speed %s" % speed)
	expect(bounds.grow(0.015).has_point(knot_centre),"detached knot at speed %s" % speed)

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
		if not helper:
			var sweep := actor.head.find_child("Sweep",true,false) as MeshInstance3D
			var hair := sweep.get_active_material(0) as StandardMaterial3D
			expect(hair.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,"masked hair")
			expect(hair.normal_enabled and hair.normal_texture!=null,"hair fibres")
			expect(hair.vertex_color_use_as_albedo,"temple shading")
			expect(skin.roughness_texture!=null,"damp skin")
			for iris in p.eyes.irises:
				var eye := iris.get_active_material(0) as StandardMaterial3D
				expect(eye.vertex_color_use_as_albedo and eye.roughness<0.12,"tear film")
			expect(f.mesh.get_surface_count()==4,"lash strip")
			if f.mesh.get_surface_count()==4:
				var lash := f.mesh.surface_get_blend_shape_arrays(3)
				expect(lash.size()==7,"lash cues")
				var bases: PackedVector3Array = f.mesh.surface_get_arrays(3)[Mesh.ARRAY_VERTEX]
				var closed: PackedVector3Array = lash[6][Mesh.ARRAY_VERTEX]
				var travel := 0.0
				for j in closed.size():
					var shift := closed[j] if (f.mesh as ArrayMesh).blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE else closed[j]-bases[j]
					travel = maxf(travel,shift.length())
				expect(travel>0.005 and travel<0.019,"lash blink")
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
		for speed in [1.8,4.85]:
			for frame in 24: actor.pose(1.0/60,speed,false,0,0)
			check_scarf(actor,speed)
		actor.free()
	expect(heads[0]!=heads[1],"distinct heads")
	for reason in failures: push_error(reason)
	if failures.is_empty(): print("PORTRAITS PASS")
	quit(0 if failures.is_empty() else 1)
