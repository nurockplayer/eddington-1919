extends SceneTree
## Keyboard-only traversal through the actual scene. The same replay can
## capture frames with EDD_RIDGE_CAPTURE and a graphical Godot on a Mac.
var pressed := {}
var route := "high"
var out := ""
var proofs := {}
var shot := ""
var ticks := 0
var entered := false
var next := 0
var failed := false
var paused_once := false
var missed := false
var wait_ticks := 0
var post := 0
var passage_frames := 0
var require_capture := OS.get_environment("EDD_REQUIRE_MOCAP")=="1"
var captured := {}
var handoff_at := 0
var intervals: Array[float] = []
var last := 0
var attempts := 0
var before := PackedByteArray()
var ledger := ""
var chalk := 0
var grip_ticks := 0
var climb_error := 0.0
var rim_error := 0.0
var lever_error := 0.0
var lever_ticks := 0
var pulls := {}
var latch_seen := false
var hand_free := false
var flinched := false
var falling := false
var bridge_reset := false
var split_panels := {}
var fragments := {}
var signals := [0,0]
var taps_down := [false,false]
var heard := 0
var voice := 0
var stance_error := 0.0
var choice_frames := 0
var landings := 0
var last_air := false
var tracked_feet := 0
var slip := 0.0
var last_foot := -1
var last_sole := Vector3.ZERO
var shot_checks := 0
var released := false

var took_question := false
var response_seen := false
var lifted := false
var ledge_wait := 0
var retried_climb := false
var joint_checks := 0
var blinks := 0
var gaze_met := false
var glanced_down := false
var sun_at_bridge := 0.0
var low_water := INF
var high_water := -INF
var spring_source: MeshInstance3D
var spring_origin: Transform3D

func check_skin(a) -> void:
	var rig: Skeleton3D = a.rig
	var garment: MeshInstance3D = a.rig.body
	var skin := garment.skin
	if not skin or garment.get_node(garment.skeleton)!=rig or skin.get_bind_count()!=rig.get_bone_count():
		fail("unbound clothing")
		return
	var reference: Dictionary = rig.Mixamo.REST
	if reference.size()!=52 or rig.get_bone_count()!=58: fail("incomplete Mixamo hand chains")
	for label: String in reference:
		var joint := rig.find_bone(label)
		var parent: String = reference[label][0]
		if joint<0 or rig.get_bone_parent(joint)!=(-1 if parent=="" else rig.find_bone(parent)):
			fail("wrong parent for "+label)
			return
	var affected := {}
	var mixed := 0
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone<0 or not (rig.get_bone_global_rest(bone)*skin.get_bind_pose(i)).is_equal_approx(Transform3D.IDENTITY):
			fail("invalid bind pose")
			return
	for surface in garment.mesh.get_surface_count():
		var arrays := garment.mesh.surface_get_arrays(surface)
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		if weights.size()!=arrays[Mesh.ARRAY_VERTEX].size()*4 or ids.size()!=weights.size():
			fail("incomplete skin")
			return
		for j in range(0,weights.size(),4):
			var sum := 0.0
			var count := 0
			for k in range(j,j+4):
				if weights[k]<=0: continue
				if ids[k]<0 or ids[k]>=skin.get_bind_count():
					fail("bad joint index")
					return
				count+=1
				affected[ids[k]] = true
				sum+=weights[k]
			if count>1: mixed+=1
			if not is_finite(sum) or absf(sum-1.0)>0.0001:
				fail("unnormalized skin")
				return
	if mixed==0 or affected.size()!=skin.get_bind_count(): fail("unused skeleton")
	print("Deformation ",affected.size()," bones / ",mixed," blended vertices")
	var face: MeshInstance3D = a.portrait.face
	if face.get_blend_shape_count()!=a.Portrait.CHANNELS.size(): fail("missing expressions")
	for i in a.Portrait.CHANNELS.size():
		var key: StringName = a.Portrait.CHANNELS[i]
		if face.find_blend_shape_by_name(key)!=i or a.portrait.brows.find_blend_shape_by_name(key)!=i:
			fail("wrong expression mapping "+key)
	if face.mesh.get_surface_count()<2 or not face.get_active_material(0).normal_enabled:
		fail("missing textured skin or mouth")
	var eyes = a.portrait.eyes
	if eyes.irises.size()!=2 or eyes.lids!=face or eyes.blink_id!=6 or eyes.lift_id!=7: fail("incomplete eyes")
	for mesh: MeshInstance3D in a.find_children("*","MeshInstance3D",true,false):
		if mesh.layers!=2: fail("missing character lights")
	for i in 2:
		if a.fingertips[i].size()!=4 or a.knuckles[i].size()!=4: fail("missing finger")
		if a.fingertips[i][3].get_parent()==a.fingertips[i][0].get_parent(): fail("shared knuckle")

