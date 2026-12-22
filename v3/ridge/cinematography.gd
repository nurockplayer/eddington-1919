extends RefCounted
## The camera follows the character's physical travel, so it also works when
## stopping, backtracking or approaching a shot from the opposite direction.
var height := 0.0
var pursuit := 0.0
var focus := 0.0
var shake := 0.0
var manual := 0.0
var closeup_time := 0.0
var lens := CameraAttributesPractical.new()
var framing := 0.0

func setup(cam: Camera3D) -> void:
	cam.attributes = lens
	lens.dof_blur_far_transition = 7.0
	lens.dof_blur_amount = 0.044

func reset(y: float) -> void:
	height = y
	pursuit = 0
	focus = 0
	shake = 0
	manual = 0
	closeup_time = 0
	framing = 0
	lens.dof_blur_far_enabled = false

func look_input() -> void:
	manual = 1.0

func observe(c: Camera3D, r, dt: float) -> void:
	if r.aligned and not r.reduced:
		# Look past the focussing screen to the speaker. This is an optical
		# reverse shot. Neither the player nor the camera must cross the rig.
		closeup_time = minf(1.0,closeup_time+dt*0.75)
		r.target.hide()
		r.actor.show()
		var face: Vector3 = r.kit.head.global_position+Vector3.UP*0.093
		c.position = Vector3(-1.17,8.79,-111.34).lerp(Vector3(-1.12,8.8,-111.19),smoothstep(0,1,closeup_time))
		c.look_at(face+Vector3(-0.115,-0.054,0.088))
		c.fov = 29.5
		lens.dof_blur_amount = 0.077
		lens.dof_blur_far_distance = c.position.distance_to(face)+0.23
		lens.dof_blur_far_transition = 1.65
		lens.dof_blur_far_enabled = true
	else:
		var aiming: Vector3 = r.target.position
		c.position = aiming+Vector3(0.13,0.07,1.58)
		c.look_at(aiming)
		c.fov = 43.0
		r.actor.hide()
		lens.dof_blur_far_enabled = false
	r.coast.stage.get_node("DistantBay").position = c.position

