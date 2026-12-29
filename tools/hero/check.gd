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

# Check the posed mesh as well as the two IK targets. Each arm surface must
# contain the rigid knuckles, the half-roll and the forearm itself.
func check_hands(actor: Actor, helper: bool):
	var rig := actor.rig
	actor.signal_three(0.73)
	rig.force_update_all_bone_transforms()
	var cloth := rig.body.mesh
	for i in 2:
		var side := "Right" if i else "Left"
		var hand := rig.find_bone(side+"Hand")
		var roll := rig.find_bone(side+"WristRoll")
		var arm := rig.find_bone(side+"ForeArm")
		if hand<0 or roll<0 or arm<0:
			failures.append("missing wrist chain "+side)
			continue
		var frame := rig.global_transform*rig.get_bone_global_pose(hand)
		expect(frame.is_equal_approx(actor.palms[i].global_transform),"palm solve "+side)
		for j in 4:
			var key: String = side+"Hand"+rig.DIGITS[j]
			var distal := rig.find_bone(key+"3")
			var proximal := rig.get_bone_global_pose(rig.find_bone(key+"2"))
			expect((rig.global_transform*proximal).is_equal_approx(actor.fingertips[i][j].global_transform),"knuckle solve "+key)
			expect(is_equal_approx(rig.get_bone_pose_rotation(distal).get_euler().z,actor.fingertips[i][j].rotation.z*0.38),"distal curl "+key)
		if i==(1 if helper else 0):
			var angle := rig.get_bone_pose_rotation(hand).get_angle()
			var half := rig.get_bone_pose_rotation(roll).get_angle()
			expect(angle>0.2 and absf(angle-2*half)<0.001,"half-angle roll "+side)
		var joined := false
		for j in cloth.get_surface_count():
			if cloth.surface_get_material(j)!=actor.g.materials.skin: continue
			var surface := cloth.surface_get_arrays(j)
			var ids: PackedInt32Array = surface[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
			var weighted := {}
			for k in ids.size():
				if w[k]>0.8: weighted[ids[k]] = true
			if weighted.has_all([hand,roll,arm]): joined = true
		expect(joined,"forearm to knuckles "+side)

func check_motion(actor: Actor):
	var motion := actor.performance
	if motion.pose.is_empty():
		expect(OS.get_environment("EDD_REQUIRE_MOCAP")!="1","missing field motion")
		expect(motion.strength==0,"procedural fallback")
		return
	# Check the actual shoulder direction against the source channel, including
	# the small outward adjustment for the costume and the companion's offset.
	for speed in [0.0,1.3,4.85]:
		actor.reset_motion()
		actor.pace = speed
		actor.breath = (29.0 if actor.kit else 20.0)/30.0
		var clip := motion.idle if speed==0 else (motion.walk if speed<2 else motion.run)
		var frame := (138 if actor.kit else 20) if speed==0 else 7
		actor.phase = float(frame*motion.WIDTH)/clip.size()
		actor.pose(0,speed*actor.scale.z,false,0,0)
		for side in 2:
			var aim := clip[frame*motion.WIDTH+motion.ARM+side*motion.SIDE]
			var actual: Vector3 = actor.chest.basis*actor.arms[side].basis*Vector3.DOWN
			expect(aim.dot(actual)>0.99,"captured arm at speed %s" % speed)
	for lead in 2:
		actor.reset_motion()
		actor.phase = lead*0.5
		actor.vertical = -9.0
		for tick in 16: actor.pose(1.0/60,4.8,true,0,0)
		expect(motion.jump_frame==31,"hold before touchdown")
		var shin: Node3D = actor.calves[lead]
		var right := motion.jump[31*motion.WIDTH+motion.BEND+motion.SIDE]
		expect(is_equal_approx(-shin.rotation.x,right.y),"landing leg mirror")
		actor.pose(1.0/60,4.8,false,0,0)
		expect(motion.jump_frame>=32 and motion.jump_weight>0.99,"landing blend")
		for tick in 21: actor.pose(1.0/60,4.8,false,0,0)
		expect(motion.jump_weight==0 and motion.jump_frame==0,"recover gait")
	actor.pose(1.0/60,0,false,1,0)
	expect(motion.strength==0,"climbing override")
	actor.reset_motion()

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
		var sweep := actor.head.find_child("Sweep",true,false) as MeshInstance3D
		var hair := sweep.get_active_material(0) as StandardMaterial3D
		expect(hair.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,"masked hair")
		expect(hair.alpha_antialiasing_mode==BaseMaterial3D.ALPHA_ANTIALIASING_OFF,"opaque undercoat on Metal")
		expect(hair.normal_enabled and hair.normal_texture!=null,"hair fibres")
		expect(hair.vertex_color_use_as_albedo,"temple shading")
		var crop := actor.head.find_child("Crown",true,false) as MeshInstance3D
		var cut := crop.get_active_material(0) as StandardMaterial3D
		expect(cut.albedo_texture!=null and cut.normal_enabled and cut.vertex_color_use_as_albedo,"scalp maps")
		expect(crop.get_aabb().end.y>0.20 and crop.get_aabb().end.y<0.25,"crown fit")
		var brow: MeshInstance3D = p.brows
		expect(brow.get_active_material(0).vertex_color_use_as_albedo,"brow root shading")
		var roots := brow.mesh.surface_get_blend_shape_arrays(0)
		expect(roots.size()==8,"brow channels")
		var brow_base: PackedVector3Array = brow.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var raised: PackedVector3Array = roots[2][Mesh.ARRAY_VERTEX]
		var travel_brow := 0.0
		for j in raised.size():
			var dy := raised[j].y if (brow.mesh as ArrayMesh).blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE else raised[j].y-brow_base[j].y
			travel_brow = maxf(travel_brow,dy)
		expect(travel_brow>0.001 and travel_brow<0.015,"attached brow motion")
		for iris in p.eyes.irises:
			var eye := iris.get_active_material(0) as StandardMaterial3D
			expect(eye.vertex_color_use_as_albedo and eye.roughness>=0.25 and eye.roughness<0.35 and eye.metallic_specular<0.17 and not eye.clearcoat_enabled,"tear film")
			expect(iris.mesh.surface_get_array_len(0)>1500,"corneal subdivision")
		if not helper:
			expect(p.whiskers and p.whiskers.get_blend_shape_count()==7,"facial hair cues")
		expect(skin.roughness_texture!=null,"damp skin")
		expect(f.mesh.get_surface_count()==4,"lash strip")
		if f.mesh.get_surface_count()==4:
			var lash := f.mesh.surface_get_blend_shape_arrays(3)
			expect(lash.size()==8,"lash cues")
			var bases: PackedVector3Array = f.mesh.surface_get_arrays(3)[Mesh.ARRAY_VERTEX]
			var closed: PackedVector3Array = lash[6][Mesh.ARRAY_VERTEX]
			var travel := 0.0
			for j in closed.size():
				var shift := closed[j] if (f.mesh as ArrayMesh).blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE else closed[j]-bases[j]
				travel = maxf(travel,shift.length())
			expect(travel>0.005 and travel<0.019,"lash blink")
		var vertices: PackedVector3Array = f.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		expect(vertices.size()>18000, "facial subdivision")
		for fabric in ["cloth","vest","cotton"]:
			var bolt: StandardMaterial3D = actor.g.materials[fabric]
			var pattern: String = {"cloth":"foulard","vest":"twill","cotton":"shirting"}[fabric]
			expect(bolt.albedo_texture.resource_path.ends_with(pattern+".jpg") and bolt.normal_enabled, "garment "+fabric)
		heads.append(vertices)
		var shapes := f.mesh.surface_get_blend_shape_arrays(0)
		var span := []
		for i in p.CHANNELS.size():
			var extreme := 0.0
			var chin := 0.0
			var morph: PackedVector3Array = shapes[i][Mesh.ARRAY_VERTEX]
			var relative := (f.mesh as ArrayMesh).blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE
			for j in vertices.size():
				var change := morph[j] if relative else morph[j]-vertices[j]
				extreme = maxf(extreme,change.length())
				if vertices[j].y<0.0: chin = maxf(chin,change.length())
			if p.CHANNELS[i]==&"Open": expect(chin>0.015,"jaw opening")
			if p.CHANNELS[i] in [&"Blink",&"LookUp"]: expect(chin<0.0001,"eye cue affects jaw")
			expect(extreme>0.0002 and extreme<0.05,"invalid displacement "+p.CHANNELS[i])
			span.append(snappedf(extreme*1000,0.01))
		p.eyes.track(1,Vector2(0.19,-0.14),1)
		expect(f.get_blend_shape_value(p.eyes.blink_id)>0.99,"blink")
		for eye: MeshInstance3D in p.eyes.irises:
			var local := actor.head.global_transform.affine_inverse()*eye.global_transform
			expect(local.origin.distance_to(Vector3(signf(local.origin.x)*0.033,0.094,-0.088))<0.006,"eye socket")
			expect(local.basis.z.dot(Vector3(-0.19,-0.14,-1).normalized())>0.998,"eye direction")
		expect(p.eyes.fixation(1.25)==p.eyes.fixation(2.40) and p.eyes.fixation(1.25).x>0.01,"steady speaker fixation")
		expect(p.eyes.fixation(3.40).y< -0.03 and p.eyes.fixation(3.80)==Vector2.ZERO,"glance at mouth and return")
		p.eyes.track(1,Vector2(0,0.24),0,0.9)
		var inward: float = p.eyes.irises[0].rotation.y
		expect(inward>0.032 and inward<0.044 and is_equal_approx(inward,-p.eyes.irises[1].rotation.y),"near focus")
		expect(f.get_blend_shape_value(p.eyes.lift_id)>0.4 and f.get_blend_shape_value(p.eyes.blink_id)==0,"upward gaze")
		p.eyes.track(1,Vector2(0,0.24),1)
		expect(f.get_blend_shape_value(p.eyes.lift_id)==0 and f.get_blend_shape_value(p.eyes.blink_id)>0.99,"full closure while looking up")
		p.eyes.track(1,Vector2(0,-0.24),0,6.0)
		expect(p.eyes.irises[0].rotation.y<inward*0.2,"distant focus")
		expect(f.get_blend_shape_value(p.eyes.blink_id)>0.18 and f.get_blend_shape_value(p.eyes.lift_id)==0,"lower lid line")
		p.eyes.reset()
		p.eyes.track(0,Vector2.ZERO,0)
		expect(f.get_blend_shape_value(p.eyes.blink_id)==0 and p.eyes.aim==Vector2.ZERO,"clear gaze on reset")
		p.speak(p.QUESTION)
		p.animate(0.09,Vector4(1,0,0,0))
		expect(f.get_blend_shape_value(0)>0.42 and p.brows.get_blend_shape_value(2)>0.43,"ask")
		if not helper and p.whiskers:
			expect(is_equal_approx(p.whiskers.get_blend_shape_value(0),f.get_blend_shape_value(0)),"beard during speech")
		for j in 40: p.animate(0.1,Vector4(0,0,0.88,0))
		expect(f.get_blend_shape_value(0)<0.001 and f.get_blend_shape_value(4)>0.87,"answer")
		print("Kit" if helper else "Observer"," vertices ",vertices.size()," peak displacement mm ",span)
		for speed in [1.8,4.85]:
			for frame in 24: actor.pose(1.0/60,speed,false,0,0)
			check_scarf(actor,speed)
		check_motion(actor)
		check_hands(actor,helper)
		actor.free()
	expect(heads[0]!=heads[1],"distinct heads")
	for reason in failures: push_error(reason)
	if failures.is_empty(): print("PORTRAITS PASS")
	quit(0 if failures.is_empty() else 1)