func check_gorge(r) -> void:
	var coast = r.coast
	var ford: MeshInstance3D = coast.rapids.ford
	low_water = minf(low_water,ford.position.y)
	high_water = maxf(high_water,ford.position.y)
	if ford.scale!=Vector3.ONE or absf(ford.position.y-1.596-0.268*r.flood)>0.001:
		fail("flood and current out of sync")
	if r.reduced and coast.rapids.spray.get_shader_parameter("seconds")!=0.0:
		fail("reduced motion spray")
	if ticks!=28:
		if spring_source and spring_source.global_transform!=spring_origin:
			fail("spring moved with tide")
		return
	if not coast.env.volumetric_fog_enabled or r.find_children("*","FogVolume",true,false).size()!=4:
		fail("missing spray volumes")
	if coast.materials.rock.get_shader_parameter("weather")==null or not coast.materials.river.get_shader_parameter("river"):
		fail("missing weather map or river material")
	if coast.materials.water==coast.materials.river: fail("river overrides falls")
	for item in [["Chute9",4.48,-0.62],["Chute42",7.42,1.71],["Chute92",10.31,-6.12]]:
		var part := r.get_node_or_null(item[0]) as MeshInstance3D
		if not part or part.mesh.get_surface_count()<2:
			fail("missing water or spray "+item[0])
			return
		if item[0]=="Chute42":
			spring_source = part
			spring_origin = part.global_transform
		var bounds := part.get_aabb()
		if bounds.end.y<item[1] or bounds.position.y>item[2] or part.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			fail("incomplete cascade "+item[0])
	for i in 6:
		var grove := r.get_node_or_null("Grove"+str(i)) as MeshInstance3D
		if not grove or grove.get_aabb().size.y<10: fail("missing forest bank")