func follow(r,dt: float) -> void:
	var cam: Camera3D = r.cam
	var body: CharacterBody3D = r.body
	var d: float = r.distance
	var aim := Basis(Vector3.UP,r.yaw)*Basis(Vector3.RIGHT,r.pitch)
	var speed := Vector2(body.velocity.x,body.velocity.z).length()
	var damping := 1.0-exp(-dt*6.0)
	pursuit = lerpf(pursuit,smoothstep(1.5,4.8,speed),damping)
	height = lerpf(height,body.position.y,1.0-exp(-dt*9.0))
	manual = maxf(0,manual-dt)
	var guidance := (1-smoothstep(0.025,0.4,absf(wrapf(r.yaw,-PI,PI))))*(1-smoothstep(0.02,0.26,absf(r.pitch+0.22)))
	if r.reduced: guidance = 0
	var target: float = guidance*(1-smoothstep(0.0,0.56,manual))
	framing = move_toward(framing,target,dt*4.3) if dt else target
	var pivot := Vector3(body.position.x,height+1.22,body.position.z)
	var dest := pivot+aim.z*(3.48+0.39*pursuit)+aim.x*0.73+Vector3.UP*0.12
	var lens_angle := 49.0+5.5*pursuit
	var direction := aim
	var blur := 0.0
	var opening := (1-smoothstep(0.3,3.4,r.elapsed))*(1-smoothstep(1.0,4.7,d))
	var span := smoothstep(4.1,8.1,d)*(1-smoothstep(10.2,14.3,d))
	var climb := 0.0
	for edge in [21.0,82.0]:
		climb = maxf(climb,smoothstep(edge-2.9,edge-0.5,d)*(1.0-smoothstep(edge+0.14,edge+2.9,d)))
	var crane := smoothstep(61.0,65.0,d)*(1-smoothstep(66.0,68.2,d))
	var crossing := smoothstep(87.6,92,d)*(1-smoothstep(96,100.3,d)) if r.crumble>=0 else 0.0
	var blend := 0.0
	var eye := pivot
	var interest := pivot
	var focal := lens_angle
	if opening>0:
		blend = opening
		eye += Vector3(0.84,0.23,2.63)
		interest += Vector3(0.39,0.015,-0.58)
		focal = 41
		blur = 0.34
	elif span>0:
		blend = span
		eye += Vector3(-3.23,0.66,3.95)
		interest += Vector3(0,-0.48,-1.23)
		focal = 50
	elif climb>0:
		blend = climb
		eye += Vector3(-3.4,0.59,2.42)
		interest += Vector3(0,0.03,-0.56)
		focal = 46
	elif crane>0:
		blend = crane
		eye += Vector3(2.06,0.54,1.89)
		interest = body.position.lerp(r.coast.capstan.position,0.46)+Vector3(0,0.71,0)
		focal = 42
		blur = 0.65
	elif crossing>0:
		blend = crossing
		eye += Vector3(-7.12,2.36,2.88)
		interest += Vector3(0,-0.86,0.94)
		focal = 54.5
	if blend>0:
		var amount := framing*blend
		# Interpolate both ends of the sightline together. Interpolating only
		# the angles causes a large framing error halfway through a dolly.
		dest = dest.lerp(eye,amount)
		var forward := (pivot+aim.x*0.73+Vector3.UP*0.12).lerp(interest,amount)
		direction = Basis.looking_at(forward-dest)
		lens_angle = lerpf(lens_angle,focal,amount)
	if r.reduced:
		lens_angle = 52.0
		dest = pivot+aim.z*3.87+aim.x*0.73
		direction = aim
	var hit := body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pivot,dest,1))
	if not hit.is_empty():
		dest = hit.position+hit.normal*0.19
		var correction := 1.0-smoothstep(0.6,2.6,dest.distance_to(pivot))
		if pivot.distance_to(dest)>0.04:
			direction = direction.slerp(Basis.looking_at(pivot-dest),correction)
	shake = move_toward(shake,0,dt*3.8)
	if not r.reduced:
		var step: float = r.actor.phase*TAU
		var pulse := sin(PI*shake)*shake
		dest.y += 0.013*pursuit*sin(2*step)-0.13*pulse
		direction *= Basis(Vector3.BACK,0.0065*cos(step)*pursuit+0.011*pulse)
	if r.leaving:
		# Return across the same axis as Kit's close-up and hold both faces.
		var t := smoothstep(0,2.48,r.rig_time) if not r.reduced else 1.0
		dest = Vector3(-0.91,8.85,-111.47).lerp(Vector3(-0.94,8.95,-111.585),t)
		direction = Basis.looking_at(Vector3(-0.85,8.59,-110.28)-dest)
		var aspect := cam.get_viewport().get_visible_rect().size.aspect()
		# Keep both actors in the frame in narrower window layouts.
		lens_angle = lerpf(45,49,t)+clampf((1.48-aspect)*30,0,16)
		blur = 0.8 if not r.reduced else 0.0
	cam.position = dest
	cam.basis = direction
	cam.fov = lens_angle
	focus = lerpf(focus,blur*(1 if r.leaving else blend*framing),damping) if dt else blur*framing
	lens.dof_blur_far_enabled = focus>0.05 and not r.reduced
	lens.dof_blur_amount = 0.054*focus
	lens.dof_blur_far_transition = 5.0
	lens.dof_blur_far_distance = dest.distance_to(pivot)+1.05
	if r.leaving and not r.reduced:
		var far_face := maxf(dest.distance_to(r.actor.head.global_position),dest.distance_to(r.kit.head.global_position))
		lens.dof_blur_far_distance = far_face+0.24
		lens.dof_blur_far_transition = 2.0
	r.coast.stage.get_node("DistantBay").position = dest
	r.kit.visible = r.leaving or r.kit.position.distance_to(dest)>2.94