func check_performance(r) -> void:
	check_gorge(r)
	if require_capture:
		var player = r.actor
		var motion = player.performance
		if ticks==28:
			for subject in [player,r.kit]:
				var m = subject.performance
				if [m.idle.size(),m.walk.size(),m.run.size(),m.jump.size()] != [3576,444,252,516]:
					fail("missing fitted Mixamo channels")
					return
		if motion.strength>0.1:
			if player.was_air and motion.jump_frame>11 and motion.jump_frame<31:
				captured["flight"] = true
			elif not player.was_air and motion.jump_frame>=32:
				captured["landing"] = true
			elif motion.jump_weight==0:
				if player.pace<0.05: captured["idle"] = true
				if player.pace>=1.2 and player.pace<2.2: captured["walk"] = true
				if player.pace>=4.6:
					var aim: Vector3 = motion.pose[motion.ARM]
					var actual: Vector3 = player.chest.basis*player.arms[0].basis*Vector3.DOWN
					if motion.strength>0.99 and aim.dot(actual)>0.99: captured["run"] = true
	if ticks==28:
		check_skin(r.actor)
		check_skin(r.kit)
		sun_at_bridge = r.coast.light.light_energy
		if r.coast.sea_fill.light_cull_mask!=2 or r.coast.sky_rim.light_cull_mask!=2:
			fail("portrait light spill")
	if r.kit.portrait.face.get_blend_shape_value(r.kit.portrait.eyes.blink_id)>0.97:
		blinks+=1
	if ticks%8==0:
		for a in [r.actor,r.kit]:
			var rig: Skeleton3D = a.rig
			for i in 2:
				var side := "Right" if i else "Left"
				var boot := rig.get_bone_global_pose(rig.find_bone(side+"Foot"))
				var wrist := rig.get_bone_global_pose(rig.find_bone(side+"ForeArm"))
				if not (rig.global_transform*boot).is_equal_approx(a.boots[i].global_transform) or not (rig.global_transform*wrist).is_equal_approx(a.forearms[i].global_transform):
					fail("skin out of sync")
					return
				joint_checks+=1
	if r.kit.position.z< -19 and r.kit.position.z> -22 and r.kit.thighs[0].rotation.x>1.28:
		lifted = true
	if r.aligned:
		if r.coast.light.light_energy>=sun_at_bridge*0.5: fail("no shadow at camp")
		var eyes = r.kit.portrait.eyes
		if r.aligning and choice_frames>8 and eyes.aim.x>0.06 and eyes.irises[0].rotation.y>0.01:
			gaze_met = true
		if r.leaving and r.rig_time>1.7 and eyes.aim.y< -0.08 and eyes.irises[1].rotation.x>0.02:
			glanced_down = true
		var face: MeshInstance3D = r.kit.portrait.face
		if r.aligning and face.get_blend_shape_value(0)>0.28 and face.get_blend_shape_value(2)>0.21:
			took_question = true
		if r.leaving and r.rig_time>1.6:
			var smile := face.get_blend_shape_value(4)
			var doubt := face.get_blend_shape_value(5)
			if (route=="wet" and doubt>0.75 and smile<0.1) or (route!="wet" and smile>0.8 and doubt<0.1):
				response_seen = true


func check_exchange(r) -> void:
	# Check the physical hand against the chest rather than the animation phase.
	for i in 2:
		var person = r.actor if i==0 else r.kit
		var palm: Vector3 = person.chest.to_local(person.palms[i].global_position)
		var touching := palm.y>0.32 and absf(palm.x)<0.09 and palm.z> -0.19
		if touching and not taps_down[i]: signals[i] += 1
		taps_down[i] = touching

func check_winch(r) -> void:
	while voice!=r.audio._sfx_idx:
		var sound: AudioStream = r.audio._sfx_pool[voice].stream
		if sound==r.audio._foley_bank["pawl"]: heard+=1
		voice = (voice+1)%r.audio._sfx_pool.size()
	if r.leaving:
		check_exchange(r)
	if r.spring==r.coast.cache.visible or not r.get_node("InstrumentChest").visible:
		fail("spring inventory and scene disagree")
	if r.lever_grip>=0.999:
		lever_ticks += 1
		var hand: Node3D = r.kit.palms[1]
		lever_error = maxf(lever_error,hand.global_position.distance_to(r.winch.palm()))
		if r.winch.pressure>0.96:
			pulls[r.bridge] = true
			if hand.global_basis.x.normalized().dot(Vector3.UP)<0.98:
				fail("hand rolled off pawl")
		if not r.reduced and r.grip>0.99 and r.bridge in [1,2]:
			var cam: Camera3D = r.cam
			var view := cam.get_viewport().get_visible_rect().size
			var points := [r.kit.head.global_position,r.actor.head.global_position,r.winch.palm()]
			var framed: bool = r.kit.visible
			for p: Vector3 in points:
				var screen := cam.unproject_position(p)/view
				framed = framed and not cam.is_position_behind(p) and Rect2(0.035,0.035,0.93,0.93).has_point(screen)
			latch_seen = latch_seen or framed
	if r.bridge==3 and r.distance>72 and r.lever_grip==0 and r.winch.lever.rotation.z< -0.13:
		hand_free = true
	if r.crumble>0 and r.crumble<0.67 and r.actor.gaze.x>0.27 and r.kit.stoop>0.2:
		flinched = true

func check_bridge(r) -> void:
	if r.crumble<0 and not falling: return
	for piece: Dictionary in r.breakaway.pieces:
		var part: MeshInstance3D = piece.node
		if not part.visible: continue
		if r.crumble<0 or (r.reduced and piece.kind!=0) or not part.transform.is_finite():
			fail("debris leaked across retry or reduced motion")
		if part.position.y<4.85: fragments[piece.kind] = true
	if r.crumble<0:
		bridge_reset = true
		falling = false
		for panel: Node3D in r.coast.deck:
			if not panel.visible or absf(panel.position.y-5.15)>0.001: fail("panel still down on retry")
	elif r.crumble>0.72:
		falling = true
		for i in r.coast.deck.size():
			if r.coast.deck[i].position.y<5.1: split_panels[i] = true

func check_pose(r) -> void:
	check_winch(r)
	check_bridge(r)
	check_performance(r)
	var c: Camera3D = r.cam
	if not c.global_transform.is_finite() or c.fov<25 or c.fov>65:
		fail("invalid camera")
		return
	if r.aligning or r.leaving:
		if r.aligned and choice_frames>4 and not r.reduced:
			var eye: Vector3 = r.kit.head.global_position+Vector3.UP*0.09
			var screen := c.unproject_position(eye)/c.get_viewport().get_visible_rect().size
			if choice_frames==6 or (r.leaving and r.rig_time<0.02):
				print("Kit framing ",c.get_viewport().get_visible_rect().size," position ",screen," fov ",c.fov)
			if c.is_position_behind(eye) or screen.x<0.08 or screen.x>0.92 or screen.y<0.1 or screen.y>0.82:
				fail("Kit outside portrait "+str(screen))
			shot_checks+=1
		return
	if r.reduced and (absf(c.fov-52.0)>0.01 or r.shots.lens.dof_blur_far_enabled):
		fail("reduced motion camera")
		return
	var a = r.actor
	if last_air and not a.was_air and a.landing>0: landings+=1
	last_air = a.was_air
	if r.stepping>0.65 and r.stepping<0.74:
		for i in 2:
			var hand: Vector3 = a.palms[i].global_position
			var point: Vector3 = r.climb_anchor+Vector3(-0.238+0.476*i,0,0)
			climb_error = maxf(climb_error,hand.distance_to(point))
			if a.palms[i].global_basis.y.dot(Vector3.BACK)<0.99: fail("wrist off ledge")
		chalk+=1
	if grip_ticks and r.bridge==3 and r.grip<0.01 and not r.stepping:
		if absf(a.fingertips[0][1].rotation.z)<0.8 and absf(a.fingertips[1][1].rotation.z)<0.8:
			released = true
	if r.grip>0.999 and absf(r.body.position.z+65.49)<0.015 and r.bridge<3:
		for i in 2:
			var hand: Vector3 = a.palms[i].global_position
			for tip in a.fingertips[i]:
				if tip.rotation.z*(1-2*i)<1.3: fail("open fingers on winch")
			var p: Vector3 = hand-r.coast.capstan.position
			var radial := Vector3(p.x,p.y,0).normalized()
			if a.palms[i].global_basis.y.dot(-radial)<0.99: fail("palm off rim")
			rim_error = maxf(rim_error,Vector2(Vector2(p.x,p.y).length()-0.57,p.z-0.057).length())
		grip_ticks+=1
	if r.distance>3 and r.distance<6 and a.pace>4.7 and not a.was_air and r.falls==0:
		for i in 2:
			var t := fposmod(a.phase+0.5*i,1)
			if t<0.26:
				var sole: Vector3 = a.boots[i].to_global(Vector3.DOWN*0.089)
				stance_error = maxf(stance_error,absf(sole.y-r.body.position.y))
				if last_foot==i: slip = maxf(slip,absf(sole.z-last_sole.z))
				last_foot = i
				last_sole = sole
				tracked_feet+=1


func _initialize() -> void:
	route = OS.get_environment("EDD_ROUTE")
	# Exercise the square headless viewport on the low path as well as
	# the normal 16:9 cinematic framing in the other two replays.
	if DisplayServer.get_name()=="headless" and route!="low":
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		root.content_scale_size = Vector2i(1600,900)
	out = OS.get_environment("EDD_RIDGE_CAPTURE")
	_enter.call_deferred()

func _enter() -> void:
	# Match the packaged app on the promise route. Loading the campaign
	# before the walk hides first-use failures at the black fade.
	if route=="high":
		ledger = OS.get_environment("EDD_EXPEDITION_SAVE")
		if ledger=="": ledger = "user://campaign-1919-v1.dat"
		change_scene_to_file("res://v3/ridge/trail.tscn")
	else:
		change_scene_to_file("res://v3/campaign/campaign.tscn")
		await scene_changed
		ledger = current_scene.save_path
		stroke(KEY_G)
	if FileAccess.file_exists(ledger): before = FileAccess.get_file_as_bytes(ledger)
	await scene_changed
	entered = true
	print("Ridge started ",route)

func key(k: Key, down: bool) -> void:
	if pressed.has(k)==down: return
	if down: pressed[k] = true
	else: pressed.erase(k)
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func stroke(k: Key) -> void:
	key(k,true)
	key(k,false)

func frame(id: String) -> void:
	if out=="" or proofs.has(id) or shot!="": return
	shot = id
	proofs[id] = true
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png(out+"/"+id+".png")
	if error != OK: fail("capture "+id)
	shot = ""

func fail(msg: String) -> void:
	if failed: return
	failed = true
	printerr("FAIL: ",msg)
	quit(1)

func _physics_process(_dt: float) -> bool:
	if failed or not entered or current_scene==null: return false
	if current_scene.name=="Passage":
		if passage_frames==0:
			handoff_at = Time.get_ticks_msec()
			if route=="low":
				# Simulate an unavailable resource before a worker request
				# exists. A real input must restart the same transfer.
				current_scene._fail(ERR_BUSY)
				stroke(KEY_ENTER)
				if current_scene.failed or not current_scene.started:
					fail("passage retry ignored")
					return false
				print("Passage retry accepted")
		passage_frames+=1
		if current_scene.failed or Time.get_ticks_msec()-handoff_at>90000:
			fail("transfer to observation stalled")
		return false
	ticks+=1
	if current_scene.name == "Campaign":
		if post==0:
			if passage_frames<2 or has_meta("ridge_arrival") or has_meta("ridge_samples"):
				fail("missing passage or unconsumed arrival")
				return false
			print("Passage responsive frames ",passage_frames," elapsed ms ",Time.get_ticks_msec()-handoff_at)
			if not current_scene.excursion or current_scene.chapter!=current_scene.Chapter.ISLAND:
				fail("No standalone handoff")
				return false
			if current_scene.book.sim.spring != (route=="high") or not current_scene.book.rack:
				fail("Wrong equipment")
			if current_scene.book.damp_case != (route=="wet") or current_scene.book.dry_line != (route=="wet"):
				fail("Wrong moisture")
			print("Observation ready ",current_scene.facts)
			frame("09-observe")
		post+=1
		if post==1 and current_scene.facts.kit_word != int(route=="wet"): fail("promise ignored")
		if post==8: stroke(KEY_ENTER)
		if post==22:
			if current_scene.phase!=current_scene.Phase.DRIVE: fail("No drive")
			current_scene.set_process(false)
			for i in 6: stroke(KEY_LEFT)
			stroke(KEY_ENTER)
			if current_scene.phase!=current_scene.Phase.WATCH:
				fail("no eclipse")
				return false
			current_scene._process(38.0)
			frame("10-totality")
		if post==30:
			for i in 4:
				stroke(KEY_SPACE)
				current_scene._process(6.5)
				stroke(KEY_SPACE)
				current_scene._process(3.6)
			if not current_scene.book.stowed():
				fail("four exposures")
				return false
			stroke(KEY_ENTER)
			current_scene._process(8.3)
			stroke(KEY_ENTER)
			current_scene._process(5.0)
			if current_scene.segment!="postcard":
				fail("no postcard")
				return false
			stroke(KEY_ENTER)
			frame("11-prints")
		if post==38:
			stroke(KEY_ENTER)
			stroke(KEY_ENTER)
			if current_scene.chapter!=current_scene.Chapter.DOME or current_scene.excursion: fail("return")
			if FileAccess.file_exists(ledger) and before!=FileAccess.get_file_as_bytes(ledger): fail("journal modified")
			if intervals.size():
				intervals.sort()
				print("Frame ms median ",intervals[intervals.size()/2]," p95 ",intervals[roundi(intervals.size()*0.95)])
			print("Pawl contacts ",lever_ticks," metres ",lever_error," strokes ",pulls.keys()," framed ",latch_seen)
			print("Breakaway ",split_panels.size()," panels, kinds ",fragments.keys()," reset ",bridge_reset)
			if split_panels.size()!=9 or fragments.size()!=(1 if route=="wet" else 4) or (route=="low" and not bridge_reset):
				fail("incomplete trestle breakaway")
				return false
			print("Knocks ",signals," catch sounds ",heard)
			if heard!=3 or signals!=([0,0] if route=="wet" else [3,3]):
				fail("missed three-beat signal")
				return false
			if not lever_ticks or lever_error>0.012 or not hand_free or not flinched or not pulls.has(2) or not pulls.has(3):
				fail("missing pawl or crossing reaction")
				return false
			if route!="wet" and not latch_seen:
				fail("no shared winch shot")
				return false
			print("Motion contacts ",chalk," rim ",grip_ticks," landings ",landings," | metres ledge ",climb_error," wheel ",rim_error," soles ",stance_error)
			print("Stance samples ",tracked_feet," longitudinal slip ",slip," dialogue framing ",shot_checks)
			if route=="high" and (tracked_feet<3 or shot_checks<1):
				fail("missing contact or dialogue")
				return false
			if climb_error>0.012 or rim_error>0.012 or stance_error>0.008 or slip>0.002:
				fail("contact drift")
				return false
			if not chalk or not grip_ticks or not released or landings<1 or choice_frames<19:
				fail("missing motion beat")
				return false
			print("Performance ",joint_checks," pairs, Kit climb ",lifted," appeal ",took_question," response ",response_seen)
			if (route=="low" and ledge_wait!=90) or (route=="wet" and not retried_climb):
				fail("missing ledge stop or restart")
				return false
			print("Eye contact ",gaze_met," closed samples ",blinks," averted ",glanced_down)
			if not gaze_met or not blinks or (route=="wet" and not glanced_down):
				fail("missing eye performance")
				return false
			if not (lifted and took_question and response_seen and joint_checks>0):
				fail("missing performance")
				return false
			if low_water>1.6 or high_water<1.86:
				fail("no flood cycle")
				return false
			print("Gorge flood range ",low_water," to ",high_water)
			if require_capture:
				print("Mixamo controls ",captured.keys())
				if not captured.has_all(["idle","walk","run","flight","landing"]):
					fail("unexercised capture")
					return false
			print("Ridge PASS ",route," checkpoints ",next," actual inputs; ticks=",ticks)
			entered = false
			current_scene._quit_game()
			# Accelerated playback must still give the Dummy audio thread real time to drain.
			OS.delay_msec(340)
		return false
	var r = current_scene
	var p: Vector3 = r.body.position
	var d: float = -p.z
	if ticks%240==0: print(ticks," ",p," ",r.checkpoint," gate ",r.bridge," ",r.falls," ",r.line)
	if ticks>4200 or r.falls>attempts+1:
		fail("stuck "+str(p)+" step "+str(r.checkpoint)+" falls "+str(r.falls))
		return false
	if ticks==10 and r.pause: stroke(KEY_ESCAPE)
	if ticks==12:
		stroke(KEY_ESCAPE)
		paused_once = r.pause
	if ticks==17:
		if not paused_once or not r.pause: fail("pause")
		stroke(KEY_ESCAPE)
	if ticks==18 and route=="wet": r.reduced = true
	if ticks==18 and route=="low": key(KEY_J,true)
	if ticks==23 and route=="low":
		key(KEY_J,false)
		if r.yaw<0.08 or r.shots.manual<0.7: fail("manual look")
		stroke(KEY_Q)
	if ticks==25 and route=="low":
		if absf(r.yaw)>0.001: fail("recenter")
	if ticks<28: return false
	check_pose(r)
	if route=="wet" and not retried_climb and r.kit_climb>0.25 and r.kit_climb<0.75:
		stroke(KEY_R)
		retried_climb = true
		if r.kit_climb>0 or r.stepping>0 or r.kit.position.distance_to(r.body.position)>1.0:
			fail("climb still active after restart")
		return false
	if ticks==28: frame("01-approach")
	if r.stepping>0.61 and r.stepping<0.65: frame("03-climb")
	if r.grip>0.99 and r.bridge==1: frame("06-grip")
	if r.aligning:
		key(KEY_W,not r.aligned and r.offset.y>0.012)
		key(KEY_D,not r.aligned and r.offset.x< -0.012)
		key(KEY_S,false)
		frame("08-sight")
		if r.aligned:
			choice_frames+=1
			if choice_frames==10: frame("08-promise")
			if choice_frames<19: return false
			stroke(KEY_SPACE if route=="wet" else KEY_E)
		elif r.offset.length()<0.035: stroke(KEY_E)
		return false
	if r.leaving:
		key(KEY_W,false)
		if r.rig_time>1.5: frame("08-delivery")
		return false
	if r.checkpoint>next:
		next = r.checkpoint
		print("Peg ",next," ",p)
	if route=="low" and r.falls==0 and d<14:
		key(KEY_W,d<8.1)
		key(KEY_S,d>=8.1 and d<8.9)
		return false
	key(KEY_S,false)
	var x := 0.0
	if d>=29.4 and d<50: x=3.42 if route=="high" else -3.6
	if d>=62.4 and d<67.3 and r.gate>0.01: x=-1.59
	if d>=105: x=-1.41
	var onward := d<110.4
	if route=="low" and d>21.5 and d<22.4 and r.stepping==0 and ledge_wait<90:
		onward = false
		ledge_wait+=1
		if ledge_wait==90 and (r.kit_climb>0 or absf(r.kit.position.y-1.65)>0.06 or r.kit.position.distance_to(p)<0.5):
			fail("Kit stranded on stopped climb")
			return false
	if d>64.98 and d<67.3:
		onward = r.gate<0.01 and absf(p.x)<0.46
		if r.near_wheel() and r.bridge<3:
			frame("06-capstan")
			if absf(r.drum)>0.72 and not missed:
				stroke(KEY_E)
				missed = true
			elif absf(r.drum)<0.22 and wait_ticks<=0:
				stroke(KEY_E)
				wait_ticks=26
	if route=="low" and d>=86 and d<97 and r.falls==1:
		attempts = 1
		if d>90: onward=false
	if d>=39.2 and d<44.1 and route=="wet" and not r.wet:
		onward = d<40.7
	key(KEY_SHIFT,route!="high" and d>=38.2 and d<44.6 and (route=="low" or r.wet))
	key(KEY_W,onward)
	key(KEY_A,p.x>x+0.21)
	key(KEY_D,p.x<x-0.21)
	if (d>7.0 and d<7.68) or (d>38.3 and d<38.94 and route=="high") or (d>43.92 and d<44.55 and route=="high"):
		if r.body.is_on_floor(): stroke(KEY_SPACE)
	if d>8.38 and d<9.6: frame("02-leap")
	if d>15.1: frame("03-stone")
	if d>30: frame("04-fork")
	if d>37: frame("05-crossing")
	if d>95.1: frame("07-run")
	if r.near_lip() and r.stepping<=0 and r.body.is_on_floor(): stroke(KEY_E)
	if route=="high" and r.body.position.distance_to(r.CRATES)<1.4 and not r.spring: stroke(KEY_E)
	if d>109.8 and not r.leaving:
		key(KEY_W,false)
		stroke(KEY_E)
	wait_ticks -= 1
	return false

func _process(_dt: float) -> bool:
	if out!="" and entered:
		var now := Time.get_ticks_usec()
		if last>0 and shot=="" and ticks>48 and passage_frames==0 and post==0: intervals.append((now-last)/1000.0)
		last = now
	return false
